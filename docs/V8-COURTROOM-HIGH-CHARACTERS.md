# V8 optional courtroom character pilot

This is the first bounded High-only character pair, not a complete character or scenery overhaul. Low continues to use the exact same seven authored courtroom models. The original CC0 MakeHuman/MPFB profiles, costumes, posed skeletons baked into static meshes, identity, stage/camera, seated-ground contacts and all gameplay/story data remain unchanged. No show models, actor scans, recordings, asset downloads or new runtime dependencies were used.

## Exact source and repeatable authoring

| Role | Existing Low triangles | Optional High triangles | Surfaces | Embedded textures | Self-contained source |
|---|---:|---:|---:|---:|---:|
| Judge | 9,813 | 23,556 | 8 unchanged | 5 | 2,126,800 B |
| GalleryObserver2, seated rust-clothed jury visitor | 6,639 | 15,996 | 7 unchanged | 7 | 1,422,448 B |

Source files `art-source/high_detail/courtroom/judge_high.glb` and `gallery_observer_high.glb` total 3,549,248 bytes before optional scene packing. `provenance.json` includes exact input/export SHA256s, material counts, posed bounding boxes, per-image byte and dimension records and CC0 license. Judge exactly matches the independently tested prior V8 pilot. Actual raw native geometry max extent delta from original poses was 0.189 / 1.768 mm. Judge and seated observer contact the original .40m dais and 0m floor respectively. Upstream graphic asset license [MakeHuman / MPFB](https://static.makehumancommunity.org/about/license.html) and exact vendored source catalog/asset license are unchanged.

Use the already-installed Three.js module path and Pillow environment (authoring only, no new dependencies):

```
node tools/build_cast.mjs --court-high-pilot
python tools/high_court/prepare.py --write
python tools/high_court/prepare.py --verify
```

The explicit `--court-high-pilot` mode bakes only the two reviewed profiles into ignored `.playtest/high-court-authoring/raw`. The embed step retains original 1K face/hair detail, preserves alpha PNGs exactly and encodes only wholly opaque images as JPEG Q92; hidden shoes are bounded to 512px. Both High GLBs and provenance rebuilt byte-identically independently. The unchanged ordinary `--court-extras` rebuilt all seven Low model bytes exactly as before. No temporary output enters base export.

## Scene-local integration contract

`courtroom_scene.gd` takes no network dependency. A verified service with `scope == "courtroom"`, status `ready`, and `make_scene(id)` prepares the two packed model scenes from its separate High-only pack. The host selects the scope while actual courtroom stage exists. Stage method `set_high_detail(enabled, pack)` validates exactly two single static mesh candidates, no scripts, skeletons, animation, colliders, cameras or lights; matching material names/textures, per-role geometry budget, bounding box within 5mm, original render layers and shadow flags. It adds both as hidden sibling visuals, preserving Low transforms and exact floor contacts, and changes visibility only after *both* pass. Failure stages are freed and Low stays unchanged. Low removes just the High visuals, restores exact original visibility, repeated transitions are idempotent. Source is under the art-source export exclusion; production optional architecture must provide separately verified, prepacked `.scn` scenes, not decode raw GLBs during play.

## Verification and next visual gate

Native `test_courtroom_scenery.gd` uses actual independent raw GLTFDocument import on both self-contained sources in a test-owned fake-ready service, not a network request or forged game progress. It checks wrong scope, incomplete/missing/invalid second asset, atomic visibility, exact 23,556/15,996 triangles, 8/7 surfaces, 5/7 embedded textures, grounded floor, original camera/witness pose, layers/shadows, no orphan nodes and repeat Low/High restoration. Existing native court and finale state/host/scenery/High pack tests retain their original assertions. Exact asset authoring/verification passed and both High and Low rebuild outputs were byte-identical. No base Low changes, no publication.

Native proof does not establish a visual improvement in the game or hardware performance. The next gate is a paired actual V7/V8 Low/High screenshot in precisely the same court camera, viewport and lighting, checking near judge and jury observer detail, no material regressions/cropped geometry, and measured rendering time. Keep only meaningful visible quality improvements. Test initial Low zero optional bytes, explicit High per-scene request, corrupt/absent pack fallback, leaving and revisiting the court and Low restoration with identical saved records. The other courtroom people and broader scenery upgrades are separate later work; do not claim all characters upgraded yet.
