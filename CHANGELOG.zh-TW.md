# 版本紀錄

語言：[English](CHANGELOG.md) | 正體中文

此檔案記錄本專案的重要變更。

本專案遵循 Semantic Versioning。

## [0.1.0] - 2026-08-20

本機使用的初始未發布基線。

包含：

1. 針對 `attention`、`complete`、`failed` 的事件式語音通知。
2. Agent 正常工作期間預設保持靜默。
3. 透過 `System.Speech` 使用 Windows 原生 TTS。
4. macOS/Linux shell wrapper，會在可用時使用本機 TTS backend。
5. 持久化設定，涵蓋啟用狀態、預設行為、個別 Agent override、語音、語速、事件、anti-spam 與 concurrency。
6. 重複通知抑制與循序通知鎖定。
7. Windows 互動式語音試聽與選擇。
8. Codex、Claude Code、Gemini 整合指引。

