# Apartment V14 optional High lounge and coastal art

This candidate responds to the V12 matched lounge screenshot: the prior High
toggle only changed small books/lamps and left the same placeholder paintings,
grey off-screen TV, exceptionally bright shutter strips and monochrome wall.
Low continues to show exactly its adopted artwork and room; the V11 sofa, woven
rug, sage seating, contact/collision and story remain untouched.

## Art
The new visual-only apartment_lounge_dressing.glb uses one 2048px JPEG atlas and
4,024 triangles in one opaque material, reused with nine real framed forms
around the home. The west living wall pairs *Palm Tree, Nassau* with *Fishing
Boats, Key West*, preserving the paper aspect in fitted warm mats and walnut
rails. *A Wall, Nassau* adds tropical garden detail elsewhere. These are the
original Winslow Homer collection scans, not newly invented painting bands or
TV stills. Source receipts: [Palm Tree, Nassau, 1898](https://www.metmuseum.org/art/collection/search/11131),
[Fishing Boats, Key West, 1903](https://www.metmuseum.org/art/collection/search/11120),
[A Wall, Nassau, 1898](https://www.metmuseum.org/art/collection/search/11147).
All three pages designate the images Public Domain; [Met Open Access](https://www.metmuseum.org/policies/frequently-asked-questions-image-and-data-resources)
permits unrestricted use. Embedded source image provenance, actual image sizes,
hashes, attribution and source URLs are recorded in
[art-source manifest](../art-source/high_detail/apartment/v14-dressing.json).

The actual existing CC0 [ambientCG Painted Plaster 017](https://ambientcg.com/view?id=PaintedPlaster017)
is tinted a subdued sage for the lounge feature wall; two small baked contact
shadows ground the frames. No extra shadow caster. Existing [Poly Haven Lebombo](https://polyhaven.com/a/lebombo)
and [Lythwood Room](https://polyhaven.com/a/lythwood_room) depict the softer
contrast of a domestic room, used only as reference; the already-reviewed
[modern wooden cabinet](https://polyhaven.com/a/modern_wooden_cabinet) remains.
A new grounded off-screen TV keeps the former 1.1-m envelope and cabinet-top
contact, dark anti-glare glass, slim edges and attached stable foot. Shutter
moulding, casing/reveal and small latches are fitted to the actual openings;
the existing slats and panes remain. New distant exterior architecture and
segmented palms are original 3D geometry beyond the window, visible only through
the existing windows rather than changing the layout, daylight or collision.

## Runtime contract
The fifth fixed apartment pack entry is staged and validated before the four
existing fitted High props can commit. Original visible mesh leaves for nine
framed prints and the TV are retained, then hidden exactly once after complete
candidate validation. Both old High prop batches and the added noncasting
single-surface batch are covered by the existing reversible room-kit restore.
Malformed or missing optional art cannot leave a partial scene. The new model is
bounded in actual apartment-local coordinates and cannot introduce collision,
lighting, skins, animation, dependencies or scene scripts. The optional pack
namespace and 12 MiB cap remain unchanged. The other four scene packs remain
byte-identical. Low/title make no new optional requests; the authored data sits
under art-source, excluded from base export. The same existing opaque textured
lamp-shade material family is used, with no new shader code, normal/alpha
effects, or changes to graphics settings, safety or qualification. The preview
samples nine actual batches instead of eight; its original 12-batch ceiling
and four-second preparation limit remain unchanged.

## Verification status
Verified offline at source stage: actual selected CC0/Met provenance/hash and
asset structure, exact 864,212 B GLB, one surface, 4,024 triangles; geometry,
outward triangle normals, UVs/index integrity, atlas budget, bounds and old
four apartment assets/shared Metro assets. The authored reproducible generator
is tools/build_apartment_high_dressing.py (Pillow/NumPy only for offline art
authoring; no runtime dependency). Offline canonical check uses stdlib only.

Native exact import/asset preparation and gameplay checks, actual matched Low
vs High browser screenshot and capture-free preparation timings are required
before promoting this candidate. No final art or High performance improvement
claimed until those gates pass.
