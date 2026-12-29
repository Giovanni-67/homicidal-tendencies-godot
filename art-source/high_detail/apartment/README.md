# Optional High interior props

These are small authored **visual-only High pack** inputs, not new base-renderer
dependencies. The original Kenney resources, placements and colliders remain
the authority for Low, movement, evidence and saves. The High swap is an
independent scene-local integration gate.

| Stable source ID | High visual | Raw bytes | Triangles | Surfaces |
| --- | --- | ---: | ---: | ---: |
| bookcaseOpen | Real scanned oak veneer, softly beveled wood joins | 176988 | 1949 | 1 |
| books | Five separately modeled cloth-bound volumes, real page/cover scans | 466832 | 880 | 1 |
| lampRoundTable | Smooth weighted base, actual woven shade and socket | 41988 | 940 | 3 |
| lampRoundFloor | Matching taller lamp, physically grounded | 41984 | 940 | 3 |

Apartment raw GLBs total **727,792 B**. The Metro scope contains byte-identical
copies of the first three shared variants (685,808 B) because optional packs
are scene-local downloads. Nothing under this authoring namespace is included
in the base export, which excludes `art-source/*`. Source map donations are
not shipped in original resolution. All embedded meshes have original raw
placement envelopes, matching the original model's coordinates to within
0.0002 m and preserve the exact shelf levels at .13, .37, .61 and .85m.
Verified 36 actual triangle support samples across the four shelf surfaces.

### Source credits

- Original low-dimensional models: [Kenney Furniture Kit](https://kenney.nl/assets/furniture-kit),
  CC0. The bookcase source mesh is retained/refined; book group and lamp family
  are original authored replacement geometry matching the Low bounding boxes.
- [Oak Veneer 01](https://polyhaven.com/a/oak_veneer_01), Jenelle van Heerden,
  [CC0](https://polyhaven.com/license). Actual 1K diffuse + normal maps,
  decimated/resized for the new wood finish and oriented by component.
- [Book Pattern](https://polyhaven.com/a/book_pattern), Rob Tuytel, CC0.
  Actual woven book-cover photograph and normal map, plus a crop from the
  real page texture. Recolored cloth atlas, with original decorative generic
  reference-book text (not a case document or clue).
- [Terlenka](https://polyhaven.com/a/terlenka), colormass (photography) and
  Rico Cilliers (processing), CC0. Actual 1K beige woven fabric resized for
  the opaque lamp shade.

Exactly six selected provider files (2,484,652 B) were obtained using official
metadata and verified against provider MD5, then pinned to SHA256 in
`provenance.json`. Unused source downloads, website previews, full-resolution
bundles and proprietary assets are not part of this pack. Raw GLBs embed all
textures, contain no URI dependencies, no animation, no light and no collider.

### Reproducibility and validation

From repository root, with existing Python/Pillow and Blender 5.3:

```text
python -B tools/high_interiors/verify.py
godot --headless --path . --script res://tools/high_interiors/verify_raw.gd
```

To reproduce, manually gather the exact source files listed in
`provenance.json` under a scratch source folder. No network or install occurs
in these scripts.

```text
python -B tools/high_interiors/verify.py --source SOURCE_DIRECTORY
python -B tools/high_interiors/prepare_textures.py SOURCE_DIRECTORY
blender -b -t 2 --python tools/high_interiors/build_interiors.py -- SOURCE_DIRECTORY REBUILT_DIRECTORY
python -B tools/high_interiors/verify.py --directory REBUILT_DIRECTORY
```

The native gate loads the raw actual GLTFDocument, compares actual bounding
boxes with the credited Low asset, checks shelf-contact triangles and verifies
geometry/texture/material budgets. Matched CPU studio comparisons (Low left,
High right) were inspected for shape, contact, finish and typography. These
establish the assets, not device-specific frame rate or scene integration;
check both Low and the real opt-in High gameplay before release.
