# Orca Session Tuner

![Windows](https://img.shields.io/badge/Windows-local%20chat-0078D4)
![Python](https://img.shields.io/badge/Python-3.11%2B-3776AB)
![Orca](https://img.shields.io/badge/Orca-tested%20on%201.4.324-087F8C)
[![License](https://img.shields.io/badge/license-MIT-725AC1)](LICENSE)

**Give a difficult problem more reasoning effort without starting a new chat.** Switch models, keep the conversation, then return to your usual settings when the hard part is over.

```mermaid
flowchart LR
    A[See available choices] --> B[Preview a pair]
    B --> C[Save in this chat]
    C --> D[Verify on the next turn]
```

## Ask your agent

Install the folder as `orca-session-tuner` in your provider's skills directory before starting a local structured Orca chat. Try one of these requests.

> Which models can you use in this chat, and what effort levels does each support?

> Raise your reasoning effort one level for this problem. Remember the original setting.

> Restore the model and effort you saved earlier.

## Try it without installing a skill

Download the release source from the Tags page or clone the repository. You need Windows, Python 3.11 or newer and a running local structured Orca chat. No package installation required. Have the agent run these commands from the extracted folder inside that chat.

**1 · See the choices**

```powershell
python -B tuner.py show
```

Save the session ID and the original pair in `before`. Each key under `models` is a model ID. Its list gives the effort levels that model accepts.

**2 · Preview the change**

```powershell
python -B tuner.py set --effort medium --dry-run
```

Check that the current model lists `medium`. To switch models too, add `--model` followed by a listed ID to both commands. Omitted options keep their saved values.

**3 · Save and verify**

```powershell
python -B tuner.py set --effort medium
python -B tuner.py show
```

Compare `after` with the preview. The next turn uses the saved choice. Ask the agent to check again on that turn. For dispatched workers, a coordinator can [verify the running model or interrupt a busy turn](README_AI.md#verify-execution).

| What changes | What stays the same |
| --- | --- |
| This chat's saved model or effort | Session ID and conversation |
| Settings for the next turn | Launch defaults and other workers |

## Limits and recovery

Model and effort are separate writes. If a change fails, stop and inspect the saved pair with `show` if authorized. To restore the original settings, preview and set the original pair again. Never retry a permission refusal.

This unofficial tool is unaffiliated with Orca or its maker. Internal RPC methods may change. It targets only the calling session and provides no way around Orca authorization. Keep Orca's injected environment intact. Environment checks alone cannot enforce authorization.

Tested on Windows with local structured Codex workers on Orca 1.4.324. We checked the installed version against [upstream v1.4.324](https://github.com/stablyai/orca/tree/v1.4.324) at `d785a30f` and inspected its session options reader. Other versions, Claude and other providers, terminal sessions, paired servers and remote sessions remain untested.

Run `python -B -m unittest -v` for offline tests.

[Agent reference](README_AI.md) · [Changelog](CHANGELOG.md) · [MIT license](LICENSE)
