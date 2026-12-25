---
name: verify-dexter
description: "Explicit request only: verify Dexter's existing Godot project with targeted native checks, a release candidate and, when relevant, real-browser evidence. Uses the repository's verification entry point; no deployment."
---

# Verify Dexter

Use when explicitly invoked for the authorized Dexter checkout. Read AGENTS.md and docs/PLAYTEST-HANDOFF.md; ROADMAP.md owns current product scope (not this skill). Never use the original user's saved game, browser profile, main/live deployment or unrelated checkout. Do not install new tools, modify source to make tests pass, commit, push or publish as a side effect of verification.

## Choose the smallest meaningful gate

1. Identify repository root, current git branch/commit and dirty/staged paths. Confirm the intended candidate; preserve unrelated edits.
2. Doctor: confirm an existing Python 3 and Godot 4.7.2 standard Compatibility console binary; verify the resolved binary and version. For browser checks, confirm existing Node, compatible Playwright module/browser and local export templates, plus available storage. Use environment variables documented in docs/PLAYTEST-HANDOFF.md. Stop and report missing prerequisites rather than installing.
3. Preview deterministic selection: `python -B tools/verify_project.py targeted --plan` (use explicit `--paths`, `--staged`, or `--base` when appropriate). Run `python -B tools/verify_project.py targeted --godot PATH` for affected tests. Preserve all diagnostics. Do not treat plan mode or exit before tests as a pass.
4. At an approved milestone, run `python -B tools/verify_project.py release --godot PATH`. If the change requires browser acceptance, include `--export-web --browser smoke` for one coordinated fresh browser candidate; include `--browser campaign` only for actual campaign acceptance work. A native gate alone cannot establish browser behavior. Browser route options use existing scripts and isolated test-owned state; see references/features.md for relevant paths, expected results and limits.
5. For an affected special route not in the wrapper, use existing scripts and exact instructions in the handoff. Keep named evidence output in a unique disposable project/test directory; use test-owned loopback server, new browser context and explicit earned checkpoint/port where required. Never pass TEST_PROFILE pointing at user data. Record action, result and independent persistence/reload, plus source commit and hashes of the actual candidate. Seeded visuals are render-only.
6. Clean up only processes/ports/temporary state explicitly created by the test. Existing harnesses close their own browser and loopback server; if interrupted, verify owned handles and stop only those; keep screenshots, logs and result JSON until reviewed. If another task owns a process or the target is unavailable, report blocked. Do not claim actual Mac/Safari performance from Windows Chromium/WebKit.

Report commands selected and executed (including unrun/failed), evidence paths, pass/fail for each requested behavior, candidate identity/hash where relevant, limits and next necessary check. Do not perform release publication, change access, or merge. Fixes and release decisions belong to the separately authorized development task.
