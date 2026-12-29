# V11 courtroom cast: grounded poses and tailored silhouette

Baseline: exact V10 source `bfa32cddb58896380ef983eaf5601fbc64f57482`. Only the seven existing supporting court models are changed. Dexter, Batista, Debra, character identities, all scene/camera/furniture transforms, collision, lighting, dialogue, choices, case data and save logic are unchanged. All figures remain one baked static mesh; no new live rig, physics, materials, animations, texture files or runtime systems.

## Art direction and authoring

The V10 court actually used the vetted CC0 MakeHuman/MPFB anatomy and textures, rather than primitive bodies. The visual problem was an overly generic seated pose and poorly distributed silhouette detail. Actual V10 baseline inspection found counsel hands missing below the tabletop and the officer holding both hands significantly forward in an implausible idle pose. The judge's tight suit recolor did not read well as loose judicial clothing.

Reference-only examples (public-domain United States judiciary photographs): [Vince Chhabria seated at bench, Ninth Circuit](https://commons.wikimedia.org/wiki/File:Chhabria_Sitting_on_Bench.jpg) and [Justice Thurgood Marshall in judicial robes, Library of Congress](https://commons.wikimedia.org/wiki/File:Thurgood-marshall-2.jpg). Their broad gathered sleeves, dark layered drape, collar and paper/bench-supported posture informed the original tailored robe; no image, likeness or texture is imported. Existing source licenses and exact input catalog `art-source/cast/selected-inputs.json` and `LICENSE.ASSETS.md` remain unchanged.

- Authoring-only two-bone arm placement solves each role's ground-relative wrist target using the existing fitted skeleton and actual arm lengths. Palm orientation uses the real knuckle plane; restrained individual finger curl and asymmetry give several distinct desk/lap/standing-at-ease poses. Shoe floor, seated legs, head form and body proportions remain unchanged.
- Existing judge garment geometry is tailored with a broader yoke and gathered sleeves, slightly lighter charcoal cloth and broad fold shading; same UV/skin/weights/one material surface, no cloth simulation or additional asset.
- Mesh simplification uses actual posed vertices, UVs and transformed normals, locks six exact bounds and redistributes detail to visible anatomy/hair/silhouette instead of hidden trousers and footwear.
- The same two previously registered optional High models are regenerated from the identical new poses. No High registry or scene code changes, no other optional asset changes.

Reproduce with existing installed Three.js and Pillow:

```
node tools/build_cast.mjs --court-extras
node tools/build_cast.mjs --court-high-pilot
python tools/high_court/prepare.py --write
python tools/high_court/prepare.py --verify
```

Set `THREE_MODULE_PATH` to the existing Three.js build/three.module.js path; optional `COURT_POSE_AUDIT=1` reports solved joint poses without adding runtime data. Both sets and the provenance rebuilt byte-identically. Source provenance pins both High outputs and all embedded licensed texture hashes.

## Measured geometry and cost

| Item | V10 | V11 |
|---|---:|---:|
| 7 Low extra triangles | 56,499 | 59,769 (+5.8%) |
| Low material surfaces / static meshes | 53 / 7 | 53 / 7 |
| Low GLB bytes | 1,609,828 | 1,691,556 (+81,728 B) |
| Isolated raw base PCK bytes | 105,137,336 | 105,194,792 (+57,456 B) |
| Judge High triangles / surfaces | 23,556 / 8 | 21,704 / 8 |
| Jury visitor High triangles / surfaces | 15,996 / 7 | 15,186 / 7 |
| Two High embedded GLBs | 3,549,248 B | 3,483,900 B |
| New Low/High pose extent difference | n/a | 0 mm |

This is a geometry/storage comparison, not an FPS or minimum-spec claim. No new downloads.

## Verification

Native failure-first baseline: judge left/right desk-zone skin vertices 0/9, state counsel 0, officer side hands 0/0 and forward 1,212. The three new assertions fail source V10 as intended. V11 imports show judge left/right 696/697; counsel desk 472; officer side 671/664 and forward 0. Actual working-surface lowest hand vertices: judge L/R .823225/.823149m vs .82m desktop, state counsel .834351m and defense counsel .833519m vs .83m tabletop. The High judge hand minima exactly match Low. Imported judge robe width at measured upper-body band .6033m vs V10 .477m. All prior court scene/identity/seat/camera/visibility/geometry/High atomic fallback checks and added exact surface/contact tests pass. Native finale flow/host/scenery and High opt-in tests also pass.

Matched actual real Chrome RTX 5080 raw web 1440×900 Low review used the identical earned V10 courtroom-testimony fixture in separate isolated contexts. Physical Continue → Give expert testimony → outcome passed both versions. Only expected finale record changed, zero browser errors and warnings; exact PCK file hashes verified before/after.
- V10 PCK `c4f90a41720f61f782a966181951b78ccb1294e843874e22a60fab3d8af2067b`.
- Isolated V11 candidate PCK `717f05fb686a4e188c069db8988aab2f143a8a31a2c2d6971cb260376d3723be` (before test-only additions; game source/asset identity unchanged).

Visual gate at the exact courtroom camera: judge now rests both hands on the bench, broader gathered sleeves read like a robe; counsel have visible desk-supported hands; officer stands with hands lowered naturally. Matched screenshots plus 150% image crops were inspected, not a different game-camera angle or 150% game text test. No obvious clipping in sampled shots. Models remain stylized, with low-resolution faces and simple static presentation; this is measured anatomy/pose/art-direction improvement rather than a photoreal cast or performance capture. Review artifacts retained locally under `.playtest/court-v11-actual`; integration must rebuild the isolated court High PCK from the updated sources, then validate the exact combined runtime including High opt-in and ordinary 150% text UI. No public change.
