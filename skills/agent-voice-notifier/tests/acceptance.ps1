[CmdletBinding()]
param()

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
$script = Join-Path $root "scripts\speak.ps1"
$tmp = Join-Path $env:TEMP ("agent-voice-notifier-test-" + [guid]::NewGuid().ToString("N"))
$config = Join-Path $tmp "config.json"

New-Item -ItemType Directory -Path $tmp -Force | Out-Null
Copy-Item -LiteralPath (Join-Path $root "config\config.json") -Destination $config

try {
    $env:AGENT_VOICE_NOTIFIER_DRY_RUN = "1"

    & $script -Command status -ConfigPath $config | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "status failed" }

    $disabled = & $script -Command disable -ConfigPath $config
    if ($disabled -notmatch "enabled=false") { throw "disable did not persist" }

    $silent = & $script -Type complete -Message "Done." -ConfigPath $config
    if ($silent) { throw "disabled notification produced output" }

    $enabled = & $script -Command enable -ConfigPath $config
    if ($enabled -notmatch "enabled=true") { throw "enable did not persist" }

    $voice = & $script -Command choose-voice -Value auto -ConfigPath $config
    if ($voice -notmatch "voice=auto") { throw "choose-voice auto did not persist" }

    $spoken = & $script -Type attention -Message "User attention is needed. Choose the deployment target." -EventId "case-4" -ConfigPath $config
    if ($spoken -notmatch "dry-run: attention") { throw "attention dry run did not execute" }

    $suppressed = & $script -Type attention -Message "User attention is needed. Choose the deployment target." -EventId "case-4" -ConfigPath $config
    if ($suppressed) { throw "duplicate event was not suppressed" }

    & $script -Command test -TestType failed -ConfigPath $config | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "test failed did not return success" }

    Write-Output "acceptance passed"
} finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item Env:\AGENT_VOICE_NOTIFIER_DRY_RUN -ErrorAction SilentlyContinue
}

