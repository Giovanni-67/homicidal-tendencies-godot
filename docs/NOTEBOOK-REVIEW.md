# Recorded-document notebook review

The Missing Sample, Mile Nine and Second Signature notebooks now offer **Review recorded documents** once the player has collected at least one original record in that investigation. The index identifies each collected source by title, date and page count. Selecting a record opens its existing original pages, with pagination and a back-to-index action, and the index returns to the originating notebook. Uncollected originals and case witness-summary entries are not listed.

Review is explicitly read-only and does not award discoveries, apply credits, change comparisons, or write a checkpoint. The original physical collection flow remains required for new evidence. No new evidence, case outcomes, serialized fields, assets or dependencies were introduced.

## Verification

- Fail-first native UI regression against the unchanged source: one failure, missing recorded-document review action; fixed UI regression passes, including all three separate notebook contexts and guarded uncollected document requests.
- Comprehensive verifier: all 21 native tests, nine offline asset/dialogue checks, resource UID validation (89 resources / 112 dependencies), Node browser-harness syntax checks, and one 142,194,042-byte raw Web candidate export passed.
- Windows headless Chrome 159 compact 1280x800 with 150% text: actual keyboard input earned the first custody file, reviewed both original pages, returned to the notebook and confirmed the byte-identical existing case checkpoint, then passed pointer lock, movement, Escape, remapped controls and reload. No page errors, failed requests or renderer warnings.
- Scope limits: browser acceptance covers the earned initial case document; field and story review paths passed native UI tests. Actual Opera GX on Intel macOS, a fresh full campaign route, and final visual acceptance remain separate release gates. No public release was made.
