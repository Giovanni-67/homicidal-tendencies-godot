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
- [x] Run imports, existing rules/persistence/cast/environment checks and prop regression checks. Inspect real browser close-ups from front, side and rear, plus lab wall/benches.
- [x] Complete the local/public physical-input case and room traversal, publish a reviewed checkpoint and report storage delta.
- [ ] Verify Windows pointer visibility last: currently blocked by the active screen-saver desktop denying GetCursorInfo access. Browser pointer lock was released and owned test contexts/helpers were closed.

Full-game character art, architecture refinement and new story missions are outside this pass. Model scans are structural/content checks, not a guarantee against every possible decoder vulnerability; no downloaded code, installers or scripts are executed.

Review ruling: the optional desk_lamp_arm_01 candidate is clamp-mounted, so it was excluded from the shipped assets after close-up review showed its clamp unsupported on the tabletop. Microscopes and stools are normalized by real-world height; width normalization was inappropriate for their narrow source geometry. The phone is set back from the live receipt.

Native import/export, rules, persistence, skinned-character, environment route and prop bounds checks passed. Structural validation covers eight source models (7,699,635 bytes including two importer-extracted palettes), relative glTF dependencies, image dimensions, triangle/file budgets and SHA-256 inventory. Monitor base/front/side/rear views and framed notices were inspected in a local browser; tall narrow-model scales found in review were corrected and covered by failing-then-passing bounds checks. Local physical-input case/remapping/travel completed with empty page/console error arrays. Final hosted verification passed on GitHub Pages: full case, persisted F keybinding, apartment round trip, interview door, credits and all added close-up views; page/console error arrays were empty.

## Delivered prop report

Removed: four abstract stripe panels, blank office notice inserts, eight primitive monitor assemblies, slab phones/keyboards, eleven box chairs, four disk-on-pole stools and two microscope silhouettes. Original credited desks, glassware, cabinet/bench structure and room routes are preserved. The eight reviewed models are instanced across the scene; the apartment uses the same real phone and a charcoal visitor chair. Readable authored notices and framed coastal prints replace empty picture inserts. The optional clamp lamp is excluded.

All eight monitor assemblies have one complete model including stand/base, correct tabletop pivot/scale, and front/side/rear visual coverage. Runtime checks also enforce microscope/stool height and grounding and keep the phone off the active receipt. Source/license records are in assets/CREDITS.md and assets/props/source-log.json; CC BY attribution is available in-game under About.

Measured storage checkpoint: source models/textures 7.700 MB; total working project 155.816 MB (+40.422 MB from pre-import checkpoint), including 71.228 MB raw web export and 35.522 MB import cache. Those are subsets of the project, not additive totals. Separately installed tools/templates remain 201.536 MB, unchanged. Compressed browser ZIP 41.321 MB (+10.762 MB). Free SSD space approximately 779.04 GiB at that checkpoint; whole-system consumption since pre-import was 77.787 MB and includes other applications. Prior projects and browser archives are preserved. Individual asset-review candidates/evidence remain outside the game source tree. No engine, SDK, dependency, paid service or executable asset bundle was installed.

Remaining scope: the broader environment/character art is still a work in progress; this pass targets common prop identity, scale and assembly. A full mobile/Edge playthrough and broad performance/accessibility certification are not claimed. Windows cursor verification requires the normal desktop to be available.

Final desktop correction: a front view exposed the inherited overlay slab floating above the existing metal desk. The overlay is removed; the imported desk is fitted to an 80cm work surface, and every monitor/keyboard/phone/paper sits on that surface. Evidence positions move vertically with the tabletop; horizontal room routes stay unchanged. Name text now has a physical desk plaque. The monitor regression compares its actual lowest vertices/AABB with the imported desk bounds, rather than assuming a fixed authored height. The old unsupported assembly failed this check before the fix. Native checks and the revised complete local case/remapping/reload run passed. Final front-view evidence shows props on the real tabletop. Hosted point-release verification also passed: complete case, persisted F remapping/reload and final mouse release, with empty page/console error arrays. The published front view confirms the unsupported slab is gone.

Final aligned-desk storage measurement: working project 155.853 MB (+40.458 MB from pre-import), web export 71.228 MB, import cache 35.522 MB, current compressed ZIP 41.321 MB, available SSD 778.97 GiB. Whole-system free-space decrease since pre-import was 157.024 MB, including retained intermediate review exports/evidence and other applications; it is not an isolated attribution to the source models. No new tools were installed.
