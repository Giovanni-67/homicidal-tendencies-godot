# Harbor waterfront facades (original static artwork)

Asset ID: harbor_waterfront_facades

Authoring: original geometry and material colors generated locally by
`tools/build_harbor_waterfront.py`. No downloaded meshes, photographs, texture images,
fonts, code, sounds, or third-party assets. The generator uses Python's
standard library and writes one self-contained glTF 2.0 binary with indexed
material batches. This original work may be distributed with the game.

Rebuild from the project root: `python tools/build_harbor_waterfront.py`.
For a read-only byte-for-byte verification: `python tools/build_harbor_waterfront.py --verify`.
Result: 296,844 bytes, 5,942 triangles, eight material surfaces.
SHA256: 7AFEAEBE000FCE79D353D78335DDAD4EA5F06C7D7891E15AB001DAEF54B8C182

The authored building centers, occupied window rhythm, and fixed-camera
waterfront volume match the existing scenic tableau. The optional model
adds architectural detail only; no controls, characters, cameras,
collision bodies, environmental interactions, animation, or navigation.

This directory is ignored by the base renderer/export. The verified
scene-specific High pack imports the reviewed asset offline; ordinary Low
does not request, mount or decode it.
