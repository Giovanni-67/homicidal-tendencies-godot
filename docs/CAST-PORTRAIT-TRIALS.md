# Cast portrait trials

Before changing a character, compare the model at a portrait distance **and** a normal conversation distance. A more distinctive close-up is not necessarily a better likeness. Use the nine ordered references in [Reference cast](REFERENCE-CAST.md); the pictures are not source textures.

## Two offline commands

From the game root, `node tools/build_cast.mjs --portrait-audit dexter` prints the shipped model's joint/clip counts, maximum runtime blend-target count, authored resting shapes, and available source morph count. Only Node and the existing project are needed. In the inspected release, Dexter has **52 joints, five clips and zero runtime blend targets**. The input pack separately contains **200 authoring morphs, including 34 expression targets**. Their presence does not give the game blinking or facial animation.

To compare an actual trial model, use the same local Three.js module as the normal cast generator (set `THREE_MODULE_PATH` if it is not at the default path). For example, run this single command:

```sh
node tools/build_cast.mjs --portrait-trial dexter chin/chin-width-incr=0.46 cheek/l-cheek-bones-incr=0.40 cheek/r-cheek-bones-incr=0.40 chin/chin-prominent-incr=0.12 hairScale=1.015,1.055,1.025 hairSweepMm=21
```

The generator writes **only** to a fresh `dexter-portrait-*` folder under the OS temp directory, never to the game. The console prints its path. Keep `baseline.glb`, `trial.glb`, and the adjacent `textures/` directory together for viewing in a local glTF viewer. `comparison.json` records exact edits, hashes, dimensions of the change in millimeters, and model counts. If you want persistent comparisons, point TMP and TEMP (TMPDIR on Unix) at an existing scratch directory outside the game before running. No Godot import, network access, source-image changes, new packages or game export are needed.

- Baseline generation must match the existing GLB byte for byte. The tool rejects trials which change material definitions, node/skin layout, animation channels, or per-primitive index/position counts and texture dependencies. An explicit `hairProxy` change allows **only the hair primitive** to change counts and its existing pinned texture dependency.
- Morph arguments set **absolute** 0..1 weights for one pinned resting-face shape. Hair scale is an XYZ multiplier (0.85..1.15 per axis). Signed hair sweep (-24..24 mm) shifts the upper front hair cards, weighting out the lower roots, nape and sides. Signed fringe lift (-48..48 mm) modifies the hanging front hair with a tapered mask that excludes the crown and outermost temples. Neither deformation adds hair strands. `hairProxy=id` permits another source hair mesh only when its pinned texture has already been prepared locally; it does not fetch or generate a new asset.
- Existing skin paint is reused. On painted/scalp/bearded characters, any accepted sculpt must go through the normal skin paint and fit checks before promotion.

## First measured comparison: Dexter

Same reference outfit, texture hashes, 28,995 triangles and source rig:

| GLB | Size | SHA-256 prefix |
| --- | ---: | --- |
| Shipped / regenerated baseline | 1,534,300 bytes | `1be8344a8d3b5811` |
| Face adjustments, crown scale, 21 mm sweep | 1,534,300 bytes | `24bcc7490aed9a45` |

Measured over 4,245 unique body vertices in the top 14% of standing height, the face/head change is just 0.17 mm RMS and 1.56 mm at peak. Over 3,177 exported hair vertices, displacement is 11.21 mm RMS and 24.36 mm at peak, including crown scaling. In fixed-camera desktop front and three-quarter renders the face-only/crown-scale experiment was barely distinguishable; the additional sweep visibly shifted the front outline. It still reads as a short cap, and the measurements are **not** a likeness score. Both GLBs were generated offline; neither the trial nor its settings were promoted.

## Second measured comparison: pinned hair silhouettes

Three existing short-hair proxies were rendered side-by-side against the shipped Dexter: short02 has a textured asymmetric fringe, short03 has a heavy part over the eye, and short04 reads as slicked-back. Lifting the short03 fringe still produced an exaggerated overhang. The most useful candidate was short02 with a smaller cap, slight crown sweep and selectively raised fringe to uncover the eyes. A separate face revision slightly reduced eye size and strengthened chin/nose contour:

```sh
node tools/build_cast.mjs --portrait-trial dexter hairProxy=short02 hairScale=.98,.98,1.0 hairFringeLiftMm=18 hairSweepMm=21 eyes/l-eye-scale-decr=.18 eyes/r-eye-scale-decr=.18 nose/nose-scale-depth-incr=.35 nose/nose-hump-incr=.20 chin/chin-height-incr=.23 chin/chin-width-incr=.54
```

This trial was reproducible: SHA-256 `f5acb55539cef96abe97cee3fe43138e517b171c11fadc28eeb82ccf90584bf5`, 1,469,780 bytes (64,520 bytes smaller than baseline), 28,661 triangles, same 52 joints/5 clips, unchanged non-hair texture dependencies. The head region moved 1.42 mm RMS, 5.02 mm maximum. After side-by-side review, this specific variant was promoted in the isolated development copy, including its exact source profile and locally prepared hair texture (750,052 bytes, SHA-256 `e13650f4a15b569f253fc150e2e1c9840c89459981d38553c70680351566b600`). The cast inventory totals 30,617,366 bytes; other profiles, GLBs and textures are unchanged. The original short01 remains in use by Quinn. No exact actor likeness is inferred; an in-game fit review remains necessary before release.

## Art decisions still worth making

### Command versus senior investigator

Both suit models currently use a slicked-back short04 proxy, so differences in forehead, chin, nose and hair volume are more valuable than another costume variation. Six portraits were tested from identical front and near-profile cameras. The short02 quiff made Matthews too youthful; aggressively reducing Lundy's hair cap let the skin break through. A large temple-recession amount also exposed the underside of the hair shell, so this is a bounded authoring control, not a preset. The new signed `hairTempleRecedeMm` parameter is limited to -24..24 mm, with a tapered mask of the front temple band; confirm the result visually.

Most distinct Matthews trial (fuller cheeks/lower face and larger gray crown):

```sh
node tools/build_cast.mjs --portrait-trial matthews hairScale=1.02,1.08,1.01 hairSweepMm=-16 chin/chin-width-incr=.65 chin/chin-height-decr=.42 cheek/l-cheek-volume-incr=.32 cheek/r-cheek-volume-incr=.32 eyes/l-eye-bag-incr=.50 eyes/r-eye-bag-incr=.50 nose/nose-scale-depth-incr=.42 nose/nose-width1-incr=.18
```

Trial SHA `76f8e9eb9744caa579199efb512d2e62df6de5c66a1551e4b973bc355d61187c`, 1,802,300 bytes (unchanged), 37,005 triangles, head RMS 1.25 mm/peak 8.03 mm, hair RMS 9.91 mm/peak 21.44 mm.

Conservative Lundy trial preserves the approved face geometry/paint while increasing forehead exposure:

```sh
node tools/build_cast.mjs --portrait-trial lundy hairScale=1.012,1.012,1.012 hairFringeLiftMm=8 hairTempleRecedeMm=10
```

Trial SHA `0a139818d827bc505692d3bb20b2389e1a6df31e1fc885738acd5be9b582e880`, 1,789,372 bytes (+4), 36,798 triangles, hair RMS 6.26 mm/peak 18.76 mm.

The more visually distinct Lundy trial also narrows his chin, lengthens and strengthens his nose, and adjusts brow/eye bags while keeping the same hair recipe:

```sh
node tools/build_cast.mjs --portrait-trial lundy hairScale=1.012,1.012,1.012 hairFringeLiftMm=8 hairTempleRecedeMm=10 chin/chin-width-decr=.38 chin/chin-height-incr=.34 chin/chin-prominent-incr=.22 nose/nose-scale-vert-incr=.42 nose/nose-point-down=.22 nose/nose-scale-depth-incr=.27 eyes/l-eye-bag-incr=.42 eyes/r-eye-bag-incr=.42 eyebrows/eyebrows-trans-up=.16
```

Scratch SHA `f09a76bc0483dd8f93700f47fceb58b8e53c5a09d6b0de94cce354e16c454e35`, 1,789,384 bytes (+16), 36,798 triangles, head RMS 2.08 mm/peak 8.22 mm, hair RMS 6.42 mm/peak 19.59 mm. **This mesh trial retains the original scalp paint.** If approved, regenerate its scalp paint from the matching face geometry and rehash the final model before promotion; the scratch hash is not automatically the release hash.

All candidates retain the 52-joint rig, five animation clips, clothes and the same pinned texture dependencies. They were judged for distinguishability and fit, not exact actor likeness. The strongest Matthews variant and the stronger Lundy variant were subsequently approved for the isolated development copy. For Lundy, a minimal scratch project ran the existing `build_cast.mjs --prepare-edits`, `paint_cast_skins.gd`, and `build_cast.mjs` using only his revised profile. Repeating that normal process produced an identical final model and skin: GLB SHA-256 `8fc9f36a76b3e49f6ded820ce258f35dec294bc3cbccc318c050fba5a2d7a001` (1,789,384 bytes), matching prepared/runtime PNG SHA-256 `3a399561147ab1252c5f5411ecb31e12a37df231b7c8d270bb153160e5ce8081` (590,086 bytes). A fixed-camera paired front/profile render verified fit with each model's own skin. Only the matching source profile, Lundy's generated paint record/PNG, the two GLBs, and runtime inventory were integrated. The cast integrity verifier passed; runtime cast assets total 30,615,953 bytes, below the 45 MB limit. The in-game tie overrides are untouched.

### Other art decisions

### Debra and Quinn: reference-led length and color

The shipped Debra mesh looked shoulder-length in frontal portraits, but its loose rear hair extended to **0.969 m** on a 1.76 m figure (waist length), inconsistent with the supplied reference. A lower-tail compression factor of .30 raised the ends to **1.358 m** while retaining the dark brown hair and original scalp/part. The authoring adjustment tapers depth toward the fitted shirt's rear envelope. Crucially, the compressed hair no longer inherits lower spine, hip or leg influence: 1,597 hair vertices had positive lower-body influence in the previous model; none do in the revised model. Fixed-camera front/profile comparisons at rest and a walk animation frame confirmed a shorter upper-back silhouette with a slight outward tip flip. This is a stylized length correction, not actor likeness or simulated hair.

```sh
node tools/build_cast.mjs --portrait-trial debra hairScale=1.08,.985,1.02 hairTailCompress=.30 hairSweepMm=12 'browTint=#655043' chin/chin-height-incr=.25 chin/chin-prominent-incr=.12 cheek/l-cheek-bones-incr=.46 cheek/r-cheek-bones-incr=.46 eyes/l-eye-scale-decr=.22 eyes/r-eye-scale-decr=.22 eyes/l-eye-height2-decr=.27 eyes/r-eye-height2-decr=.27 eyebrows/eyebrows-angle-down=.12
```

Final promoted GLB SHA-256 `0052f31c0e9d745a1d662e86ab0a4a59fbe390ab293838a9b65ca13e6a46627d`, 1,594,992 bytes (-4), 30,794 triangles, head RMS 1.46 mm/peak 5.82 mm, hair RMS 169.65 mm/peak 389.58 mm. `hairTailCompress` accepts only the pinned long01 subject and factors .22..1; the shortened shape and upper-body weight remapping are opt-in.

Quinn's previous hair tint was excessively blonde. A light-brown material tint and adjusted brow, lean cheek/chin contours, eye height, and short-hair sweep preserve his distinctive short crop and striped shirt:

```sh
node tools/build_cast.mjs --portrait-trial quinn 'hairTint=#796143' 'browTint=#66563f' hairScale=1.014,1.035,1.01 hairSweepMm=-12 cheek/l-cheek-bones-incr=.36 cheek/r-cheek-bones-incr=.36 chin/chin-width-incr=.30 chin/chin-height-incr=.20 nose/nose-scale-vert-incr=.24 eyes/l-eye-height2-decr=.23 eyes/r-eye-height2-decr=.23
```

Final promoted GLB SHA-256 `0eefab61b361c3080ea69b2748ff2f4ae3525102e3fe4c2a8671027b053b3139`, 1,580,312 bytes (-8), 29,763 triangles, head RMS 1.20 mm/peak 5.55 mm, hair RMS 7.22 mm/peak 15.09 mm. Explicit hair/brow tints permit only those two material colors to differ during the trial; texture dependencies are unchanged. Both approved source profiles reproduced their promoted GLBs byte-for-byte as fresh scratch baselines. Both retain five animations/52 joints, and total runtime cast inventory is 30,615,941 bytes.

### Remaining art decisions

### Rita and Batista: two missing reference details

Rita's previous long01 hair extended to 0.928 m on her 1.65 m figure, in conflict with the reference's shoulder-length blonde hair. An approved trial uses the same fitted length correction as Debra, but leaves Rita's existing scalp, part and face shape entirely unchanged and uses a less yellow warm blonde. A first crown-sweep trial was rejected for scalp intersection.

```sh
node tools/build_cast.mjs --portrait-trial rita hairTailCompress=.30 'hairTint=#bda477' 'browTint=#997f51'
```

Her shortened hair now reaches a minimum rest height of 1.272 m; the remapped mesh has zero positive lower-spine, hip or leg joint influences. The original and revised rest/profile and isolated walk-frame comparison showed stable hair and no scalp holes. Final promoted GLB SHA-256 `4561fd16dd511bcda8b1c1ab2985c414a0f3f310ff810e0993ba000763df1b3f`, 1,951,200 bytes (-4), 43,026 triangles, zero head displacement, hair RMS 147.71 mm/peak 343.78 mm.

Batista's approved beige fedora should have a dark band, but the available pinned hat texture was nearly monochrome. The new opt-in band splits the original fitted crown triangles at two horizontal boundaries and assigns dark vertex colors to the band; it uses the same hat mesh, texture, material and skinning rather than adding an overlapping object.

```sh
node tools/build_cast.mjs --portrait-trial batista 'hatBandTint=#4b3928'
```

Final promoted GLB SHA-256 `741fc5f097e018a75255b0f1a7e0283e2d778c68a6a5e90a486490382aa59d34`, 1,420,444 bytes (+23,284), 27,236 triangles (+196 fitted hat triangles). The hat has 127 dark-colored and 773 light-colored vertices, normalized and within the existing material. Fixed front/profile renders show a clean readable ribbon without a second floating hat. Actual Godot gallery import should confirm that its material preserves the glTF vertex colors.

Both matching profiles reproduced final GLBs byte-for-byte as new scratch baselines. Exact inverse bind matrices, all animation sampler data and the unchanged meshes were compared; the source rig remains 52 joints/five clips and all pinned textures are unchanged. Source integrity and the cast budget pass (30,639,221 bytes). No face reshaping, texture painting, new asset downloads, or recordings were required.

### Longer-term art decisions

### Masuka and Doakes: fitted accessory and polo neckline

Masuka's round, dark frames were much heavier than the reference's small rimless-style glasses. Their temple arms also stopped visibly in front of the ears. The approved option replaces the lens edges with fine 0.55 mm rounded rectangular wires (no opaque surface over the eyes), brushed neutral metal, and narrow head-bound temples that follow the fitted lateral ear and hook around it. Nearest sampled temple-end-to-ear model distance improves from 19.34 mm to 10.04 mm. The front, profile and walk-frame renders preserve the face, glasses alignment and original costume.

```sh
node tools/build_cast.mjs --portrait-trial masuka rimlessGlasses=true 'glassesTint=#8c887a'
```

Promoted GLB SHA-256 `00b124328121348c194d41b1641607397f73aeb7ef07c57d693ce222b7d19a7b`, 1,793,472 bytes (+104), 38,297 triangles, unchanged material count, no face deformation or texture changes.

Doakes's navy polo inset used a triangle-centroid selection that left a sawtooth perimeter around his neckline. The approved option clips the original skinned torso triangles against the inset boundaries with interpolated weights and welds repeated vertices. The neckline now follows a clean fitted line; its visible inset top is precisely 1.50766 m rather than the previous jagged 1.52932 m maximum. Rest/walk front and profile renders show a smooth edge with no new exposed gaps.

```sh
node tools/build_cast.mjs --portrait-trial doakes cleanPoloCollar=true
```

Promoted GLB SHA-256 `b701bc22d539fbded54d1f30166a23bcf83ec4f7e46ca8823cd67a9dfca0c87e`, 1,741,628 bytes (-24,596), 37,187 triangles (+36), unchanged material count. Both models' bind-space full bounds are exactly unchanged. Their inverse bind matrices, five animation sampler arrays, texture hashes and every nonedited mesh are byte-identical to their baselines, so no skin repaint, audio or other cast changes are required. Reversing the options in a new scratch comparison regenerated both previous and promoted models byte-for-byte. The runtime cast inventory totals 30,614,729 bytes and the canonical asset verifier passes. Harry's existing gray shirt/older silhouette needs bespoke reference art rather than another generic profile edit.

### Bespoke art remains

### Pinned bilateral blink target (first facial articulation)

The source pack contains actual left/right eyelid-closure morphs, not just head-bone motion. For each individually reviewed profile, `blinkTarget: true` instructs the offline generator to evaluate both pinned `expr/eye-left-closure` and `expr/eye-right-closure` at unit weight on the **already fitted** rest geometry. The authored skin receives exactly one bilateral `Blink` glTF blend target with position and normal deltas, neutral default weight zero. The eyes, base skin vertices, original textures, all other meshes, joints/inverse binds and the five skeletal animation clips remain exactly as before. No facial target is enabled for unreviewed profiles, and no lips or speech are animated by this target.

The first two profiles approved after separate scratch comparisons and isolated Godot imports are Dexter and Debra. Front, near-profile and four progressive states (0/0.35/0.65/1) were rendered. A front bind-space ray grid sampled at 0.5 mm estimated where eyeball geometry remained more than 0.15 mm in front of skin. This is a geometry coverage check, not a general expression/likeness score; front and angled rendered eyes were visually checked separately.

| Cast | Changed skin vertices | Max position delta | Exposed front eye samples, open → .35 → .65 → fully closed | Promoted GLB size |
| --- | ---: | ---: | --- | ---: |
| Dexter | 230 | 10.36 mm | 994 → 460 → 18 → 0 (6,428 samples) | 1,818,792 bytes |
| Debra | 230 | 11.08 mm | 1,371 → 805 → 275 → 0 (6,975 samples) | 1,944,004 bytes |

Dexter SHA-256 `a7b0c03ce2fa8333fcedea30d45973c40bbf2f51f7e99d7557bd7e769eb697df`, Debra SHA-256 `170f3a19237ad2714a7b323adc8a1f04a0fdc90dfcb669e354929efdde7d6e68`. Both promoted files reproduced byte-for-byte as fresh authoring baselines. The dense position/normal targets add 349,012 bytes per model, for total cast inventory 31,312,753 bytes, well below the 45 MB cap.

In tiny independent Godot projects, importing each prototype exposed one `Blink` blend shape on the imported skin ArrayMesh, 8,449 imported morph vertices, neutral value zero; setting and reading the progressive blend weights and resetting to zero all succeeded while the existing AnimationPlayer clips remained present. The canonical cast verifier now explicitly checks the opted-in name, zero default weight, single POSITION/NORMAL target, finite matched vertex counts, localized position deltas bounded to 15 mm, and absence of shape targets on every non-opted-in profile. Existing animation tracks cannot introduce uncontrolled shape weights. Runtime timing uses the actual named blend shape; do not extend it to other cast until their fitted eyelid coverage is checked individually.

The next bounded iteration independently evaluated Masuka, Doakes and Batista, each with the same four progressive weights, front and three-quarter renders, no face resculpt, and an isolated Godot import:

| Cast | Changed skin vertices | Max position delta | Exposed front eye samples, open → .35 → .65 → fully closed | Promoted GLB size |
| --- | ---: | ---: | --- | ---: |
| Masuka | 230 | 10.32 mm | 834 → 399 → 24 → 0 (5,964 samples) | 2,142,484 bytes |
| Doakes | 230 | 9.97 mm | 1,052 → 535 → 72 → 0 (6,291 samples) | 2,090,640 bytes |
| Batista | 230 | 10.34 mm | 1,093 → 561 → 88 → 0 (6,470 samples) | 1,769,452 bytes |

Masuka's nearest sampled changed eyelid vertex to any glasses vertex remained at least 9.56 mm through the four progressive weights; the frames and temple hooks remain unchanged. All three scratch GLBs imported exactly one named target on the skin, neutral zero, and accepted the progressive weights/reset with all five skeletal clips intact. Original geometry buffers, base bounds, inverse binds, all original animation sampler data, textures and materials were compared exactly. Total cast inventory is now 32,359,785 bytes. Each approved GLB reproduced as a fresh production-generator scratch baseline:

- Masuka SHA-256 `781334bfddb0cb037a1f43e4dda956362c57cfc7933abc4a8a1389a655479cd9`.
- Doakes SHA-256 `b9abe01977510c0f67919814d689ac66d87c4ea65027c91be1e554b592b53e25`.
- Batista SHA-256 `8e5680341f6f3e5dc1adc35afe8ec0788eaba694705d6c7246a67a31dbdc7611`.

The mouth-open source expression was also examined in scratch. Although the catalogue lists complementary teeth and tongue assets, the selected local source pack does not contain their geometry or textures. A restrained mouth aperture exposed a flat pink internal surface rather than believable fitted teeth or oral cavity, so that proposal was rejected. No mouth shape, speech-derived animation, or new audio is included. Further mouth articulation requires real oral geometry and independent fitting.

The final five supporting characters were each independently tested rather than assigning the target blindly. Matthews's older eyelid texture, Lundy's repainted scalp, and the previously tailored hair and costume geometry remain unchanged at rest. Each had paired front/three-quarter open and closed close-ups and a progressive-weight contact sheet. No visible eyeball breakthrough was present at complete closure; each geometry ray grid confirmed zero exposed forward eye samples:

| Cast | Changed skin vertices | Max position delta | Exposed front eye samples, open → .35 → .65 → fully closed | Promoted GLB size |
| --- | ---: | ---: | --- | ---: |
| Matthews | 230 | 10.85 mm | 1,144 → 555 → 70 → 0 (6,840 samples) | 2,151,300 bytes |
| Quinn | 230 | 10.57 mm | 1,104 → 545 → 69 → 0 (6,485 samples) | 1,929,320 bytes |
| Rita | 230 | 10.44 mm | 1,348 → 804 → 317 → 0 (6,467 samples) | 2,300,204 bytes |
| Lundy | 230 | 10.92 mm | 1,208 → 607 → 112 → 0 (6,935 samples) | 2,138,388 bytes |
| Harry | 230 | 10.50 mm | 1,075 → 525 → 84 → 0 (6,419 samples) | 2,184,532 bytes |

Exact approved model hashes:

- Matthews `1ddef8555faff5b41ba41b04e6f966d324543122bd095bd431e382ae5b81e3c4`.
- Quinn `4ddc8343047036c09a99fc2c4b88d9266056ca245ef3ebbebf3890bfe963dd3e`.
- Rita `856b448be0884aa3125a29ca9d6b45567c32c2f54cb4067281ba6485787d4dbc`.
- Lundy `bc1871e56d3833b3afb3b56894dca334fc4ad89dd980e11d0883c9e1dc47f79f`.
- Harry `f30fca8557ea2ea90d7790c7ef52d741e7e33dc2b2f6cb7e5449efbad1d10ef1`.

All five separately imported into an isolated Godot project, each exposing exactly one skin `Blink` target at neutral zero, accepting 0/.35/.65/1/0 and retaining the five existing skeletal clips. Their original mesh attributes and indices, material and texture records, inverse binds and animation sampler buffers were compared byte-for-byte. All five production profile scratch baselines then matched the promoted GLBs exactly, with the canonical verifier passing. Ten cast profiles now use this one independently fitted target, not mouth or other expression tracks. Aggregate cast inventory **34,104,805 bytes**, a bounded +1,745,020 bytes this pass, below the unchanged 45 MB budget.

### Fitted trouser cuffs and shoe uppers

In the all-cast Godot lineup, Masuka, Doakes, and Harry exhibited dark oval shoe-upper breakthrough through trouser cuffs. The reviewed correction is opt-in for only those profiles and the existing pinned male_casualsuit01 / shoes02 pairing. It computes the fitted trouser cross-section per leg and y, then eases the hidden upper of the shoe inward, leaving the visible sole unchanged.

| Cast | Changed shoe vertices | Maximum horizontal displacement | Four-view bind cuff breakthrough samples, before to after | Largest bind breakthrough, before to after |
| --- | ---: | ---: | ---: | ---: |
| Masuka | 63 | 15.21 mm | 349 to 0 | 9.34 mm to 0 |
| Doakes | 69 | 15.17 mm | 515 to 0 | 8.26 mm to 0 |
| Harry | 63 | 15.36 mm | 431 to 0 | 8.51 mm to 0 |

The scratch verifier compared all other mesh attributes, UVs, skin joints/weights, inverse binds, all original animation sampler buffers, materials, texture records, and Blink target deltas exactly. All shoe y coordinates and all sole positions/normals below the 6% body-height threshold were unchanged. A four-direction orthographic 2 mm ray grid sampled bind and eight existing Walk phases; no phase or direction showed increased cuff breakthrough count or depth. Paired rest and two walking-frame renders showed the holes gone without a new visible defect. Projected toe/leg overlap in extreme gait is not in itself proof of surface intersection; no broader collision claim is made.

Reproduce the reviewed build with the normal pinned cast pipeline, or reverse the fit in isolated scratch via `node tools/build_cast.mjs --portrait-trial masuka trouserShoeFit=false` (repeat for doakes and harry; caller must set the local Three.js path and use scratch outside the project). The authoring helper asserts the declared garment combination, exact planted height, unchanged sole positions and normals, and at most 16 mm horizontal displacement. The source fit changes no model dependencies; aggregate cast inventory is now **34,104,801 bytes**, four bytes smaller.

- Masuka 2,142,480 bytes, SHA-256 `750ed3b33c9ac0ad8535d180e3e9a7e42915ee4ab814a1142704f3dd961037e8`.
- Doakes 2,090,640 bytes, SHA-256 `3e053889c5949b713526a3d17f2e31383a7150f54662a25119cad9a200674ec0`.
- Harry 2,184,532 bytes, SHA-256 `1c9f1e15e687072612d332ee4bf7138f67db9f35241418943f5707a3ee0c07fc`.

### Further character art

1. **Dexter's hairline:** Compare the front fringe and temple transition against the supplied portrait. If volume shifts still read as a cap, hand-shape the part and fringe or adjust the hair-card alpha texture, rather than layering on more jaw morphs.
2. **Matthews versus Lundy:** Compare both untextured heads at equal portrait crop and in strict profile before tuning the existing brow, nose-depth and chin controls. Use the older gray swept hair versus receding crown as a separate silhouette cue; don't use an extra tie or a color shift to claim new facial likeness.
3. **Motion after resting portraits:** If character-specific blinks are needed, prototype one existing source eyelid target against the fitted eyeballs on one rig. Verify eye clearance, facial paint and browser GLB cost before introducing any animation system. A rig-only posture adjustment cannot substitute for an eyelid or jaw shape.

Promote a model only after a reference/side-by-side review and an in-game shot. First apply its final settings to the matching source profile; regenerate via the normal cast pipeline, run the cast integrity verifier, and review the corresponding GLB, texture/manifest and profile diffs together. Do not substitute the standalone trial file for a release build. Existing approved profiles, licenses and source hashes remain the canonical inputs.
