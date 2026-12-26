# Development roadmap and release gates

This summarizes the user's original Homicidal Tendencies rebuild brief from the Dexter Game conversation. It is a living project status guide, not a replacement for milestone implementation reports or the permanent efficiency policy in AGENTS.md.

## Product direction

A browser-playable, stylized Dexter mystery game with the recognizable Miami Metro and apartment, distinctive cast, physical clues, dialogue, contextual Harry guidance and meaningful investigation. The visual target is the coherence and character identity of a small-budget late-2000s to mid-2010s commercial game, with modern usability improvements; not photorealism. A visually credible, finishable first slice comes before expanding the number of locations and characters. Reuse reviewed source assets; avoid unnecessarily large installs. Keep the first compressed browser slice under 500 MB where practical and the entire game below the user's 50 GB ceiling. Those are limits, not targets to fill.

## Original phases and current implementation

| Phase | Current scope | Remaining release work |
| --- | --- | --- |
| 1. Technical foundation | Godot 4.7.2 Compatibility/GDScript, working web export, two cameras, remappable controls and saves. | Maintain robust input/storage, broader supported-browser and low-end-device checks. |
| 2. Miami Metro vertical slice | Furnished department and lab, staff, physical files, one completed investigation, voiced Harry guidance. | Better visual fidelity, readable world signage, distinctive cast, purposeful spaces, natural staff presentation and fresh playthroughs. |
| 3. Full first mission | Missing Sample, Mile Nine outdoor follow-up, and return to the department. | Validate pacing and clarity from a fresh playthrough, reduce regressions without hand-holding, improve visual continuity. |
| 4. Additional cast and locations | Apartment, personal interactions, ten-character cast, The Second Signature with remembered outcomes, optional R3 lab addendum. | Better likeness and expression, richer existing locations and interactions; additional authored cases/locations only after quality gate. |
| 5. Polish | Milestone 8 voices/audio/animation shipped in v0.13.0; December 23 changes on feat/dexter-polish. | Improve cast and atmosphere toward reference; verify whole slice, existing saves, low-end/browser performance, and visual acceptance before release. |

The numerical 20-category audit dated November 16 is historical. It predates most of the outdoor, story, lab and voice work. Use the later milestone reports and actual tests for evidence rather than interpreting its estimates as current percentages.

## Near-term priorities

1. Raise the existing cast and interior presentation toward the user's reference, with visible differences rather than gratuitous geometry. The cast's faces are still approximate. The ten cast rigs have verified opt-in eyelid blend targets and blink timing; mouth articulation and exact likeness remain unresolved. Do not imply lip-sync exists or introduce unauthorized actor voice clones.
2. Ensure the existing story, case files, notebook, forensic views, NPC presentation, audio and options stay coherent and navigable across relevant screen sizes. Keep the original recorded dialogue and save schema intact.
3. Test a real fresh investigation end-to-end, and distinct continuation routes affected by changes. Prefer targeted native tests during implementation, one representative browser acceptance pass, and focused retests when needed. Never claim that a seeded rendering checkpoint constitutes a full mission playthrough.
4. Capture representative screenshots, compare against the intended visual target, check for noticeable regressions and measure meaningful storage/export changes. Document untested devices and limitations.
5. Save verified source work in coherent commits; integration, release publication and broader story expansion are separate decisions. Existing published build remains unchanged until a verified release is authorized.

The bounded fourth and final authored chapter, The Last Ledger, now has a defined completion gate. See [final chapter scope](FINAL-CHAPTER-PLAN.md). No numerical completion claim substitutes for tested routes and owner/device acceptance.
## Historical first-slice release gate (December 23, sixteenth polish pass)

- Existing authored campaign: functionally finishable in Chromium through Missing Sample and Mile Nine, both Second Signature endings, with earned browser saves/reloads. Optional R3 and correction/aftermath tested via actual input and earned checkpoint; no new case authored.
- Existing mechanics and persistence: native suites, browser control/reload, keyboard look and explicit fresh case reset verified. Compact 150% workbench and cast gallery tested. Partial-write recovery and protection against overwriting unreadable existing checkpoints passed isolated browser recovery tests. WebKit functional keyboard fallback works but engine framebuffer errors remain; use Chromium.
- Presentation: concrete cast and interior/field visual refinement, more natural posture, reduced rendering batches. All ten cast rigs now have actual verified eyelid blend shapes, but mouth articulation, full likeness, exact reference set art and actor-specific spoken performance are not deemed complete.
- Outstanding user/device approval: actual Intel Mac performance, visible browser launch in the owner-only hosted preview, and acceptance of the stylized art. A full campaign beyond the current slice is not defined by a measured final scope.
- Release discipline: keep polish branch source/CI and the owner-only preview separate from the public game. Do not call the entire game done on the basis of the existing case routes alone.
