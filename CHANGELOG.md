# Changelog

## 0.2.1

- Validate the Windows build and installation on main. Only version tags publish release assets.

## 0.2.0

- Replace the Windows Python CLI with PowerShell 5.1 and 7 scripts. Use single-dash parameters such as -Effort and -DryRun.
- Ship a skill ZIP, SHA-256 checksum and standalone installer with each release.
- Let coordinators request changes from verified direct local workers. Only the worker writes its own settings.
- Add done and keep modes. Run finish before worker_done to restore or retain the pair and notify the coordinator. Forced termination can skip restoration.
- Add offline tests and tag-based GitHub Releases.

## 0.1.1

- Expand skill discovery for effort changes, model selection and restoration.
- Document the full session catalog, error recovery, coordinator interrupts and next-turn verification.
- Add a visual walkthrough and example requests. CLI behavior is unchanged.

## 0.1.0

- List the current model, effort and available pairs.
- Preview and save authorized changes to the calling session with readback.
- Include an installable Orca skill and offline tests.
