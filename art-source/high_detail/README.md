# Optional High wetland foliage

These three GLBs are **authoring inputs to the separate opt-in High pack**.
They are not imported into the base export. This directory is ignored by the
Godot editor and `art-source/*` is already excluded by the base export preset.
Existing Low assets, terrain, paths, interaction volumes, collision and saves
are unmodified.

| Stable runtime ID | Visual replacement | Triangles | Surfaces | Bytes |
|---|---|---:|---:|---:|
| tree_oak_soft | Textured bald cypress canopy, bark, hanging moss | 4696 | 3 | 962520 |
| plant_bushDetailed | Real fern scan with a smaller clump and grounded stems | 690 | 2 | 435140 |
| tree_palmDetailedTall | Original ringed palm with textured trunk and articulated leaflets | 3200 | 2 | 511592 |
| Total | | 8586 | | 1909252 |

The earlier stylized oak resource ID remains unchanged so the existing
placements are reusable; the High tree is cypress-inspired, not an exact
botanical or historical reconstruction of Mile Nine. The source selection
favors Southern Florida wetland vegetation; [National Park Service habitat
context](https://www.nps.gov/ever/learn/nature/habitats.htm) and [hardwood
hammocks](https://www.nps.gov/ever/learn/nature/hardwoodhammock.htm) are
reference material only, not incorporated image assets.

## Provenance and credit

All borrowed model/texture data is explicitly CC0:
- [tevy Bald Cypress v1](https://tevy.dev/models/bald-cypress), actual LOD2
  download, 7216 original triangles, CC0 1.0. Original trunk, branch, foliage and
  moss are adapted; extra knees removed and geometry simplified. KTX2 maps
  decoded into embedded standard PNG textures.
- [Poly Haven Fern 02](https://polyhaven.com/a/fern_02), modeling by Rico Cilliers,
  scanning by Rob Tuytel, actual selected fern scan variant. Decimated, combined
  color + alpha, resized normal, added shorter clump and tiny basal stems.
- [Poly Haven Palm Tree Bark](https://polyhaven.com/a/palm_tree_bark),
  photography by Dimitrios Savva and processing by Rico Cilliers. The trunk,
  arching rachises and folded leaflets are original mesh geometry; only the
  actual photographic bark scan is external. See the [Poly Haven CC0
  license](https://polyhaven.com/license).

Exact source URLs, file sizes, SHA256 values, modifications and ready GLB
hashes are in `wetland/provenance.json`. The selected original files total
3,805,226 bytes; raw downloads and unused candidates are not included.
Potential alternatives such as full-size scanned trees were declined because
their downloads and triangle counts were disproportionately high. No
copyrighted game extracts, paid asset licenses, external textures or
watermarked placeholder meshes were used.

## Reproducible offline verification

Run from repository root. Each embedded GLB has one mesh/node, normalized
Y-height 1 and base Y=0, no collision objects, no animations, no external URI,
and no unsupported required glTF extension. The two scanned canopies use
alpha **mask**, not transparent blend. Godot 4.7.2 raw GLTFDocument reads the
actual resulting meshes/materials. Compared to original Low widths/depths
normalized by height, High foliage stays within a 30% outward limit in both
axes; cypress was narrowed after this check caught it extending too far.

```text
python -B tools/high_foliage/verify_foliage.py
Godot --headless --path . --script res://tools/high_foliage/verify_raw.gd
```

To rebuild, manually place the eight exact source files listed in provenance
in a scratch source directory; preserve the relative file paths and verify
their hashes before processing. The prepared files can be reconstructed with
the documented tooling below (Blender 5.3, Node.js, an available Sharp module,
and an existing Basis Universal transcoder pair). No source download or
dependency installation occurs in these tools.

```text
python -B tools/high_foliage/verify_foliage.py --source SOURCE_DIRECTORY
node tools/high_foliage/decode_cypress.cjs SOURCE_DIRECTORY BASIS_DIRECTORY
node tools/high_foliage/prepare-textures.cjs SOURCE_DIRECTORY [SHARP_MODULE]
blender -b -t 2 --python tools/high_foliage/build_foliage.py -- SOURCE_DIRECTORY REBUILT_DIRECTORY
python -B tools/high_foliage/verify_foliage.py --directory REBUILT_DIRECTORY
```

The Basis directory must contain the matching local `basis_transcoder.cjs`
(CommonJS-compatible copy of the existing JS transcoder) and
`basis_transcoder.wasm`; neither dependency is shipped with this project.
The Blender rebuild was repeated and byte-for-byte verified on the current
toolchain. Different tool versions may alter exported byte ordering, so any
intentional update must regenerate provenance and repeat the raw and visual
gates, rather than bypassing the pinned hashes.

Standalone matched CPU renders from the actual old and new GLBs were inspected
for plausible trunks, leaf silhouettes, natural bark, and ground contact.
This is **asset-level validation** only. Real-game/browser visual and
performance verification of separately mounted High resources remains an
integration gate; it is not established by these studio renders. Distant
silhouettes, grass and reeds remain existing assets.
