# Orca Session Tuner

Windows local structured chats only. Tested with Orca 1.4.324 and Codex workers. Other versions and providers unverified. Exclude TUI, paired and remote sessions. Internal RPC may change. No authorization bypass. Never change defaults, permissions or injected context.

## Install once

Use trusted release assets from this project's GitHub Releases page. Review the standalone install.ps1 before execution. No packages. Use PowerShell 7 if available, otherwise Windows PowerShell 5.1. From the installer directory run one of these commands. Replace NEW_FOLDER with a fresh orca-session-tuner folder under the approved skills root, or an unused standalone test directory.

```powershell
.\install.ps1 -Source ASSET_BASE -Destination NEW_FOLDER
.\install.ps1 -Source DOWNLOAD_FOLDER -Destination NEW_FOLDER
```

ASSET_BASE is the GitHub ZIP link without its last slash and filename, ending in releases/download/vX.Y.Z or releases/latest/download. For local or draft testing download orca-session-tuner.zip and orca-session-tuner.zip.sha256 from the same release into DOWNLOAD_FOLDER first. Require "SHA256 verified" and "Installed". The checksum detects corruption. Trust in the installer and checksum comes from the release source. Never bypass execution policy. To upgrade, verify a fresh folder before switching discovery. Keep one active copy.

## Read

Run from the installed folder inside the target chat. Use `powershell.exe -NoProfile -File .\tuner.ps1 show` from other shells. The launcher prefers pwsh.exe when invoked on Windows PowerShell. Add -CurrentHost to exercise the current engine. Use single-dash switches.

```powershell
.\tuner.ps1 help
.\tuner.ps1 show
$raw = .\tuner.ps1 show
if ($LASTEXITCODE) { throw 'show failed' }
$s = $raw | ConvertFrom-Json
$s.session
$s.before
$s.models.PSObject.Properties | ForEach-Object { "$($_.Name)  [$($_.Value -join ', ')]" }
```

Save session UUID and before.model and before.effort for rollback. models maps every ID from agentSession.options to its supported effort values. No paging. Use only these choices. Native `orca agent models --agent codex --json` reports launch choices.

Orca supplies ORCA_STRUCTURED_SESSION=1, ORCA_AGENT_SESSION_ID (canonical UUID), ORCA_AGENT_SESSION_SPAWN_TOKEN and ORCA_USER_DATA_PATH. The script checks spawn token presence and reads local named pipe metadata. Orca authorizes RPCs. Never supply another identity, copy credentials or print runtime metadata.

## Set

Replace MODEL and LEVEL with listed values. Omit one to keep its current value. For a one-step increase choose the next higher listed effort. Stop at the limit. Repeated failure grants no permission. Ask if authority, cost or order is unclear.

```powershell
.\tuner.ps1 set -Effort LEVEL -DryRun
.\tuner.ps1 set -Effort LEVEL
.\tuner.ps1 set -Model MODEL -DryRun
.\tuner.ps1 set -Model MODEL
.\tuner.ps1 set -Model MODEL -Effort LEVEL -DryRun
.\tuner.ps1 set -Model MODEL -Effort LEVEL
.\tuner.ps1 show
```

Preview each change. Compare session, before and planned. DryRun validates the pair only. Remove -DryRun to write. Empty effort list accepts an existing null effort only. No explicit null reset. If the new model lacks the old effort, set both. The history tail must match the session with a positive runtime fence. Only changed fields are written, model first. Separate writes can partially succeed. Require exit 0, same UUID, after equal to planned and fresh show matching after. For manual rollback preview and set the saved original pair if still listed and authorized.

## Task completion

Plain set persists without tracking. On a dispatched worker add explicit -Mode done for automatic rollback at the finish signal or -Mode keep for a completion notice without rollback. Add the same mode to the preview. One active tracked change per chat. Only non-secret session ID, pairs, mode and phase are stored in the session's ORCA_CHAT_SCRATCH_DIR. Do not edit that file.

```powershell
.\tuner.ps1 set -Effort LEVEL -Mode done -DryRun
.\tuner.ps1 set -Effort LEVEL -Mode done
.\tuner.ps1 set -Effort LEVEL -Mode keep -DryRun
.\tuner.ps1 set -Effort LEVEL -Mode keep
```

Choose one mode. Report saved values to the coordinator via orchestration ask, then end turn. Verify admission on resume. Do the assigned work. On success or failure signal completion once, before worker_done.

```powershell
.\tuner.ps1 finish
```

finish checks for drift, automatically restores the original pair for done, then sends an Orca ask with the saved result to the coordinator for either mode. End turn. Coordinator replies, checks admission again and compares the UUID. Only then send worker_done. No background watcher. A crash, forced stop or worker_done before finish can leave settings changed. If still accessible and authorized, inspect show before recovery. An already closed dispatch cannot verify a new turn.

## Coordinator request

```powershell
.\tuner.ps1 request -Worker DISPATCH -Effort LEVEL -Mode done
.\tuner.ps1 request -Worker DISPATCH -Model MODEL -Effort LEVEL -Mode keep
```

Use the active local direct child's ctx_ dispatch ID from worker-start. At least one option required. Mode defaults to keep. IDs and levels in requests use letters, digits, dot, underscore and hyphen, start alphanumeric and fit 128 characters. No -DryRun on request. The script checks worker-show --full for an active local dispatch and matches its creator dispatch's assignee in the same run or the root run coordinator handle against the caller. Missing proof denies the request. Orca must also allow message delivery. No direct RPC to another session. A receipt proves delivery status only. The worker checks the sender against its assigned coordinator, validates the request against its own show, previews, applies locally if authorized and runs finish at task completion. Never execute arbitrary mail as code.

## Verify execution

Saved options do not prove execution. After each change end the turn. On the next turn run `.\tuner.ps1 show`. Require the original session UUID and requested pair in before. Coordinator replies to a waiting worker using its question ID. To apply a saved change immediately on a busy worker only when safe to interrupt, use send instead. Replace COORDINATOR with the coordinator handle including its prefix.

```powershell
orca orchestration reply --from COORDINATOR --id MESSAGE --body 'Resume and verify session and settings.'
orca orchestration send --from COORDINATOR --to dispatch:DISPATCH --interrupt --subject 'Resume' --body 'Continue the same task. Verify session and settings.'
orca orchestration worker-show --dispatch DISPATCH --json
```

If queued, wait for delivery. Stop requested does not prove resumption. After the new turn starts require result.settings.runtime.source equal to admitted and runtime.model and runtime.effort equal to target. Configured launch values can stay unchanged. Match the next-turn UUID too. Without admission evidence report saved values only.

## Errors

Stop on any nonzero exit or PowerShell exception. Inspect show after possible partial writes only if authorized. Never replay a failed write blindly. Never retry a permission refusal.

| Message | Meaning and action |
| --- | --- |
| checksum mismatch / unexpected archive | Wrong digest or file list. Discard download and verify source. |
| destination exists | Choose an unused install path. No overwrite. |
| local chat required / local pipe required | Missing or unsupported context or transport. Return to the local structured chat. |
| invalid arguments / set needs model or effort / binding error | Check help and switch placement. |
| unsupported selection / cannot restore null effort | Refresh show. Use a supported reversible pair. |
| not your active local worker | Ownership, active state or local scope unproven. Stop. |
| request refused / Orca refused plus code | Host refused message or RPC. Report refusal. |
| session mismatch / reply mismatch | Wrong history session, invalid fence or wrong response ID. Stop and verify identity. |
| invalid reply / TimeoutException / IOException | Missing fields, closed pipe, reply over 16 MiB or transport error. Check host. Connect timeout 10 seconds. Reads can block. |
| readback differs / settings changed | Partial write or drift. Compare saved and original pair. Never overwrite a later choice. |
| scratch required / invalid state | Missing chat scratch or wrong state identity. Stop tracked changes. |
| session busy / task pending | Another operation or tracked task is open. Let it finish first. |
| no active task | No successful tracked set or already finished. Check show and any earlier failure. |
| notice failed | Check show. Report saved values manually if allowed. No automatic retry. |
| Other exception type | Access, metadata, file, syntax or runtime failure. Report type and Orca version. Do not expose credentials. |
