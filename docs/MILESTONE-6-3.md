# Milestone 6.3 — interior furnishing and architectural corrections

This correction extends v0.11.2 without changing mission rules, cast, save formats or travel. It does not begin Milestone 7.

## Architecture and doors

The redundant interview-room wall at x=12.5 created an inaccessible strip against the actual exterior boundary at x=13. The redundant wall is removed and the front wall now meets the exterior boundary. This expands the interview room itself, rather than concealing the defect with furniture.

The interview doorway has two jambs and a header. Its leaf has a small real clearance below the header and around the latch. Three hinge knuckles align with the rotation axis; lever handles and plates are on the opposite edge, on both faces. A framed opaque vision panel gives the leaf a recognizable institutional purpose. Hardware, visible leaf and collision rotate together. Swing checks now include static architecture/furniture as well as people, excluding the leaf's own body. The doorway remains wide enough for the player. Apartment travel-door trim and a handle finish the existing transition; it is still a travel interaction, not a newly animated door.

## Apartment composition

The living group is pulled together around a stone-and-wood coffee table: a textured leather sofa and armchair replace the flat primitive-style seating. A timber sliding-door media cabinet, window console, side table, reading lamp, books and potted plants give the window wall a practical purpose. A separate reading chair/table occupies the bedroom partition's lounge side, accompanied by framed sailing and botanical illustrations.

The dining group retains its table and gains upholstered chairs and restrained tabletop detail. The work area keeps the exact preparation notes and telephone positions, with a modeled articulated task lamp and perimeter storage. The continuous kitchen preserves worktop/appliance alignment, with a small cookbook/plant arrangement on the free preparation counter. The bedroom gains a compact double-bed arrangement, textile cover, headboard, two bedside tables/lamps and a matching dresser. Clear circulation remains around the divider and through the bedroom entrance. Rita remains at the same authored interaction point.

Metro gains distinct interview procedure and laboratory practice notices and a wall clock. Apartment art is authored illustration, not a purported photograph or canonical set dressing. The apartment remains an interpretation of the supplied references, not a measured reconstruction of the television set. The bed, divider and kitchen cabinetry retain simpler geometry; not every item has been replaced.

## Reviewed asset sources

Individual data assets from [Poly Haven](https://polyhaven.com), licensed [CC0 1.0](https://polyhaven.com/license), total **29,835,807 bytes**. Existing Kenney/office assets and their original source records remain unchanged.

| Asset | Creator | Texture resolution | Source |
|---|---|---|---|
| Leather sofa | Kirill Sannikov | 2K | [sofa_02](https://polyhaven.com/a/sofa_02) |
| Timber armchair | Vibrant Nordic | 2K | [modern_arm_chair_01](https://polyhaven.com/a/modern_arm_chair_01) |
| Coffee table | Amin | 2K | [modern_coffee_table_01](https://polyhaven.com/a/modern_coffee_table_01) |
| Side/bedside table | James Ray Cock | 1K | [side_table_01](https://polyhaven.com/a/side_table_01) |
| Timber cabinet | Patrik Pangerl | 2K | [modern_wooden_cabinet](https://polyhaven.com/a/modern_wooden_cabinet) |
| Potted plant | James Ray Cock | 1K | [potted_plant_04](https://polyhaven.com/a/potted_plant_04) |
| Dining chair | James Ray Cock | 1K | [dining_chair_02](https://polyhaven.com/a/dining_chair_02) |
| Articulated lamp | Yann Kervran / Kuutti Siitonen | 1K | [desk_lamp_arm_01](https://polyhaven.com/a/desk_lamp_arm_01) |

The [machine-readable manifest](../assets/props/interiors/manifest.json) records every source file URL, creator, license, size and SHA-256. Only glTF, binary vertex/index buffers and JPEG images were downloaded. Source MD5/size were checked during acquisition. The verifier checks SHA-256, bounded image dimensions, triangle count, buffer ranges, relative references and the exact recorded inventory. The cabinet's ordinary transform-animation tracks are inspected but never played. No downloaded scripts, installers, Blender files or executable code are used. Original PBR materials are preserved instead of being replaced by the generic furniture palette. Existing static batching handles repeated opaque furniture.

Windows Defender custom scan completed on the selected folder before engine import (November 29, 2026; Defender event 1001). No detections were reported. This complements format/source inspection; it does not guarantee that any downloaded file is risk-free.

## Verification and measurements

The layout regression exercises the former east strip, exterior room boundary, thirteen sampled door angles, hinge/handle presence, open doorway, reviewed furniture use, seating orientation and navigation to Rita, preparation, kitchen and bedroom. Existing collision/camera, routines, story and persistence checks remain in the standard verification run. The source pipeline now verifies the interior collection separately from the unchanged 250 KB Kenney library budget.

Browser evidence, final storage/performance figures and hosted integrity are recorded with the release. Before/after screenshots use matching views. Browser movement uses real keyboard/mouse input and a previously earned completed save, without assigning mission stages. The initial screenshot route was corrected to leave the bedroom through its actual entrance rather than attempting to cross the wall. No campaign replay or new engine/tool installation was performed.
