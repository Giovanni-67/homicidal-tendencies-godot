# Targeted office/lab prop pass

User specification: replace the worst abstract common props, keep the improved layout, use small vetted licensed assets, and verify the visible result. No engine/tool install or broad environment redesign.

## Audit and implementation plan

| Existing item | Finding | Action |
| --- | --- | --- |
| Four black panels with red stripes above rear lab cabinets | Intended as forensic boards; no documents, labels or credible function | Remove stripe geometry; replace with framed, readable lab handling notices |
| Eight monitors | Shared desk helper constructs a screen and stem but no base; overlapping pieces and ambiguous alignment | Replace the entire assembly with one reviewed monitor model including its stand/base, consistently grounded on every desk |
| Eight office chairs | Box seats, straight backs and crossed spokes | Replace with one instanced swivel-chair asset; reuse a charcoal upholstery variant for interview/visitor chairs |
| Keyboards and desk phones | Featureless slabs | Replace with recognizable key/handset models; include the apartment's interactive phone |
| Lab stools and microscopes | Disk-on-pole seats and disconnected cylinder/box silhouettes | Replace with individual 1K glTF assets, preserving bench and circulation positions |
| Blank framed office boards | Empty paper rectangles | Give them identifiable department notices |
| Existing metal desks, chemistry glassware, benches and structure | Real credited desk/glassware assets; simple cabinets/partitions are appropriate | Preserve; retain the existing furniture |

Approach: individual Poly Haven glTF downloads and individual creator-uploaded Poly Pizza GLBs. A small Kenney keyboard candidate was reviewed but rejected because its featureless key regions did not improve the scene. No whole furniture bundle will be imported. Office phone and detailed keyboard use CC BY 3.0 with explicit attribution; other selected models use CC0.

- [x] Add a regression check covering all repeated monitors, tabletop grounding and prop separation; observe failure before replacing the assembly.
- [x] Inspect staged asset headers, glTF references, sizes and geometry; record creator/license, direct URL, hashes and file inventory before importing.
- [x] Replace shared desk props, lab silhouettes and wall panels. Preserve case interaction coordinates and room routes.
- [ ] Run imports, existing rules/persistence/cast/environment checks and prop regression checks. Inspect real browser close-ups from front, side and rear, plus lab wall/benches.
- [ ] Complete the local/public physical-input case and room traversal, publish a reviewed checkpoint, report storage delta and verify pointer visibility last.

Full-game character art, architecture refinement and new story missions are outside this pass. Model scans are structural/content checks, not a guarantee against every possible decoder vulnerability; no downloaded code, installers or scripts are executed.

Review ruling: the optional desk_lamp_arm_01 candidate is clamp-mounted, so it was excluded from the shipped assets after close-up review showed its clamp unsupported on the tabletop. Microscopes and stools are normalized by real-world height; width normalization was inappropriate for their narrow source geometry. The phone is set back from the live receipt.

Native import/export, rules, persistence, skinned-character, environment route and prop bounds checks passed. Structural validation covers eight source models (7,699,635 bytes including two importer-extracted palettes), relative glTF dependencies, image dimensions, triangle/file budgets and SHA-256 inventory. Monitor base/front/side/rear views and framed notices were inspected in a local browser; tall narrow-model scales found in review were corrected and covered by failing-then-passing bounds checks. Local physical-input case/remapping/travel completed with empty page/console error arrays. Final hosted verification remains pending.
