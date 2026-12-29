# Courtroom supporting cast

Seven supporting roles used to be made of separate, high-resolution ellipsoids. Mercer and the court officer were especially noticeable in the close outcome shot, side by side with the ordinary character models. This pass changes the people, not the testimony, outcome, room, lights, gallery seating, or camera placement.

The judge, counsel on both sides, Mercer, the court services officer, and two gallery visitors now have original profiles, clothing and posed anatomy. The judge has a charcoal robe and collar, the officer has a blue uniform with pockets and a court insignia, and Mercer sits leaning slightly forward. The three existing named cast members (Dexter, Batista and Debra) are unchanged.

## Rebuild / provenance

With an existing Three.js installation that includes its bundled meshopt simplifier, set `THREE_MODULE_PATH` to its `build/three.module.js` and run `node tools/build_cast.mjs --court-extras`. This optional offline command does not write the ten main characters, main cast manifest or any skins. Seven original profiles in `art-source/cast/court-extras.json` use the previously reviewed [CC0 MakeHuman/MPFB source catalog](../art-source/cast/selected-inputs.json) and textures already shipped for the main cast. No photos, actor scans, additional texture images, downloads or new runtime libraries. Each pose is baked and simplified independently in `tools/build_court_extras.mjs`; clothing, skin and hair share the existing texture files. Each exported extra is one static mesh with a few material surfaces, no live skeleton, physics or per-frame animation. The officer is only visible to the court-outcome camera.

## Verification

`test_courtroom_scenery.gd` checks all seven meshes, materials, layers, camera visibility of the heads, and a combined triangle/surface ceiling. The interactive browser check uses `tools/nonlinear-browser-playtest.cjs --serve-local --resume-court-review` with an earned, official completed-finale checkpoint: both shots must be reachable, return to the title and reload without changing progress. This is a targeted review of the ending, not a fresh campaign run.

Source mesh budgets for the seven extras, measured in Godot on the v9 baseline and the new scene: **430,872 → 56,499 base triangles** and **104 → 53 base material surfaces**. The seven GLBs total 1,609,828 bytes of additional source assets. Those are geometry counts, not a promise of an FPS gain; rendering cost varies with hardware and view. The extras stay motionless, deliberately: this fixes their mannequin construction, not courtroom performance capture or lip-sync.

In a 1440×900 desktop Chromium run of the same earned official ending, a WebGL probe sampled twelve frames per shot. Median total submissions (game and UI) fell from 381 draw calls / 593,242 triangles to 323 / 118,232 in the wide view, and from 202 / 467,636 to 160 / 103,852 in the outcome close-up. The new web PCK is 104,236,944 bytes versus 102,450,960 in v9 (+1.70 MiB). This is not an FPS benchmark on minimum-spec hardware. The clean-import candidate passed all 29 native suites and both interactive courtroom views with no browser errors or console warnings; the seven persistent records were unchanged.
