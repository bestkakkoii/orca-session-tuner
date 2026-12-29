# Orca Session Tuner

Change the model or reasoning effort of a running Orca chat from inside that chat. Keep the conversation and session ID. The new choice applies on the next turn.

Unofficial and unaffiliated with Orca or its maker. This tool uses internal RPC methods that may change. It targets only the calling session and provides no way around Orca authorization. Use it only with the original, trusted environment Orca supplies. Environment checks are not a security boundary.

## Quick start

You need a local structured Orca chat on Windows and Python 3.11 or later. Download and extract the release source, or clone this repository. No dependencies to install. For skill discovery, place the folder named `orca-session-tuner` in your provider's skill directory.

Ask the agent in that chat to run these commands from the extracted folder.

```powershell
python -B tuner.py show
python -B tuner.py set --effort medium --dry-run
python -B tuner.py set --effort medium
```

First check that the current model lists `medium`. To switch models too, add `--model` followed by an ID from the list to both set commands. Save the original pair so you can set it again later. Each omitted option keeps its previous value.

Compare the preview with the saved result. Model and effort are written separately. If a write fails, stop and inspect the saved options with `show` if permitted. Never retry a refusal. Start another turn to use the new settings. Launch defaults stay unchanged.

## Compatibility

Tested on Windows with Orca 1.4.324 and a local structured Codex worker. The live test changed both settings and checked the next admitted turn in the same session. We checked the installed version against [upstream v1.4.324](https://github.com/stablyai/orca/tree/v1.4.324) at `d785a30f` and inspected its session options reader. Other releases, Claude and other providers, interactive terminal sessions, paired servers and remote sessions are untested.

Run `python -B -m unittest -v` for offline tests. See [the agent reference](README_AI.md) for installation modes, verification and errors.

[MIT license](LICENSE) · [Release notes](CHANGELOG.md)
