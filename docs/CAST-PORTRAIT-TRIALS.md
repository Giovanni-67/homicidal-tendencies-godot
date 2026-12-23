# Cast portrait trials

Before changing a character, compare the model at a portrait distance **and** a normal conversation distance. A more distinctive close-up is not necessarily a better likeness. Use the nine ordered references in [Reference cast](REFERENCE-CAST.md); the pictures are not source textures.

## Two offline commands

From the game root, `node tools/build_cast.mjs --portrait-audit dexter` prints the shipped model's joint/clip counts, maximum runtime blend-target count, authored resting shapes, and available source morph count. Only Node and the existing project are needed. In the inspected release, Dexter has **52 joints, five clips and zero runtime blend targets**. The input pack separately contains **200 authoring morphs, including 34 expression targets**. Their presence does not give the game blinking or facial animation.

To compare an actual trial model, use the same local Three.js module as the normal cast generator (set `THREE_MODULE_PATH` if it is not at the default path). For example, run this single command:

```sh
node tools/build_cast.mjs --portrait-trial dexter chin/chin-width-incr=0.46 cheek/l-cheek-bones-incr=0.40 cheek/r-cheek-bones-incr=0.40 chin/chin-prominent-incr=0.12 hairScale=1.015,1.055,1.025 hairSweepMm=21
```

The generator writes **only** to a fresh `dexter-portrait-*` folder under the OS temp directory, never to the game. The console prints its path. Keep `baseline.glb`, `trial.glb`, and the adjacent `textures/` directory together for viewing in a local glTF viewer. `comparison.json` records exact edits, hashes, dimensions of the change in millimeters, and model counts. If you want persistent comparisons, point TMP and TEMP (TMPDIR on Unix) at an existing scratch directory outside the game before running. No Godot import, network access, source-image changes, new packages or game export are needed.

- Baseline generation must match the existing GLB byte for byte. The tool rejects trials which change material definitions, texture dependencies, node/skin layout, animation channels, or per-primitive index/position counts.
- Morph arguments set **absolute** 0..1 weights for one pinned resting-face shape. Hair scale is an XYZ multiplier (0.85..1.15 per axis). Signed hair sweep (-24..24 mm) shifts the upper front hair cards, weighting out the lower roots, nape and sides. It does not change hair texture or add new strands.
- Existing skin paint is reused. On painted/scalp/bearded characters, any accepted sculpt must go through the normal skin paint and fit checks before promotion.

## First measured comparison: Dexter

Same reference outfit, texture hashes, 28,995 triangles and source rig:

| GLB | Size | SHA-256 prefix |
| --- | ---: | --- |
| Shipped / regenerated baseline | 1,534,300 bytes | `1be8344a8d3b5811` |
| Face adjustments, crown scale, 21 mm sweep | 1,534,300 bytes | `24bcc7490aed9a45` |

Measured over 4,245 unique body vertices in the top 14% of standing height, the face/head change is just 0.17 mm RMS and 1.56 mm at peak. Over 3,177 exported hair vertices, displacement is 11.21 mm RMS and 24.36 mm at peak, including crown scaling. In fixed-camera desktop front and three-quarter renders the face-only/crown-scale experiment was barely distinguishable; the additional sweep visibly shifted the front outline. It still reads as a short cap, and the measurements are **not** a likeness score. Both GLBs were generated offline; neither the trial nor its settings were promoted.

## Art decisions still worth making

1. **Dexter's hairline:** Compare the front fringe and temple transition against the supplied portrait. If volume shifts still read as a cap, hand-shape the part and fringe or adjust the hair-card alpha texture, rather than layering on more jaw morphs.
2. **Matthews versus Lundy:** Compare both untextured heads at equal portrait crop and in strict profile before tuning the existing brow, nose-depth and chin controls. Use the older gray swept hair versus receding crown as a separate silhouette cue; don't use an extra tie or a color shift to claim new facial likeness.
3. **Motion after resting portraits:** If character-specific blinks are needed, prototype one existing source eyelid target against the fitted eyeballs on one rig. Verify eye clearance, facial paint and browser GLB cost before introducing any animation system. A rig-only posture adjustment cannot substitute for an eyelid or jaw shape.

Promote a model only after a reference/side-by-side review and an in-game shot. First apply its final settings to the matching source profile; regenerate via the normal cast pipeline, run the cast integrity verifier, and review the corresponding GLB, texture/manifest and profile diffs together. Do not substitute the standalone trial file for a release build. Existing approved profiles, licenses and source hashes remain the canonical inputs.
