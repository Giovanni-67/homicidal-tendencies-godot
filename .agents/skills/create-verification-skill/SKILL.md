---
name: create-verification-skill
description: "Explicit request only: plan and draft a separate project-local verification skill for real UI or service behavior, using existing repo harnesses. Generator only; no automatic generation, install, or product edits."
---

# Create a verification skill

Use only when the operator explicitly invokes $create-verification-skill. Installing this generator does not authorize invoking it, creating a verify skill, running a game, modifying a repository, or publishing anything. Its default is a read-only plan.

## 1. Discover the existing path

Identify the named project, branch, current status and approved work boundaries. Inspect the repo's existing README, relevant verification/playtest docs and scripts. Identify the user-facing surface, exact existing launch and test commands, evidence, preconditions, isolation and cleanup. Prefer existing harnesses rather than installing packages, building a new driver, downloading dependencies, or broadening product scope. Report build problems precisely rather than fixing production code in this workflow.

For Dexter, preserve the existing Godot/Compatibility and browser Playwright harnesses, recorded save behavior and current polish-only branch restrictions. Use disposable browser profiles, independent test state and only processes/ports owned by the test. Never drive the user's saved game, live/main deployment, or personal browser profile. Use actual user input for gameplay; distinguish fixture-only visual states from organically earned progress. Device/browser-specific acceptance requires the real target.

## 2. Draft without writing

Propose a separate repository-local .agents/skills/verify-<app>/ with SKILL.md, optional explicitly approved helper files and a small features/ index (top 3-5 real user journeys). Include an agents/openai.yaml setting policy.allow_implicit_invocation: false. Do not create or replace that skill now. Show destination, complete proposed contents, exact planned test commands, scratch output paths, resource and network needs, cleanup and any missing dependencies. Use the format in references/feature-map-template.md and read it only on invocation.

The candidate verification skill must include:
- Launch: existing approved command, readiness criteria, expected build identity, disposable data and cleanup.
- Doctor: read-only check of version, running instance, process/port ownership and usable state. If unavailable, report blocked.
- Drive: real harness routes, stable user-facing selectors/inputs, preconditions, and expected observable outcomes.
- Evidence: capture action and result, independent saved state or reload if relevant, exact artifact hash or source commit where needed. Distinguish passed, failed, untested and unreachable.
- Cleanup: terminate only processes explicitly owned by this run; never kill by process name, erase user data, or remove proof. Review remnants by exact path before cleanup.
- Feature map: one compact entry per feature, with no invented selectors or untested paths described as passed.

## 3. Separate authorization and proof

Await explicit operator approval for the specific drafted destination, files and verification run before writing or launching anything. Check for an existing destination; never overwrite it without separate approval. Do not modify product code, AGENTS.md, global skills, memory, hooks, CI, or secret settings as a consequence of this generator. Do not commit, push, merge, deploy, open PRs, or call external services unless the operator separately authorizes that distinct action.

If approved, create only the named verification skill within the approved repository and run one representative isolated route using the existing harness, with readiness checks, actual user-path evidence and cleanup verified. Preserve evidence and test the expected side effect independently. If approval, prerequisites or the real target is unavailable, report the candidate as a draft and the missing proof. A mock, seeded rendering checkpoint or stand-in runtime cannot establish the untested real path.

**Report:** existing scripts and source references; proposed skill and map; cost/resource boundaries; approval status; exact evidence and limitations for any later approved run.
