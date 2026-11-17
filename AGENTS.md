# CODEX — PERMANENT DEVELOPMENT EFFICIENCY POLICY

Apply these instructions to all future development of Dexter: Homicidal Tendencies.

**My priority is maximum meaningful development progress per unit of AI usage, elapsed time, computation, and SSD storage.**

The previous milestone required excessive repeated browser testing, profiling, debugging, screenshots, builds, and deployment cycles.

I want a more efficient development process without sacrificing correctness or delivering broken features.

## 1. Stop excessive testing loops

Use risk-based testing.

### During implementation

Run only targeted tests relevant to the files or systems changed.

Examples:
- Character dialogue changes → dialogue tests.
- Collision changes → collision tests.
- Investigation changes → investigation tests.
- UI changes → focused UI tests.
- Audio changes → audio playback checks.

Do not rerun the entire game after every small modification.

### At milestone completion

Perform one comprehensive verification pass covering:

- Newly implemented features
- Critical existing systems affected by the changes
- Save compatibility
- Browser functionality
- Relevant performance regressions

A failed test should trigger a focused diagnosis and retest.

Only repeat the complete verification pass when a fix could materially affect multiple systems.

Never remove necessary tests merely to reduce usage.

## 2. Limit repeated browser automation

Browser automation appears to be a major source of development overhead.

During implementation:
- Prefer fast native tests.
- Use short, targeted browser checks.
- Reuse existing test scripts.
- Avoid reopening the entire investigation unnecessarily.
- Avoid repeatedly replaying the same completed mission.

For milestone acceptance, complete one primary browser playthrough and the additional distinct routes necessary to verify important branches.

Do not repeat an already passing route unless relevant code has changed or a test result is unreliable.

Use deterministic tests and appropriate waits instead of fragile fixed delays.

## 3. Stop unnecessary repeated performance profiling

Do not benchmark performance after every small code change.

Profile only when:

- A measurable performance regression appears.
- A significant rendering or simulation system changes.
- A milestone reaches its final verification stage.

Record a reproducible baseline.

When investigating a bottleneck, isolate likely causes before making changes.

Do not repeatedly profile unrelated systems.

Once performance meets the agreed target and no regression is observed, continue development.

Do not spend extensive time chasing marginal FPS improvements unless they affect the player's experience.

## 4. Reduce expensive asset and environment work

Prefer existing assets and reusable systems.

Do not repeatedly redesign completed environments.

Use:
- Modular geometry
- Shared materials
- Reusable character animations
- Existing interaction components
- Existing dialogue systems
- Data-driven missions

Find vetted lightweight assets for complex ordinary props when sourcing them is faster and safer than constructing them manually.

Avoid unnecessary large downloads, new tools, engine installations, and duplicate assets.

Maintain the existing storage policy.

## 5. Build and deployment strategy

Do not publish a new browser release after every small fix.

During development:
- Use local builds when necessary.
- Run targeted native tests first.
- Avoid repeated full exports.
- Keep one current candidate build.

At milestone completion:
1. Finish the implementation.
2. Run required tests.
3. Produce the release candidate.
4. Verify it.
5. Publish once.
6. Verify the published build.

If a serious release-only issue appears, fix it and publish a corrected version.

Do not unnecessarily create multiple releases for minor cosmetic issues.

## 6. Avoid excessive investigation

Before beginning a task:

1. Identify the specific files and systems involved.
2. Review relevant existing implementations.
3. Choose a simple solution.
4. Implement it.
5. Test it appropriately.

Do not repeatedly research decisions that have already been made.

Do not search the internet unless new external information is required.

Avoid speculative optimization and architectural rewrites.

Prefer the simplest maintainable solution that satisfies the requirement.

## 7. Keep development focused

Work on the current milestone only.

Do not expand scope unnecessarily.

If you discover an unrelated minor issue, document it and continue.

Fix unrelated issues immediately only when they create a serious security, data-loss, or progression problem.

Do not spend significant time polishing features that are not necessary for the current milestone.

## 8. Establish a test budget

Before each milestone, determine:

- Required native tests
- Required browser tests
- Critical regression tests
- Performance verification needed
- Release verification requirements

Use this as a testing budget.

If testing becomes unexpectedly expensive, identify why and reduce redundant work.

This is not a fixed limit on tests. Critical defects must still be investigated and fixed.

The objective is eliminating redundant verification, not eliminating meaningful verification.

## 9. Minimize AI-agent usage

Use concise reasoning and tool output.

Avoid repeatedly reading unchanged files.

Avoid large command outputs when a targeted query or summary is sufficient.

Avoid creating enormous temporary logs or screenshots.

Reuse previous verified findings when the relevant implementation has not changed.

Do not repeatedly summarize the entire project's history.

Use a short working plan and proceed.

Prioritize actual code changes and useful verification over lengthy progress narration.
