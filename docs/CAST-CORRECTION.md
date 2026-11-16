# Miami Metro cast correction

Historical v0.4.0 checkpoint: the newer nine-photo direction in [REFERENCE-CAST.md](REFERENCE-CAST.md) supersedes this report's five-profile scope and blonde Debra.

Scope: the five primary characters in the user's 2026-11-16 brief. No LaGuerta, secondary cast, engine change or environment rebuild. Aim for a coherent stylized-realistic late-2000s game cast, not actor scans.

## Audit

The player uses the recolored VibeAssets camper (`Player.glb`), Batista uses the unrelated older navy quarter-zip (`Voss.glb`), and Masuka uses the red-plaid camper (`Lookout.glb`). These are incorrect base faces, hair, bodies and outfits, not just name-label errors. Their static sampled walking poses also lack an authored standing performance. Debra and Doakes are missing. Existing imports and source/history must remain preserved, but the three placeholders will leave the runtime/export.

## Design and implementation plan

Use one MakeHuman/MPFB CC0 mesh/rig family, individual fitted core garments and hair, and authored character-specific shape/material/accessory/pose choices. The first-party asset server is unavailable during review; selected small converted system-asset data files are sourced from the HumanForge open asset catalogue, with its CC0 asset provenance checked against MakeHuman's core-asset license. No HumanForge SDK/plugin/program code is installed or executed. Each downloaded data file is recorded by pinned commit, URL and SHA-256; only the selected assets are retained. This avoids a large pack or another authoring-tool installation.

| Character | Direction | Placement |
| --- | --- | --- |
| Dexter Morgan | Highest priority; clean-cut dark short hair, reserved face, lean athletic build, olive professional shirt, neutral trousers and forensic ID | Playable first/third person, forensics workstation |
| Debra Morgan | Lean female detective, light brown/blonde ponytail, understated detective clothing, badge, assertive posture | Detective zone |
| Angel Batista | Broader middle-aged build, warm skin/outfit, fedora, mustache/goatee, approachable stance | Existing detective conversation location |
| James Doakes | Bald Black male, broad muscular shoulders, dark burgundy shirt, square suspicious stance | Watches the lab from the detective zone |
| Vince Masuka | Shorter bald Asian male, glasses, white forensic work shirt/ID, slightly forward attentive posture | Existing lab conversation location |

All five share a skeleton, skin/material treatment and authored idle/locomotion conventions. Separate faces/body morphs, hair and outfits must make identities readable without relying on labels. Source textures stay at 1K or below. New cast data and generated GLBs should remain small; source-only build inputs are excluded from browser exports.

- [x] Add a failing runtime lineup/grounding check against the current two unrelated NPCs.
- [x] Inspect/pin selected CC0 model data, decode morph/proxy bindings and generate five standard skinned GLBs with distinct idle poses and a reusable walk clip.
- [x] Replace player/Batista/Masuka, add Debra/Doakes with modest role dialogue, and expose a cast inspection view using the actual runtime models.
- [x] Inspect full-body/portrait/scene views and third-person movement; verify feet, scale, hands, outfit coverage and furniture clearance. Run current case/controls/props checks.
- [x] Publish a tested checkpoint, record remaining likeness gaps and storage impact, close owned tests and verify the Windows pointer last.

Visual recognition is an art gate: successful imports or identity metadata alone do not establish it. The secondary cast and advanced NPC AI are deferred. Harry remains the existing text-hint system.


## Implementation checkpoint

- Replaced the recolored camper player with the authored Dexter profile; replaced Voss-as-Batista and Lookout-as-Masuka. Original three files remain preserved on disk/history and are excluded from runtime/export.
- Added Debra in the detective zone and Doakes watching the lab, with short role-specific conversations that do not bypass case progression. No LaGuerta or secondary cast was added.
- The main menu's **Inspect the Miami Metro cast** view uses the actual runtime models, offers five portraits/full lineup and returns to the game menu. The existing case, furniture and room routes remain intact.
- All five share 52 bones and reusable Idle/Walk clips, with individual arm/forearm angles, breathing/head phases and Masuka's slight forward posture. These are modest idle performances, not schedules or facial/lip animation.
- Fixed malformed first-pass morph decoding before publication. Added an edge-continuity guard. Fixed the texture import ordering issue: skin edits are finished before writing final models; image content hashes become model dependency metadata so newly authored textures cannot silently retain a missing-material import.
- Native checks verify actual posed skin height/grounding at a translated owner, relaxed body extents, imported material textures, animated idle/walk and body clearance from imported furniture. Separate source checks verify every selected input/runtime hash, bounded formats/references, rig/clips and texture size. They do not prove likeness; renders are inspected separately.

### Repeatable offline authoring

`tools/Build-Cast.ps1 -Godot <existing console editor path>` prepares 1K textures in the excluded art-source folder, computes fitted UV editing data, paints scalp/facial hair, then emits standard GLBs and only referenced runtime PNGs. It stops on script errors. It uses the existing sibling Three.js math library, or `THREE_MODULE_PATH`; no extra dependency installation is required. Normal contributors can import/test the committed GLBs directly with Build-Web.ps1 and need not run authoring.

### Remaining art limits

Directionally recognizable styling and silhouettes are the goal of this checkpoint. Faces are approximate, especially Dexter's actor-specific features; Debra's jacket is a fitted core garment rather than a bespoke costume. Facial hair is texture-based, eyes have no independent gaze behavior, hands/expressions remain neutral, and walking uses a simple shared clip. Future likeness work should refine these five profiles rather than add mismatched strangers or another asset pack. The gallery makes these limitations reviewable.


### Input review correction

The final focused review found gallery Escape being consumed by the parent and gameplay shortcuts remaining active when entered from a started case. A browser regression reproduced the failure before correction. Gallery Escape is now routed in the parent, gameplay interaction/hint progress is gated while inspecting the cast, and closing the menu for the gallery never briefly requests mouse capture. This also avoids a queued browser pointer-lock request firing on a later gallery click. The regression covers initial-menu and started-case entry, Escape, notebook/hint/interact keys and a background mouse click.


## Local verification and storage

2026-11-16: Build-Web.ps1 passed all six native suites plus old asset, reviewed prop and new cast integrity checks. A complete browser case finished at stage 5, remapped interaction to F, preserved progress/controls across reload, visited the apartment/interview room and inspected the existing props with no browser/engine errors. Gallery portraits/full-body renders, first/third person, Debra/Doakes conversations and the gallery input regression passed. Only the input-isolation correction followed the full room tour; its browser regression and native suite were rerun.

Before release packaging, the working project measured 233.349 MB (includes Git, source intermediates, export and cache), up 77.487 MB from the comparable start measurement. Web export: 72.774 MB; Godot import cache: 46.991 MB. Existing editor/templates: 201.536 MB unchanged; free SSD space: 836.416 GB at that measurement. Whole-drive change also includes unrelated running applications, so it is not a precise project-only allocation measure. Old browser archives and both original projects remain preserved; Unreal's four pre-existing modifications remain untouched.

The reviewed browser ZIP is **42,844,024 bytes** (42.844 MB), versus 41,320,839 bytes previously: **+1,523,185 bytes**. SHA-256: `cfe7e9b7e36c518a68d06063f594c1edb54565b8ff812de2b4cf62859c903208`. No new engine, authoring application, SDK or multi-GB asset installation was needed.


## Published verification

- Merged [PR #5](https://github.com/Giovanni-67/homicidal-tendencies-godot/pull/5), code `bff990017b6b48c00b354550e1fad819c2702596`. Push, PR and merged-main GitHub source/rule checks passed.
- [Release v0.4.0-miami-metro-cast](https://github.com/Giovanni-67/homicidal-tendencies-godot/releases/tag/v0.4.0-miami-metro-cast) contains the checksum-verified archive recorded above. [Successful deployment](https://github.com/Giovanni-67/homicidal-tendencies-godot/actions/runs/43955986809).
- Fresh desktop Chrome contexts verified the public site separately: five portraits/full lineup, Escape from initial and started-case entry, blocked gallery gameplay shortcuts/background mouse capture, Debra/Doakes conversations, third-person Dexter, complete investigation to stage 5, F remapping, persistence across reload and pause releasing pointer lock. Both browser runs had no page/engine console errors. Local full room/prop tour also passed as recorded above; that longer tour was not repeated on the host.
- Test results/screenshots are retained outside source under `work/cast-live-gallery`, `work/cast-live-case` and `work/cast-local-playthrough`. Test contexts closed in finally blocks; the owned local preview server was stopped.
- Deployment exception: the first dispatch (43954757131) remained listed as queued with no jobs. Both cancel endpoints returned HTTP 409, saying it had not been queued yet. One retry of the **same immutable archive** deployed successfully. No repository protections, environment approval rules or permissions were changed. The server-side ghost request cannot currently be cancelled through those endpoints.
- Final package milestone: working project **250,179,540 bytes** (~250.180 MB), up **94,317,489 bytes** from the comparable start, including added Git history and offline intermediates. Export **72,773,920 bytes**, import cache **46,990,933 bytes**, separately installed tools/templates **201,535,676 bytes** unchanged. The new ZIP outside the project is **42,844,024 bytes**; earlier ZIPs are retained. Available disk space at that milestone: **836,354,621,440 bytes** (~779 GiB). The source-only intermediate folders are excluded from Git and exports; no multi-GB install occurred.

This completes the bounded cast-direction checkpoint, not finished actor likenesses, facial performances or a full campaign. The remaining art limits above are deliberately retained in the report.
