# Tune this Orca session

Only your own authorized local structured Windows chat. Tested with Codex workers on Orca 1.4.324. Other versions, providers (including Claude), TUI and paired servers unverified. Exclude remote, paired and TUI sessions. Internal RPC may change. Never change another session, permissions or defaults.

## Start

Requires Python 3.11+ and Orca. No packages. For skill discovery install the checkout once as `orca-session-tuner` in the provider's approved skills directory before starting a chat. For standalone use run directly in the extracted checkout. In PowerShell set the current directory to the folder containing this file. From another directory replace `tuner.py` with its quoted absolute path.

```powershell
python -B tuner.py --help
python -B -m unittest -v
python -B tuner.py show
```

Help and offline tests need no session. Run show and set from inside the target chat. Orca injects ORCA_STRUCTURED_SESSION=1, ORCA_AGENT_SESSION_ID (canonical UUID), ORCA_AGENT_SESSION_SPAWN_TOKEN and ORCA_USER_DATA_PATH. The CLI reads the runtime metadata there and uses the local named pipe. It checks spawn token presence only. Orca authorizes calls. Never set, copy or log credentials or override injected context. No session argument.

## Read all choices

`show` returns one JSON object. Save `session` and `before` for identity and rollback. `before.model` and `before.effort` are the saved values. `models` maps every ID returned by agentSession.options for this session to its ordered effort values. No paging. To print every pair without table truncation run this instead of plain show.

```powershell
$raw = python -B tuner.py show
if ($LASTEXITCODE -ne 0) { throw 'show failed' }
$s = $raw | ConvertFrom-Json
$s.session
$s.before
$s.models.PSObject.Properties | ForEach-Object { "$($_.Name)  [$($_.Value -join ', ')]" }
```

Use only this session's list. `orca agent models --agent codex --json` lists launch options. It cannot establish which pairs this running chat accepts.

## Change and restore

Use literal listed IDs in place of MODEL and LEVEL. Examples below are alternatives. Only change settings on request or within delegated authority. Repeated failure alone grants no permission. For a request to raise effort one step, keep the model and choose the next higher supported level. Stop at the limit. Ask if order or cost is unclear.

```powershell
python -B tuner.py set --effort LEVEL --dry-run
python -B tuner.py set --effort LEVEL
python -B tuner.py set --model MODEL --dry-run
python -B tuner.py set --model MODEL
python -B tuner.py set --model MODEL --effort LEVEL --dry-run
python -B tuner.py set --model MODEL --effort LEVEL
python -B tuner.py show
```

1. Omitted field keeps its saved value. Empty effort list accepts only an already null effort. No explicit null reset. If the new model lacks the old effort, choose both together.
2. Preview first. Compare session, before and planned. Stop on drift. Preview validates choices only. It does not check write permission.
3. Remove --dry-run. The CLI checks the history tail session and positive runtime fence. It writes only changed fields, model first. Separate writes can partially succeed.
4. Require exit 0, same session and after equal to planned. Run show again. Compare before with after. To lower effort again or restore, preview and set the saved original pair if still listed and authorized. Repeat verification.

## Verify execution

Saved options do not prove execution. End the turn and request a follow-up. On that next turn run `python -B tuner.py show` again. Require the original session UUID and the requested pair in before.

For dispatched workers, the coordinator uses the dispatch ID from worker-start, not the session UUID. Replace DISPATCH and COORDINATOR with the dispatch ID and coordinator handle (including its prefix). To apply a saved change immediately while the worker is busy, first ensure its work can safely stop. Only the coordinator sends the following interrupt. It ends the running turn when supported.

```powershell
orca orchestration send --from COORDINATOR --to dispatch:DISPATCH --interrupt --subject 'Resume' --body 'Continue the same task. Verify your session and saved options now.'
```

A stop request is not proof of resumption. If queued, let the turn finish and wait for delivery. For an idle worker reply to its question or send normal input. Once the next turn starts, the coordinator runs this check and reports the result to the worker.

```powershell
orca orchestration worker-show --dispatch DISPATCH --json
```

Require `result.settings.runtime.source` equal to `admitted` and runtime.model and runtime.effort equal to the target. Configured launch values can stay unchanged. Match the worker's next-turn UUID too. If missing, stale, mismatched or outside a dispatch without admission evidence, report only what was verified. Never infer admission from show or a model's self-report.

## Stop on failure

Exit 0 means success. Exit 2 means syntax error. Check --help and fix arguments. Exit 1 means stop. After any possible write, inspect with show only if authorized. Never retry a permission refusal or replay a failed write blindly.

| Error | Meaning and action |
| --- | --- |
| local chat required / badly formed hexadecimal UUID string | Wrong context or missing session identity. Return to an authorized local structured chat. |
| local pipe required / StopIteration | No valid local named pipe. Check the running Orca host. Never redirect transport. |
| set needs model or effort | Supply at least one selection to set and none to show. |
| unsupported selection | Pair absent. Refresh show and choose compatible values. |
| session mismatch | Wrong history session or invalid fence. Stop and verify session identity. |
| short write / invalid reply / reply mismatch | Incomplete send, closed or oversized response (about 16 MiB limit), or wrong request ID. Inspect saved state before deciding what remains. Pipe I/O has no timeout. |
| refused / server code | Orca rejected a request. Stop and report the code. |
| readback differs | Saved pair differs. Compare after and fresh show with the original pair. Report partial writes. |
| PermissionError / FileNotFoundError / other OSError | Access denied, missing metadata or transport failure. Check host availability and permissions without changing them. |
| KeyError / JSONDecodeError / TypeError / AttributeError / other exception | Missing environment or reply fields, malformed data or incompatible runtime. Report the error and Orca version. Stop until compatibility is verified. |
