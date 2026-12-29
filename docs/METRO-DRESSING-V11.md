# Miami Metro grounded tabletop scenery â€” V11

## Scope and rationale

The player should walk through an operating precinct instead of a collection of
empty worktops. The prior exact V10 scene already has reviewed desk models,
cabinet doors, laboratory optics, shelving and functioning case interactions.
The visual problem remains where reception is empty, small office and laboratory
objects are sparse, and all desk telephones have unnaturally vivid lime screens.
This change deliberately avoids floor clutter, moving NPCs or rearranging
furniture: existing circulation, physical collision, wayfinding, evidence IDs,
saved records, and optional quality-pack boundaries are the authority.

## Visual changes

- Reception has a grounded staffed-workstation assembly (screen, keyboard,
  mouse) using reviewed source meshes already in the game. Open sheet-metal
  document trays have actual sides, bases, paper stacks and generic printed lines rather than an opaque cube. The public identity sign is
  on the south fascia; the monitor, keyboard and tray openings face the north
  staff side.
- The rear laboratory now shows an original compact inactive generic bench
  reader with rubber feet, chamfered enamel housing, fitted round lid, dark
  front panel and small ventilation details. Next to the existing printed
  notepads is a small capped-consumable tray and generic wipe carton. These are
  visual equipment, not instruments with an operational sequence or game clues.
- Three selected free rear desk corners carry open file organizers with
  varied physical tabs and visible page edges. They neither obscure active
  case folders nor project off the existing desks.
- All eleven existing Metro telephone LCDs use one new local, matte gray-green
  material derived from the already-reviewed screen material; the GLB and
  apartment materials are untouched. Sharing the local finish preserves the
  existing static prop batching.

No new downloads, third-party asset files, high-detail IDs, collision shapes,
interaction nodes, lights, shadow casts, per-frame behaviors or gameplay
mechanics. One shared opaque vertex-color material is used by the seven original
scene props; only the original reviewed mesh bytes are reused for reception.
The custom models are original artwork and may be distributed as CC0.

## Existing asset attribution

These are existing, previously reviewed assets, not downloads made for V11:
- Monitor by CreativeTrio, CC0-1.0,
  [source](https://poly.pizza/m/PvSjEbz11k).
- Keyboard by Alex Safayan, CC-BY-3.0,
  [source](https://poly.pizza/m/fOy2zvPJAj-).
- Mouse by CreativeTrio, CC0-1.0,
  [source](https://poly.pizza/m/V2Ebx3pvo4).
- Existing office phone by dook, CC-BY-3.0,
  [source](https://poly.pizza/m/YxfMuchpUF).

Existing source and license hashes are pinned in
`assets/props/source-log.json`; neither the source models nor attribution
were changed. `scripts/metro_dressing.gd` is approximately 11 KB of original
code, with no new texture or mesh file loaded.

## Deterministic tests and matched render

The initial native test intentionally failed on exact V10 because the new
supported reception display was absent. After the scene change the test
verified all 128 original, sorted one-millimetre-quantized collision and
interaction records (shape types, transforms, labels, and layers) against the
frozen baseline signature. Every new assembly is contained by its existing
support, is non-interactive, non-solid, unshadowed, and does not overlap an
existing physical interaction volume or an adjacent new visual. After visual
review, a second intentionally failing test caught the initial monitor facing
the visitors instead of staff; the corrected assembly passed that test and
the equivalent orientation check for trays. The gate also verifies one locally
shared non-lime, non-emitting finish for all eleven original phone screens.
New geometry totals 3,980 source triangles / 14 material surfaces, including
the reception screen's existing shared batch; hidden keyboard source leaves
are not counted again.

Before the orientation/LCD correction, matched actual Godot Compatibility
native 1440x900 screenshots at five ordinary 1.62m eye-height poses compared
exact V10 `bfa32cddb58896380ef983eaf5601fbc64f57482` against the local V11 pilot
on the same RTX 5080, using Low profile and 72-degree FOV. The fuller
reception, fitted bench reader and visible desk file organizer were apparent
at normal player viewing distance. Native viewport counts at those poses:

| View | V10 draws / visible primitives | V11 pilot draws / visible primitives |
|---|---:|---:|
| Public reception aisle | 304 / 17,546 | 313 / 19,060 |
| Reception desk side | 557 / 302,947 | 569 / 306,591 |
| Rear lab overview | 119 / 150,648 | 121 / 152,130 |
| Rear bench close | 48 / 80,686 | 49 / 81,526 |
| Bullpen desk corner | 269 / 225,014 | 272 / 226,024 |

This measured isolated native pilot showed meaningful dressing while retaining
the existing stylized art direction; it is not a photorealism claim or a web
FPS benchmark. The monitor orientation and phone LCD corrections are validated
by the final native guard and will receive final integrated physical browser
visual verification. Thirty-two native suites completed before those two local
refinements; the final targeted room/contact/High checks then ran again. No
live or preview build was modified or published in this lane.
