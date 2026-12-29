# Orca Session Tuner

Use only inside your own authorized local structured Orca chat on Windows. Requires Python 3.11+ and a trusted Orca environment. Tested on Orca 1.4.324 with Codex workers only. Claude, other providers, TUI, paired and remote sessions are unverified. Exclude TUI and remote use. Internal RPC can change. No authorization bypass. Never override injected variables, copy credentials, target another session or change defaults.

## Install

From the repository root in PowerShell, choose one mode.

- Standalone or disposable test. Run `git clone --no-local . ../orca-session-tuner-install` then `Set-Location ../orca-session-tuner-install` in a writable staging area with an unused destination. No packages or registration needed.
- Skill. Place this checkout once as `orca-session-tuner` in the provider's approved skill directory. Use the directory containing SKILL.md as the working directory.

## Run

```powershell
python -B tuner.py --help
python -B -m unittest -v
python -B tuner.py show
python -B tuner.py set --effort low --dry-run
python -B tuner.py set --model MODEL
python -B tuner.py set --effort LEVEL
python -B tuner.py set --model MODEL --effort LEVEL --dry-run
python -B tuner.py set --model MODEL --effort LEVEL
```

- Tests are offline. Help exits 0. Show returns JSON session, before and models. Save before for rollback. Replace MODEL and LEVEL with listed values. Omit a flag to keep its old value. A null effort is valid only for an empty effort list. No explicit null reset.
- Preview any set with --dry-run. Check planned. Without it, history tail supplies the session fence. Only changed fields are written, model first. Writes are separate. Check after and exit 0. To roll back, set the saved pair if still listed and authorized.
- End the turn. On the next turn run show again and compare session and before. For dispatched workers the coordinator checks `orca orchestration worker-show --dispatch ID --json` for settings.runtime.source admitted and the new pair. Configured launch values can stay unchanged. Readback alone proves only saved options.

## Failure

Exit 2 means invalid syntax. Exit 1 means stop. A write may have succeeded. If authorized, use show to inspect partial changes. Never retry a refusal.

- local chat required, badly formed hexadecimal UUID string, local pipe required, KeyError or StopIteration — missing or invalid session context, metadata, transport or reply fields.
- set needs model or effort — supply at least one selection for set and none for show. unsupported selection — pair absent from models.
- session mismatch — wrong history session or invalid fence. readback differs — saved pair differs from target.
- short write, invalid reply, reply mismatch — incomplete request, closed or oversized reply, or wrong request ID. Pipe I/O blocks without a timeout.
- refused or a server code — Orca rejected the call. PermissionError or OSError subclasses — access or transport failed. JSONDecodeError, TypeError, AttributeError or other exception names — unexpected data or runtime failure. Check compatibility before proceeding.
