# Orca Session Tuner

![Windows](https://img.shields.io/badge/Windows-local%20chat-0078D4)
![PowerShell](https://img.shields.io/badge/PowerShell-5.1%20%7C%207-5391FE)
![Orca](https://img.shields.io/badge/Orca-tested%20on%201.4.324-087F8C)
[![License](https://img.shields.io/badge/license-MIT-725AC1)](LICENSE)

**Give a difficult task more reasoning effort, then return to your usual settings.** Switch models inside a running Orca chat without losing the conversation. A coordinator can also ask a direct worker to tune itself for one task.

> “Which models can you use in this chat? Show me the reasoning levels for each.”

> “Raise your reasoning effort one step for this task and restore it when you finish.”

## Install on Windows

Open **Releases → Latest** in this repository. Download `install.ps1`, `orca-session-tuner.zip` and `orca-session-tuner.zip.sha256` from the same release into one folder. Review the installer and run it there in PowerShell. Replace the destination with a **new** folder in your agent's skill directory.

```powershell
.\install.ps1 -Source . -Destination 'YOUR_SKILLS_FOLDER\orca-session-tuner'
```

Look for **SHA256 verified** and **Installed**. The installer checks the ZIP before writing the skill and scripts together. Use a trusted release source. The checksum protects against corruption. Windows PowerShell 5.1 is enough. The launcher uses PowerShell 7 when available.

Start a local structured Orca chat with the skill available. You can also run the commands below from an installed folder inside a chat.

## Preview a change

```powershell
.\tuner.ps1 show
.\tuner.ps1 set -Effort medium -DryRun
.\tuner.ps1 set -Effort medium
```

Save the original pair in `before`. Each key in `models` lists a model's supported effort levels. Choose a listed value. Add `-Model MODEL_ID` to both set commands to switch models too. Omitted options keep their current values.

## Decide how long it lasts

| Choice | At task completion |
| --- | --- |
| Plain `set` | Keeps the choice until changed again. No tracking. |
| `-Mode done` | The worker's `finish` command restores the original pair and notifies the coordinator. |
| `-Mode keep` | The worker's `finish` command leaves the new pair in place and notifies the coordinator. |

```mermaid
flowchart LR
    A[Coordinator requests change] --> B[Worker previews and saves]
    B --> C[Next turn runs task]
    C --> D{Worker runs finish}
    D -->|done| E[Restore]
    D -->|keep| F[Keep]
    E --> G[Notify and verify]
    F --> G
```

For example, a coordinator can run `.\tuner.ps1 request -Worker DISPATCH -Effort medium -Mode done`. The worker checks the request and changes its own settings. **Run `.\tuner.ps1 finish` before sending worker_done.** A forced stop or crash before this signal can leave temporary settings in place. No background service runs.

Changes take effect on the next turn. Compare the new session ID and saved pair, then have the coordinator [verify the admitted runtime](README_AI.md#verify-execution).

## Limits and recovery

Model and effort are separate writes. If a change fails, stop and inspect the saved pair with `show` if authorized. Preview and set the original pair to restore it. Never retry a permission refusal.

Unofficial and unaffiliated with Orca or its maker. Internal RPC methods may change. Writes target only the calling chat. Requests require proof of an active direct local worker and Orca permission to deliver mail. Keep the injected environment intact. The tool provides no way around Orca authorization.

Tested with local structured Codex workers on Windows, Orca 1.4.324. The session options reader was checked against [upstream v1.4.324](https://github.com/stablyai/orca/tree/v1.4.324) at `d785a30f`. Other versions, Claude and other providers, terminal sessions, paired servers and remote sessions are untested.

## Development

Run `.\test.ps1` in each shell for offline tests. Run `.\pack.ps1` in a clean checkout to build the installation ZIP and checksum. Pushing a new version tag such as `v1.2.3` runs the public repository's release workflow on a standard Windows runner. It tests both shells, checks installation and publishes the assets with the built-in GitHub token.

[Agent reference](README_AI.md) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE)
