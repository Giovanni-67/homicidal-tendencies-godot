# Milestone 6.2: environment correction and layout fixes

Corrects the existing Metro and apartment layouts from v0.11.0. No new missions, forensic mechanics, engine/tool installations or asset downloads. Mile Nine and character art are unchanged.

## Structure and room purpose

Glass fronts now meet solid plinths and ceiling headers instead of leaving open horizontal strips. The north suite has side partitions, framed open entries and a continuous header. The interview doorway's upper/right seams are closed. Apartment ceiling/wall joins, the bedroom divider endpoint and window side gaps are closed; glazing and trim span the actual intervals between posts. Window openings remain intentional, with shutters and panes rather than sealed opaque walls.

Matthews keeps his command location, now with an approvals desk, computer, documents, visitor chair and command/oversight board. Lundy's adjacent federal-review workspace has its own desk, receipt/witness coordination board and visitor seat. The third space handles case routing. Open entrances stay accessible; the old conversational identities and story-driven interview staging remain intact.

The bullpen gains working-copy credenzas behind the north desk row, records shelving beside the lab and a shared central case table. Batista's initial review point moves one metre beside that table; his other work points and all colleague routines remain. This occupies unused space while preserving the central and north circulation aisles.

## Readable, distinct information

Mounted signs have physical backing, high-contrast dark text, stable unshaded print and fixed orientation. They do not float as HUD labels. Room/department identity, exit and field-travel signs are readable independently of glare. The field sign was narrowed and moved between the exit trim and interview wall after the browser view revealed partial occlusion.

Command oversight, federal liaison, case routing and homicide shift boards have four distinct concise contents. Four lab notices separately cover custody, safety, instruments and storage. This is environmental context, not automatic disclosure of case deductions or a new scheduling system.

## Apartment arrangement

The north living group now has a sofa and armchair facing the coffee table, a correctly oriented media cabinet/TV against the west wall, and a rug anchoring the group. The shelf's south side serves a four-seat dining group; a small workstation/storage area supports Dexter's existing notes and phone. The main east/west aisle remains clear at z=2.

The right-wall kitchen forms a continuous refrigerator, sink, preparation, stove and storage run. Widths reflect their purposes rather than scaling every appliance to 1.5 metres. Base depth is 68 cm, refrigerator depth 70 cm and upper-cabinet depth 34 cm. Worktops align at 94 cm; the sink's tap is accounted for separately when scaling. Rita, preparation/telephone interactions, bedroom access and travel remain available.

## Assets and performance

Eight additional GLBs, **93,844 bytes total**, were selected from the already-preserved, reviewed Kenney Furniture Kit archive. No archive was downloaded or installed. Existing CC0 license/source/hash records now cover all 17 selected furniture models (240,972 bytes total). The bounded format/license verifier still enforces its original 250 KB model budget. The selected asset folder was custom-scanned with the available Windows Defender service; inspection/hash checks remain necessary alongside scanning. No third-party scripts or installers were executed.

Extra desk props initially reduced the measured Metro throughput about nine percent. Repeated opaque imported furniture is now grouped into static multi-mesh draws by mesh, materials, shadow mode and layer. Cast rigs, signs, transparent props and moving doors are excluded. Original scene nodes, pivots, collision bodies and interaction metadata remain. This is a bounded room-build operation, not continuous per-frame work.

Matched Chrome 158.0.8127.88 desktop samples use the same 1440x900 viewport and five seconds after warm-up. Before/after observed frames: Metro 1,041 / 1,091 (approximately 208 / 218 FPS); living 1,200 / 1,200; kitchen 1,200 / 1,200. Metro median frame interval stays 4.2 ms; p95 is 8.4 / 8.3 ms. Apartment median/p95 remain about 4.2 / 4.2-4.3 ms. These short laboratory samples show no material regression in these views, not a guaranteed speedup or low-end hardware certification.

## Verification

Targeted native suites cover environment routes, repeated props, cast/furniture clearance, player/camera collisions, moving colleagues, existing story rules and the new layout regressions. New checks exercise the former window side gaps, glass plinth/header closure, office boundaries and entries, interview header, distinct board contents, sign backing/physical type size, unobstructed travel placard, seat orientation, kitchen joins/depth and navigation from the entrance to Rita/kitchen/work desk. Source checks preserve the bald cast assets and original case data. CI additionally runs the established suite plus the layout test.

Actual browser input verifies both command conversations, document access through the retained-record menu, the changed rooms/signs, moving colleagues, Rita, Harry, travel and exact relationship/story preservation after reload. Existing completed-save fixtures are used without assigning mission stages through test APIs. Early test routes were corrected to use actual aisles instead of walking through a divider/work desk; the visual follow-up corrected the occluded placard and reversed seating. No campaign endings were replayed. Hosted artifact integrity and the focused live check are recorded in the release notes.

Storage/artifact measurements are in `milestone6-2-results.json`; final post-merge figures appear in the release notes. Build and cache totals are included in the project measurement. Existing source, saves, releases and unrelated uncommitted audit files are preserved.

## Before and after

Fixed player views; moving characters and fan poses naturally differ.

| Area | Before | After |
| --- | --- | --- |
| Bullpen | ![Bullpen before](screenshots/m62-before-bullpen.png) | ![Bullpen after](screenshots/m62-after-bullpen.png) |
| Command/federal suite | ![Offices before](screenshots/m62-before-offices.png) | ![Offices after](screenshots/m62-after-offices.png) |
| Living area | ![Living before](screenshots/m62-before-living.png) | ![Living after](screenshots/m62-after-living.png) |
| Kitchen | ![Kitchen before](screenshots/m62-before-kitchen.png) | ![Kitchen after](screenshots/m62-after-kitchen.png) |
| Field signage | ![Sign before](screenshots/m62-before-signage.png) | ![Sign after](screenshots/m62-after-signage.png) |

## Limits

The existing stylized art, broad room footprint and simple poses remain. Command characters use their original dialogue/staging rather than new schedules. The dining/kitchen dressing is not a new cooking or seating system. This pass addresses identified boundaries and tested routes, not an exhaustive survey of every possible camera angle. Physical low-end machines, additional browsers and long-session endurance remain unverified. No Milestone 7 work is included.
