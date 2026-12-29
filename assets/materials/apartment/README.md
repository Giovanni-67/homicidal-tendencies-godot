# Apartment V11 surface art

Only three small albedo images are new. No downloaded code, models, actor
images, photographs of the television set, or additional High pack resources
were imported. These ordinary Low/base materials are loaded only when the
apartment is created. All generated runtime images have mipmaps and max
dimensions of 768 pixels.

| File | Size (px) | Source bytes | SHA-256 | Origin |
|---|---:|---:|---|---|
| home_sofa_taupe.jpg | 768×768 | 145447 | 1e1987e4cb111791fc6655235caa15f86ec81d19363e10d91612d51867273f19 | CC0 albedo derivative |
| home_chair_sage.jpg | 768×768 | 94497 | eb5382a05442fe02d0d426c9fd4a0ef263ea50019563b1c5146a8feb71d16980 | CC0 albedo derivative |
| home_living_rug.jpg | 768×608 | 87794 | c9aeb1b8032f1a510b82663e854496099c235333e33a9be9ae66a4f425f2acff | Original procedural art |

The already-reviewed sofa_02 by Kirill Sannikov
([source](https://polyhaven.com/a/sofa_02)) and modern_arm_chair_01 by
Vibrant Nordic ([source](https://polyhaven.com/a/modern_arm_chair_01)) are
CC0 1.0 ([license](https://polyhaven.com/license),
[CC0 deed](https://creativecommons.org/publicdomain/zero/1.0/)).
Their exact preexisting albedo inputs are recorded in the interior
[manifest](../../props/interiors/manifest.json): 323319 bytes, SHA-256
d37c3c65d2bc4dfb9c61b8355cc0e5e0e92e34ae6affa819daa1cabe03d9e135 and 843013
bytes, SHA-256 20a8b41bd14552643c1355587ec1198cb8c5f1f7dea50dc71dbb0f6a826adfc1.
Both actual local source hashes were checked against that manifest. Original
source assets are unchanged. The sofa's shared seat/back-arm atlas preserves
reddish wooden frame pixels with a chromatic mask; separate armchair leg
material is unchanged. UVs, mesh,
seam/crease normals and original AO are retained. The upholstery gets adjusted diffuse colors and matte, texture-independent
roughness on the actual sofa seat and base and the chair cushion surfaces.

The rug is locally generated original geometric flatweave artwork and the
cup/coaster are original local geometry, not imitations of a specific
commercial product. The generator is `tools/build_apartment_finish.py`
(Pillow 13.0.0 and the already installed NumPy; no runtime or CI dependency).
It verifies both original source hashes before generating the three JPEGs.
Total source payload: 327738 bytes. The prior reviewed CC0 potted_plant_04 mesh by James Ray Cock ([source](https://polyhaven.com/a/potted_plant_04)) is reused at a larger fitted scale; its exact inputs remain in the interior manifest. No new downloads.
