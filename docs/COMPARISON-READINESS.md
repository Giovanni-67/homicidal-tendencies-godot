# Notebook comparison readiness

Missing Sample, Mile Nine and Second Signature notebooks now distinguish **MISSING**, **READY**, and **RECORDED** for each existing comparison, with a count of earned prerequisites. Readiness never lists uncollected source titles or reveals a conclusion. The existing comparison choices and keyboard order remain unchanged; a READY entry still requires the player's explicit comparison action.

The same read-only progress evaluator now derives the display and each authoritative state guard from the actual prerequisite set. Unrelated records and repeat collection cannot inflate the count. No checkpoint schema, dialogue, evidence, case outcome or asset changed. Existing repeated-comparison behavior remains intact.

## Verification

- Fail-first native UI test on the previous integrated candidate: 13 missing readiness assertions; fixed test passed all start/partial/ready/recorded cases across the three notebooks, preserving explicit comparison and deduction requirements.
- State tests verify independent prerequisite counts, unknown IDs, duplicates, explicit comparison, persisted/reloaded derivation, and unchanged checkpoint bytes when reading readiness.
- Full targeted selector (central gameplay/state files): all 21 native suites and resource UID verification (91 resources / 112 dependencies) passed without a browser export.
- Browser validation is coordinated with the single integration acceptance runner: check earned-file partial readiness at 150% text, then check READY and RECORDED around the existing actual-input campaign comparison choices. No separate Web export was produced for this component.
