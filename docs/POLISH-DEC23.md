# December 23 quality pass

This pass builds on the existing December 20 polish branch, not a new story milestone. Existing investigations, dialogue recordings, keys, save versions and deployment are unchanged.

## Player-facing improvements
- Stronger HUD contrast, dimmed modal backgrounds, keyboard reading shortcuts, text-scaled audio settings and corrected Settings-to-title navigation.
- Forensic workbench layout scales for larger text, slides keep their own focus, controls display adjustment values and photo zoom preserves keyboard focus.
- Character speech and reading gestures ease between poses, visible active characters sample more smoothly, paper attaches after torso movement, and hidden cast-viewer characters stop updating.
- Reception woodwork, interview-room lower-wall finishes, apartment trim, shutter details, bedding and rugs use existing materials and non-solid decoration.
- Dialogue ducking and ambient transitions are smoother; menu suspension preserves audio timing; footstep and UI-cue priorities avoid pool contention.
- Native checkpoints are staged before replacing the previous file; malformed records are rejected without losing current session state.

## Verification
Godot 4.7.2 clean headless import; 19/19 native suites passed, including new checkpoint integrity tests and the existing controls, UI and audio polish suites. CI and the Windows build script now run all 19 suites. Web release export succeeded. A short real Chromium session started a fresh investigation, paused and resumed, opened and recorded both pages of the first file, reloaded, and continued with the saved document. No browser errors were reported. Screenshots were inspected from that route.

No full-story browser replay, mobile-device performance benchmark or visual review of every environment was performed. No new large assets or dependencies, and no merge or deployment.

## Second finish pass

The title menu now has a separated primary action and leaves the room visible; in-game HUD panels fit their text without overlapping the toast or captions. Monitor screens display a shared procedural desktop graphic, signs/nameplates are clearer, and chair/stool finishes are more distinguishable. The field environment uses crossing water ripples, silty banks, damp mud tint, subtle deck variation and 30 extra reeds in the existing batch. The forensic workstation keeps the specimen and controls together at 1280px with 150% text, and keyboard focus skips disabled actions.

The expanded browser route identified a real immediate-refresh settings persistence defect. A fully validated synchronous browser checkpoint now stores all keybindings, text size, sensitivity, hints and audio preferences, while retaining existing file and audio fallbacks. Native configuration storage is unchanged. It does not claim success when the browser write fails.

The first pass also passed GitHub Actions (run 51430099397). The second pass passed 12 targeted native suites after a shader swizzle correction; settings/rules/persistence and UI/audio/forensics/controls were retested after the final fixes. The final Web export and expanded Chromium smoke passed: a real fresh save and reload, title/settings navigation, 110% text size and custom F interaction binding retained immediately after reload, and a separate explicitly seeded visual checkpoint rendered the wetland shader without browser errors. Visual inspection confirmed the HUD rectangles no longer overlap. No new large assets or gameplay additions.

## Third pass: original roadmap priorities

Revisited the original five-phase brief and documented the current [roadmap and acceptance gates](ROADMAP.md). The current goal is a credible existing vertical slice before broader expansion. Character facial likeness still needs a dedicated art pass; the gallery and material work should not be confused with new facial sculpts or lip-sync.

- Fitted blue/yellow lab cabinet bays, drawer/door faces, handles, kickplates and backsplashes, refined departmental flooring and dividers, a layered case folder, and restrained task lights. All original cabinet collision envelopes and interactions stay intact.
- More differentiated material finishes and stance, gallery portrait light/framing and front/three-quarter/profile inspection. Removed a visibly overlapping rigid tie accessory from Lundy and Matthews, keeping their fitted striped ties. Matthews has a bounded, cached burgundy tint with original texture fallback.
- Coworkers keep station work poses, occasionally pause and look up, wait for actual partners, and animate the speaking colleague. Failed path requests no longer advance a coworker's station intent. Existing routes, collision and story consequences are unchanged.
- The case/field notebook now groups recorded source metadata, witness statements, comparisons and case status without disclosing undiscovered facts. Paired photo views update in place with mode and action feedback while preserving focus/scroll.
- Story save failure warnings are visible within relevant story panels and documents; the ending does not falsely claim persistence if saving fails.

Native import and all 19 suites passed, with cast/lineup/reactive retests after the tie fix. Web export succeeded. The prior browser automation used an outdated straight route through a table and static NPC positions; the test now walks the clear circulation aisle and approaches actual coworker positions, without altering game state. The fresh local browser playthrough collected four records and the witness statement in non-default order, compared the records, submitted the supported finding, and reloaded with the completed case (stage 5, trust 2). No errors or console errors, no fixture injection. This verifies Missing Sample, not a complete replay of Mile Nine and The Second Signature. Visual screenshots inspected.
Final ten-character browser gallery check and portrait-angle control passed. Screenshots confirm the fitted Lundy tie is no longer overlaid and Matthews' burgundy stripe is visible. No browser errors.

## Fourth pass: environment craftsmanship and cast review

- The shared case-review prop is now a thin, printed and slightly bowed document, oriented from both actual wrists. Readers look toward the page and lift their heads when speaking. The sheet uses one shared 128-pixel texture and a small 16-triangle mesh.
- Metro partitions have fitted tilted Venetian blinds; nine ceiling fixtures use shared two-tube reflector meshes in place of 108 individual baffle boxes. A batched shift-handoff stationery rack adds shaped pockets and paper behind reception without creating new interactions.
- In the existing apartment, paired louvered shutters, grouped books and ceramic shelf objects, and a staggered glazed kitchen backsplash improve the interior. Furniture-top offsets use imported model measurements.
- Mile Nine's curved peat banks, matching shallow-water silt bands and existing grass clusters soften previously abrupt shoreline boundaries. Four visual bands share a single surface, without changing the trail or collisions.
- The character gallery separates the title, role, selected character/group and controls, with a dark selection rail and stronger contrast. Selection and rotation keep the existing keyboard and mouse routes.
- A reproducible offline cast portrait audit and single-model trial mode compare authoring morphs and hair silhouette variants with the byte-identical shipped baseline. The more directional Dexter hair trial was rendered and measured but not promoted: facial likeness still needs dedicated art. See [Cast portrait trials](CAST-PORTRAIT-TRIALS.md). No GLBs, texture hashes, approved profiles or dialogue assets changed.

All 19 native Godot suites passed after a clean coordinated import; web release export passed. Browser gallery accepted all ten portraits, both groups and rotation; a separate fresh-player smoke exercised document reading, pause/settings, persistence across reload, and a seeded wetland rendering check with no browser errors. Inspected the Metro, gallery and wetland screenshots. The newly crafted apartment furnishings passed the native story and clearance tests, but were not re-inspected in the browser for this pass. No complete new mission replay or device benchmark. Total raw browser export increased from roughly 140.26 MB to 140.27 MB. Main and live release unchanged; the previously published private playtest is a snapshot of the third pass.

## Fifth pass: character appearance, mission clarity and physical craft

- Promoted a reproducible, visibly more directional Dexter hair and resting-face variant after five offline comparisons. The 52-joint rig and five animations are preserved; the new GLB is smaller, with one additional prepared hair texture. Other characters and recordings are unchanged. This is a stylized art refinement, not an exact likeness.
- Conversation gaze follows the listener's actual viewpoint, voice gestures have separated emphasis beats, and silent Talk actors show occasional listening nods. Walking and document-review arm poses remain authoritative.
- The Miami Metro bullpen now has a dimensional department crest and interview-room acoustic panels. Lab cabinets use fitted U-shaped pulls and flush undercabinet strips; the strips add no dynamic shadow or light budget.
- The apartment has a paneled door, painted cornice, grounded bound notebook and shaped bedding. The marsh has staggered distant treelines, atmospheric foliage, ground continuity and distinct vegetation hues.
- The HUD reflects active case, location and next high-level objective without revealing missing evidence or changing case progression. New native tests cover fixture fit and mission status.
- A full campaign browser acceptance command now requires an empty fresh browser context and records checkpoint milestones only through actual input, with reload verification. See `tools/nonlinear-browser-playtest.cjs --full-campaign`.

The integrated source imported cleanly and all 21 native Godot suites passed; two new suites also run in CI and the Windows build script. Static cast integrity verification passed; both new binary Git objects match their local hashes. Main and live release remain unchanged.

## Sixth pass: progression clarity, real NPC reactions and browser readiness

- The actual active chapter's prompts now identify the physical interaction available to the player. Contextual guidance distinguishes the apartment notes, main notebook, interview room, and subsequent conversations. Optional R3 hints stop overriding the main story when the player leaves the workstation or switches tasks. No hidden evidence, save schema, story trigger or recorded line changed.
- Ambient dialogue now drives the speaking coworker's existing gesture and attention state, follows the actual speaker's position, and releases when the exchange ends or is interrupted. Reviewing coworkers keep their document rather than abruptly swapping to an empty Talk pose. Silent acknowledgement remains distinct from speaking.
- Matthews and Lundy have distinguishable hair and facial contour refinements, selected from offline comparison renders. Lundy's fitted face paint was independently regenerated twice; source and runtime matches were verified, and the original model/texture provenance and rig preserved. No other cast models or recordings changed.
- Recent browser screenshots of Mile Nine showed pale, almost white distant trees and flat lighting. A focused correction reduced ambient/direct bleaching, muted distant foliage, reduced pale water reflections and retained the existing geometry and performance budget. Actual new rendering needs visual verification.
- Corrected floating-point text cycling so 150% is reachable and can wrap to 100%; persistent settings support 150%. Added a compact desktop browser test for Chrome/WebKit, actual input, release/reacquire pointer lock and reload. This is not a claim of real Mac Safari or mobile acceptance.
- New [playtest handoff](PLAYTEST-HANDOFF.md) documents Mac/Windows launch, controls, saves and current release gates. The original private preview is separate; main/live remain untouched.

The integrated sixth candidate imported cleanly and all 21 native suites passed. The static cast integrity verifier confirmed exact source and runtime assets. The fifth Web export had already completed a fresh actual-input Missing Sample and Mile Nine follow-up with save/reload after each. The original third-chapter browser route failed against existing office furniture, not a game/console error. Its harness now crosses the verified clearance aisle; the earned story-entry checkpoint replay reached the common preparation checkpoint. Do not describe this as a complete fresh campaign unless the final third-chapter checkpoint passes, and label both ending replays accurately.

### Sixth browser acceptance follow-up

The witnessed ending passed with actual input from the genuinely earned story-entry checkpoint after correcting the old test path. All three chapters were completed and reloaded across the fresh first-two-chapter run and this continuation, without state injection into these routes. The sixth export loaded the genuine preparation checkpoint and physically completed and reloaded the distinct alternate ending including its repair consequence. Both routes finished with zero page or console errors. The sixth cast gallery passed all ten portraits/groups and the separately seeded visual-only wetland check confirmed muted distant foliage and preserved graphics. Chrome at 1280×800 passed selectable 150% text, keyboard document browsing, pointer-lock release/reacquisition, actual mouse-look, movement, pause/resume and evidence/settings reload without errors. A separately installed matching Windows WebKit 26.6 browser reached the first document, but did not deliver physical mouse yaw and reported framebuffer and capture errors. This is a real engine-test limitation to address, not Mac Safari validation; Chromium remains the recommended preview browser. Fifth and sixth GitHub Actions both passed.

## Seventh pass: reference hair and neutral interior lighting

- Debra's long hair previously extended to waist level. It now ends near her shoulders and the shortened strands bind to upper-spine bones rather than hip/leg joints. Fixed-view and animated offline renders were inspected; the silhouette and motion better match the user's reference direction. Quinn's hair is now closer to light brown, with a more directional shape and distinct resting contours. Both approved profiles regenerate exact binary models, retain original rig and clips, and add no textures.
- Miami Metro's green-cyan cast is reduced; more neutral walls and floor preserve the blue/yellow lab cabinet contrast. The interview room receives an overhead fitted practical using an existing unshadowed task fill rather than another dynamic light. Apartment lighting has a less yellow ceiling and calmer practical lamps/shutter highlights, with the coastal wall art and matte furnishings better balanced. Existing collision, routes, playable scene and source material unchanged.
- New isolated render-review harness captures Metro, interview, apartment and wetland views with camera metadata and provenance. Room preview seeds are explicitly render-only, not proof of mission completion.

Native coordinated import and nine targeted suites passed; static cast integrity passed and browser release export succeeded. Visual-only comparison captured nine views without browser errors. The Metro and apartment render visibly less cyan/overexposed than the sixth candidate; the initial interview-interior shot looked at a wall, so a focused camera-angle comparison remains. Main/live unchanged. The separate owner-only preview is the sixth verified version, not this seventh candidate.
The seventh browser gallery also passed all ten portraits/groups, including the newly promoted Debra and Quinn models. The interview visual harness was corrected to look into the room for the next comparison.

## Eighth pass: keyboard camera and desktop compatibility

- Added remappable keyboard look (arrows by default) to the actual physics loop, independent of pointer lock. Settings migration preserves the original eleven existing bindings and uses deterministic free keys when an arrow is already assigned. New third bindings page, current control labels and modal input gating are tested. An initial real-browser run caught a missing physics-loop invocation; the corrected physical-frame regression now exercises the integrated loop, not just the helper.
- WebKit waits for an actual canvas click before attempting capture; keyboard look remains usable. Browser builds start without 3D MSAA and recognized Chromium/Gecko restore 4x; native remains 4x. Narrow compatibility classification and viewport diagnostics are available for testing, without storing a full browser user-agent. This conservative startup experiment did **not** eliminate WebKit's framebuffer errors.
- Chromium at 1280×800 on the combined eighth/ninth Web export passed 150% text, actual remapped keyboard yaw/pitch and inactive old binding, motion blocked in a document/Pause, physical pointer capture and mouse yaw, movement, and evidence/preferences reload. Matching headless Windows WebKit 26.6 completed the same functional keyboard fallback, movement, modal and reload checks, but physical mouse capture did not recover and WebGL same-image framebuffer errors persisted even with verified 0x viewport MSAA. It therefore **failed** the strict browser acceptance test. Recommend Chromium/Opera GX for now; real Mac Safari remains unverified. No renderer errors were suppressed.

The combined candidate imported and passed all 21 native suites, including physical-frame keyboard look and existing save compatibility, then built the Web export. These validated source changes remain on the polish branch. The private sixth preview does not yet have the eighth keyboard controls.
