# V11 apartment: focused residential dressing

This pass responds to the sparse, flat impression visible in the actual V9
apartment spawn/Rita captures. It retains the adopted V10 geometry, object
placement, interaction and shadow preparation contract. It is not a replica
of the television apartment.

- The black, glossy seating becomes warm taupe sofa upholstery and muted
  sage armchair upholstery. Existing reviewed meshes, normal maps, AO and
  wooden frame colors are preserved by the shared UV-atlas mask; separate
  chair wood remains unchanged. The actual V11 browser showed that the
  sofa base includes upholstered back/arms, so both sofa meshes use the
  existing same derivative for a coherent finish. Strip the original roughness/metallic
  maps from the adjusted seats, use matte dielectric material; do not add
  a light or change the camera.
- Add a single precisely fitted woven rug top on the original thin rug
  datum. The base field drawing is disabled to avoid overlapping faces.
  The new image has mipmaps and two triangles, not multiple new strips.
- Use subtle sage plaster on the original bedroom partition facing the
  lounge; no new wall/collision.
- The existing console plant is taller but remains grounded on the same
  top. Add a small ordinary open cup, attached handle and cork coaster in
  a measured empty corner of the actual low coffee table. No story prompt
  or collider, no additional shadow pass. Cup/coaster are 520 triangles.

Native isolated V10 baseline versus the candidate, measured from actual
instantiated scenes in the same engine:
- Collision shapes: 56, comprising 55 collision objects, with identical
  sorted shape/global transform, layer, mask, interaction identifier,
  debug-mesh bounds SHA-256
  df51e589136548d73d4830b2a4d40314bd65a837508c2e9e69faa0233f8a36bd.
- Visible mesh nodes 202 → 206; represented triangles 368414 → 368924
  (+510, 0.14%). Shadow-casting nodes 144 → 144; their represented tris
  365840 → 365828 (-12). Lights unchanged 11, shadow-enabled lights 3.
  These geometry counts are not GPU timings or projected FPS.
- The original plant nodes stay in their existing batches. The new mug
  has 21/21 observed outward-pointing exterior sampled vertex normals
  and a real open rim. It sits inside the measured tabletop footprint.
- Base target tests retain physical access, notes, Rita, phone, exit and
  the original eight-surface High shader/material preparation verifier.

[Surface-art provenance](../assets/materials/apartment/README.md).

Validation budget: isolated canonical room delta and offline checks; final
integrated V11 real browser matching the previous room entrance and Rita
angles and High scope thereafter. This lane does not publish, modify
ordinary save state or do a redundant standalone browser export.
