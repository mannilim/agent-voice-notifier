[CmdletBinding(DefaultParameterSetName = "Notify")]
param(
    [Parameter(ParameterSetName = "Notify")]
    [ValidateSet("attention", "complete", "failed")]
    [string]$Type,

    [Parameter(ParameterSetName = "Notify")]
    [string]$Message,

    [Parameter(ParameterSetName = "Command")]
    [ValidateSet("enable", "disable", "status", "doctor", "voices", "choose-voice", "test", "set-default", "install", "uninstall")]
    [string]$Command,

    [Parameter(ParameterSetName = "Command")]
    [ValidateSet("attention", "complete", "failed")]
    [string]$TestType = "complete",

    [Parameter(ParameterSetName = "Command")]
    [string]$Value,

    [string]$Agent = "global",
    [string]$EventId,
    [string]$ConfigPath,
    [switch]$NoSpeak
)

$ErrorActionPreference = "Stop"

function Get-SkillRoot {
    Split-Path -Parent (Split-Path -Parent $PSCommandPath)
}

function Get-ConfigPath {
    param([string]$ExplicitPath)
    if ($ExplicitPath) { return $ExplicitPath }
    if ($env:AGENT_VOICE_NOTIFIER_CONFIG) { return $env:AGENT_VOICE_NOTIFIER_CONFIG }
    if ($env:SYSTEM_VOICE_CONFIG) { return $env:SYSTEM_VOICE_CONFIG }
    return (Join-Path (Get-SkillRoot) "config\config.json")
}

function Get-StatePath {
    param([string]$ResolvedConfigPath)
    $dir = Split-Path -Parent $ResolvedConfigPath
    return (Join-Path $dir "state.json")
}

function Write-Diagnostic {
    param([string]$Text)
    try {
        $root = Get-SkillRoot
        $logDir = Join-Path $root "logs"
        if (-not (Test-Path -LiteralPath $logDir)) {
            New-Item -ItemType Directory -Path $logDir -Force | Out-Null
        }
        $line = "{0} {1}" -f (Get-Date).ToString("s"), $Text
        Add-Content -LiteralPath (Join-Path $logDir "diagnostics.log") -Value $line -Encoding UTF8
    } catch {
    }
}

function New-DefaultConfig {
    [ordered]@{
        enabled = $true
        default_behavior = $true
        language = "zh-TW"
        voice = "auto"
        speech = [ordered]@{
            rate_percent = 110
        }
        events = [ordered]@{
            attention = $true
            complete = $true
            failed = $true
        }
        anti_spam = [ordered]@{
            enabled = $true
            minimum_interval_seconds = 10
        }
        concurrency = [ordered]@{
            mode = "sequential"
            mutex_name = "Global\AgentVoiceNotifier"
            lock_timeout_seconds = 30
        }
        agents = [ordered]@{
            codex = [ordered]@{ default_behavior = $true }
            "claude-code" = [ordered]@{ default_behavior = $true }
            gemini = [ordered]@{ default_behavior = $true }
        }
    }
}

function Save-Config {
    param($Config, [string]$Path)
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    $Config | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $Path -Encoding UTF8
}

function Read-Config {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        $config = New-DefaultConfig
        Save-Config -Config $config -Path $Path
        return $config
    }
    try {
        return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        Write-Diagnostic "Config read failed: $($_.Exception.Message)"
        return New-DefaultConfig
    }
}

function Test-AgentDefault {
    param($Config, [string]$AgentName)
    if ($AgentName -and $AgentName -ne "global" -and $Config.agents.PSObject.Properties.Name -contains $AgentName) {
        $agentConfig = $Config.agents.$AgentName
        if ($null -ne $agentConfig.default_behavior) {
            return [bool]$agentConfig.default_behavior
        }
    }
    return [bool]$Config.default_behavior
}

function Read-State {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) {
        return [pscustomobject]@{ last_notifications = [pscustomobject]@{} }
    }
    try {
        return Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    } catch {
        Write-Diagnostic "State read failed: $($_.Exception.Message)"
        return [pscustomobject]@{ last_notifications = [pscustomobject]@{} }
    }
}

function Save-State {
    param($State, [string]$Path)
    try {
        $State | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $Path -Encoding UTF8
    } catch {
        Write-Diagnostic "State write failed: $($_.Exception.Message)"
    }
}

function Test-Suppressed {
    param($Config, [string]$StatePath, [string]$NotifyType, [string]$NotifyMessage, [string]$NotifyEventId)
    if (-not [bool]$Config.anti_spam.enabled) { return $false }

    $minimum = [int]$Config.anti_spam.minimum_interval_seconds
    $key = if ($NotifyEventId) { $NotifyEventId } else { "$NotifyType|$NotifyMessage" }
    $state = Read-State -Path $StatePath

    if ($null -eq $state.last_notifications) {
        $state | Add-Member -NotePropertyName last_notifications -NotePropertyValue ([ordered]@{}) -Force
    }

    $now = [DateTimeOffset]::UtcNow
    $existing = $state.last_notifications.PSObject.Properties | Where-Object { $_.Name -eq $key } | Select-Object -First 1
    if ($existing) {
        $last = [DateTimeOffset]::Parse([string]$existing.Value)
        if (($now - $last).TotalSeconds -lt $minimum) {
            return $true
        }
    }

    if ($state.last_notifications -is [System.Collections.IDictionary]) {
        $state.last_notifications[$key] = $now.ToString("o")
    } else {
        $state.last_notifications | Add-Member -NotePropertyName $key -NotePropertyValue $now.ToString("o") -Force
    }
    Save-State -State $state -Path $StatePath
    return $false
}

function Get-WindowsVoices {
    Add-Type -AssemblyName System.Speech
    $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
    try {
        return $synth.GetInstalledVoices() | ForEach-Object {
            [pscustomobject]@{
                Name = $_.VoiceInfo.Name
                Culture = $_.VoiceInfo.Culture.Name
                Gender = $_.VoiceInfo.Gender.ToString()
                Age = $_.VoiceInfo.Age.ToString()
                Enabled = $_.Enabled
            }
        }
    } finally {
        $synth.Dispose()
    }
}

function Set-VoicePreference {
    param($Config, [string]$VoiceName, [string]$Path)
    if ($Config.PSObject.Properties.Name -contains "voice") {
        $Config.voice = $VoiceName
    } else {
        $Config | Add-Member -NotePropertyName voice -NotePropertyValue $VoiceName -Force
    }
    Save-Config -Config $Config -Path $Path
    Write-Output "voice=$VoiceName"
}

function Resolve-VoiceSelection {
    param([string]$Selection, $Voices)

    $trimmed = ([string]$Selection).Trim()
    if ([string]::IsNullOrWhiteSpace($trimmed)) { return $null }
    if ($trimmed -ieq "q" -or $trimmed -ieq "quit") { return "__quit__" }
    if ($trimmed -ieq "auto" -or $trimmed -eq "0") { return "auto" }

    $index = 0
    if ([int]::TryParse($trimmed, [ref]$index)) {
        if ($index -ge 1 -and $index -le $Voices.Count) {
            return [string]$Voices[$index - 1].Name
        }
        return $null
    }

    $exact = $Voices | Where-Object { $_.Name -ieq $trimmed } | Select-Object -First 1
    if ($exact) { return [string]$exact.Name }

    $partial = $Voices | Where-Object { $_.Name -like "*$trimmed*" } | Select-Object -First 1
    if ($partial) { return [string]$partial.Name }

    return $null
}

function Invoke-ChooseVoice {
    param($Config, [string]$ResolvedConfigPath, [string]$Selection)

    try {
        $voices = @(Get-WindowsVoices | Where-Object { $_.Enabled })
        if ($voices.Count -eq 0) {
            Write-Output "No enabled Windows voices found."
            return
        }

        if (-not [string]::IsNullOrWhiteSpace($Selection)) {
            $resolvedVoice = Resolve-VoiceSelection -Selection $Selection -Voices $voices
            if ($resolvedVoice -and $resolvedVoice -ne "__quit__") {
                Set-VoicePreference -Config $Config -VoiceName $resolvedVoice -Path $ResolvedConfigPath
            } else {
                Write-Output "Voice selection not found: $Selection"
            }
            return
        }

        while ($true) {
            Write-Output "Available voices:"
            Write-Output "0. auto"
            for ($i = 0; $i -lt $voices.Count; $i++) {
                $voice = $voices[$i]
                Write-Output ("{0}. {1} ({2})" -f ($i + 1), $voice.Name, $voice.Culture)
            }
            Write-Output "q. cancel"

            $choice = Read-Host "Enter a voice number to preview, auto to preview automatic selection, or q"
            $resolvedChoice = Resolve-VoiceSelection -Selection $choice -Voices $voices
            if ($resolvedChoice -eq "__quit__") {
                Write-Output "Voice selection canceled."
                return
            }
            if (-not $resolvedChoice) {
                Write-Output "Voice selection not found: $choice"
                continue
            }

            Invoke-WithNotificationLock -Config $Config -Action {
                if ($resolvedChoice -eq "auto") {
                    Invoke-WindowsSpeech -Config $Config -Text "自動語音預覽。"
                } else {
                    Invoke-WindowsSpeech -Config $Config -Text "語音預覽。" -VoiceOverride $resolvedChoice
                }
            }

            $confirm = Read-Host "Use this voice? [Y/n]"
            if ($confirm -notmatch "^(n|no)$") {
                Set-VoicePreference -Config $Config -VoiceName $resolvedChoice -Path $ResolvedConfigPath
                return
            }
        }
    } catch {
        Write-Diagnostic "Voice selection failed: $($_.Exception.Message)"
        Write-Output "Voice selection failed."
    }
}

function Invoke-WindowsSpeech {
    param($Config, [string]$Text, [string]$VoiceOverride)
    Add-Type -AssemblyName System.Speech
    $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
    try {
        $speech = Get-SpeechConfig -Config $Config
        $synth.Rate = $speech.windows_rate
        $voice = if ($VoiceOverride) { $VoiceOverride } else { [string]$Config.voice }
        $language = [string]$Config.language
        if ($voice -and $voice -ne "auto") {
            try { $synth.SelectVoice($voice) } catch { Write-Diagnostic "Preferred voice unavailable: $voice" }
        } elseif ($language) {
            $candidate = Get-WindowsVoices | Where-Object { $_.Culture -eq $language -and $_.Enabled } | Select-Object -First 1
            if ($candidate) {
                try { $synth.SelectVoice($candidate.Name) } catch { Write-Diagnostic "Locale voice unavailable: $($candidate.Name)" }
            }
        }
        $synth.Speak($Text)
    } finally {
        $synth.Dispose()
    }
}

function Get-SpeechConfig {
    param($Config)

    $ratePercent = 110
    if ($null -ne $Config.speech -and $null -ne $Config.speech.rate_percent) {
        $ratePercent = [int]$Config.speech.rate_percent
    }

    $ratePercent = [Math]::Max(50, [Math]::Min(250, $ratePercent))
    $windowsRate = [int][Math]::Round(($ratePercent - 100) / 10)
    $windowsRate = [Math]::Max(-10, [Math]::Min(10, $windowsRate))

    [pscustomobject]@{
        rate_percent = $ratePercent
        windows_rate = $windowsRate
    }
}

function Get-ConcurrencyConfig {
    param($Config)
    $mode = "sequential"
    $mutexName = "Global\AgentVoiceNotifier"
    $timeoutSeconds = 30

    if ($null -ne $Config.concurrency) {
        if ($Config.concurrency.mode) { $mode = [string]$Config.concurrency.mode }
        if ($Config.concurrency.mutex_name) { $mutexName = [string]$Config.concurrency.mutex_name }
        if ($null -ne $Config.concurrency.lock_timeout_seconds) { $timeoutSeconds = [int]$Config.concurrency.lock_timeout_seconds }
    }

    [pscustomobject]@{
        mode = $mode
        mutex_name = $mutexName
        lock_timeout_seconds = $timeoutSeconds
    }
}

function Invoke-WithNotificationLock {
    param($Config, [scriptblock]$Action)

    $concurrency = Get-ConcurrencyConfig -Config $Config
    if ($concurrency.mode -ne "sequential") {
        & $Action
        return
    }

    $mutex = $null
    $hasHandle = $false
    try {
        $mutex = New-Object System.Threading.Mutex($false, $concurrency.mutex_name)
        $timeout = [TimeSpan]::FromSeconds([Math]::Max(0, $concurrency.lock_timeout_seconds))
        $hasHandle = $mutex.WaitOne($timeout)
        if (-not $hasHandle) {
            Write-Diagnostic "Notification skipped: lock timeout after $($concurrency.lock_timeout_seconds)s"
            return
        }
        & $Action
    } catch {
        Write-Diagnostic "Notification lock failed: $($_.Exception.Message)"
        try { & $Action } catch { Write-Diagnostic "Notification action failed after lock fallback: $($_.Exception.Message)" }
    } finally {
        if ($hasHandle -and $mutex) {
            try { $mutex.ReleaseMutex() | Out-Null } catch { Write-Diagnostic "Notification lock release failed: $($_.Exception.Message)" }
        }
        if ($mutex) {
            $mutex.Dispose()
        }
    }
}

function Invoke-Notification {
    param([string]$NotifyType, [string]$NotifyMessage)
    try {
        $resolvedConfigPath = Get-ConfigPath -ExplicitPath $ConfigPath
        $config = Read-Config -Path $resolvedConfigPath

        if (-not [bool]$config.enabled) { return }
        if (-not (Test-AgentDefault -Config $config -AgentName $Agent)) { return }
        if ($config.events.PSObject.Properties.Name -contains $NotifyType) {
            if (-not [bool]$config.events.$NotifyType) { return }
        }
        if ([string]::IsNullOrWhiteSpace($NotifyMessage)) {
            Write-Diagnostic "Notification skipped: empty message"
            return
        }

        $statePath = Get-StatePath -ResolvedConfigPath $resolvedConfigPath
        if (Test-Suppressed -Config $config -StatePath $statePath -NotifyType $NotifyType -NotifyMessage $NotifyMessage -NotifyEventId $EventId) {
            return
        }

        if ($NoSpeak -or $env:AGENT_VOICE_NOTIFIER_DRY_RUN -eq "1" -or $env:SYSTEM_VOICE_DRY_RUN -eq "1") {
            Write-Output "dry-run: $NotifyType $NotifyMessage"
            return
        }

        Invoke-WithNotificationLock -Config $config -Action {
            if ($IsWindows -or $env:OS -eq "Windows_NT") {
                Invoke-WindowsSpeech -Config $config -Text $NotifyMessage
            } elseif ($IsMacOS -and (Get-Command say -ErrorAction SilentlyContinue)) {
                & say $NotifyMessage | Out-Null
            } else {
                Write-Diagnostic "No supported local TTS backend detected"
            }
        }
    } catch {
        Write-Diagnostic "Notification failed: $($_.Exception.Message)"
    }
}

function Invoke-Doctor {
    param($Config, [string]$ResolvedConfigPath)
    $root = Get-SkillRoot
    [pscustomobject]@{
        os = [System.Runtime.InteropServices.RuntimeInformation]::OSDescription
        config_path = $ResolvedConfigPath
        config_exists = (Test-Path -LiteralPath $ResolvedConfigPath)
        enabled = [bool]$Config.enabled
        default_behavior = [bool]$Config.default_behavior
        language = [string]$Config.language
        voice = [string]$Config.voice
        rate_percent = (Get-SpeechConfig -Config $Config).rate_percent
        windows_speech_rate = (Get-SpeechConfig -Config $Config).windows_rate
        concurrency_mode = (Get-ConcurrencyConfig -Config $Config).mode
        lock_timeout_seconds = (Get-ConcurrencyConfig -Config $Config).lock_timeout_seconds
        windows_speech_available = [bool]($IsWindows -or $env:OS -eq "Windows_NT")
        codex_integration = (Test-Path -LiteralPath (Join-Path $root "integrations\codex\AGENTS.md"))
        claude_code_integration = (Test-Path -LiteralPath (Join-Path $root "integrations\claude-code\CLAUDE.md"))
        gemini_integration = (Test-Path -LiteralPath (Join-Path $root "integrations\gemini\GEMINI.md"))
    } | Format-List
}

try {
    $resolved = Get-ConfigPath -ExplicitPath $ConfigPath
    $config = Read-Config -Path $resolved

    if ($PSCmdlet.ParameterSetName -eq "Command") {
        switch ($Command) {
            "enable" {
                $config.enabled = $true
                Save-Config -Config $config -Path $resolved
                Write-Output "enabled=true"
            }
            "disable" {
                $config.enabled = $false
                Save-Config -Config $config -Path $resolved
                Write-Output "enabled=false"
            }
            "status" {
                [pscustomobject]@{
                    enabled = [bool]$config.enabled
                    default_behavior = [bool]$config.default_behavior
                    agent = $Agent
                    agent_default_behavior = (Test-AgentDefault -Config $config -AgentName $Agent)
                    language = [string]$config.language
                    voice = [string]$config.voice
                    rate_percent = (Get-SpeechConfig -Config $config).rate_percent
                    windows_speech_rate = (Get-SpeechConfig -Config $config).windows_rate
                    concurrency_mode = (Get-ConcurrencyConfig -Config $config).mode
                    lock_timeout_seconds = (Get-ConcurrencyConfig -Config $config).lock_timeout_seconds
                    config = $resolved
                } | Format-List
            }
            "doctor" {
                Invoke-Doctor -Config $config -ResolvedConfigPath $resolved
            }
            "voices" {
                try { Get-WindowsVoices | Format-Table -AutoSize } catch { Write-Diagnostic "Voice listing failed: $($_.Exception.Message)" }
            }
            "choose-voice" {
                Invoke-ChooseVoice -Config $config -ResolvedConfigPath $resolved -Selection $Value
            }
            "test" {
                $messages = @{
                    attention = "User attention is needed. Please confirm the next step."
                    complete = "Voice notification test succeeded."
                    failed = "Task failed. Manual inspection is needed."
                }
                Invoke-Notification -NotifyType $TestType -NotifyMessage $messages[$TestType]
            }
            "set-default" {
                if ($Value -notin @("true", "false")) {
                    Write-Output "Value must be true or false."
                    exit 0
                }
                $config.default_behavior = ($Value -eq "true")
                Save-Config -Config $config -Path $resolved
                Write-Output "default_behavior=$($config.default_behavior.ToString().ToLowerInvariant())"
            }
            "install" {
                Save-Config -Config $config -Path $resolved
                Write-Output "install complete: config=$resolved"
            }
            "uninstall" {
                Write-Output "uninstall is manual: remove this agent-voice-notifier directory or unlink copied integration files."
            }
        }
    } else {
        Invoke-Notification -NotifyType $Type -NotifyMessage $Message
    }
} catch {
    Write-Diagnostic "CLI failed: $($_.Exception.Message)"
}

exit 0


