# Dexter: Homicidal Tendencies — development rules
Maximize meaningful progress per AI/time/compute/SSD cost without sacrificing correctness.
## Scope and authorization
- Work only on the current milestone and requested branch; preserve approved designs, saves, and unrelated edits.
- Document unrelated minor issues; fix out-of-scope issues immediately only for serious security, data-loss, or progression blockers, within user authorization.
- Keep substantial work on a development branch. Main/live merges, publication, access changes, destructive actions, and new scope require explicit user approval.
- Before editing, identify affected files, read existing implementations and relevant docs, choose the simplest maintainable fix; no speculative optimization or rewrites. Do not search the internet unless new external information is required.
## Verification budget
- Set a risk-based budget before each milestone: targeted native, browser, critical regressions, save compatibility, performance and release checks. If tests become unexpectedly expensive, identify why and reduce redundancy; never cap critical-defect verification.
- During implementation, run affected tests first (dialogue, collision, investigation, UI, audio, etc.); never weaken or skip necessary checks.
- Prefer fast native tests and existing short browser harnesses with deterministic conditions/waits; avoid repeated completed-mission replays and fragile fixed delays.
- On failure, diagnose and retest the affected flow; repeat an entire passing suite only for materially cross-system changes or unreliable results.
- At milestone completion, run one comprehensive pass covering new features, affected critical systems, save compatibility, browser and relevant performance; primary playthrough plus distinct important branches.
- Profile only for measurable regressions, significant rendering/simulation changes, or final verification; record reproducible baseline, isolate causes, stop when target is met; no marginal FPS churn.
- Reuse prior verified findings only when relevant code is unchanged; distinguish actual earned browser playthroughs from seeded/render-only tests.
## Storage and asset hard stops
- Hard stop: Import only vetted, properly licensed selected asset data with source/creator/license/size/SHA-256 recorded, bounded format and safe reference review; verify before import.
- Hard stop: Never execute downloaded scripts/installers or import unknown executables/unsafe archive content, actor scans, or reference-photo textures. Reuse approved assets.
- Hard stop: No unnecessary large downloads, tools/engine installs or duplicate assets; keep full game under 50 GB, compressed browser slice under 500 MB, cast under 45 MB and cast textures at 1K maximum.
- Prefer modular geometry, shared materials, existing animation/interaction/dialogue systems and data-driven missions; don't redesign finished environments repeatedly.
- Find vetted lightweight individual ordinary props when better than custom modeling; never copy engine trees. Record source/import/build/tool/free-space deltas; prefer project under 5 GB.
## Build and release
- Use Godot 4.7.2 Compatibility/GDScript, existing web templates and Playwright; keep one local candidate, export only when necessary.
- At milestone completion: implementation, required tests, candidate build and verification, authorized single publication, published verification.
- Correct and republish only for serious release-only defects; don't issue repeated cosmetic releases.
- Preserve source and prior builds; verify actual Git, CI and deployment separately; keep private preview separate from live.
## Canonical references and efficiency
- Current scope/gates: docs/ROADMAP.md; storage/design: docs/DESIGN.md; source and licenses: assets/CREDITS.md, docs/REFERENCE-CAST.md, docs/PROP-QUALITY.md, manifests.
- Verification: python -B tools/verify_project.py targeted --plan, then targeted --godot PATH; milestone: python -B tools/verify_project.py release --godot PATH (if needed --export-web --browser smoke or --browser campaign). CI uses this entry point; opt in to .githooks/pre-commit per clone. See docs/PLAYTEST-HANDOFF.md; publication requires separate approval.
- Use concise plans, reasoning and tool output; don't reread unchanged files, create giant temporary logs/screenshots, or repeat project history.
- Prioritize tested code over narration; record concrete evidence, limits and remaining risks.
