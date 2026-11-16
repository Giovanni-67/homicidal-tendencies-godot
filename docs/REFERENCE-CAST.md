# Reference-led cast direction, 2026-11-16

The user supplied nine photographs, explicitly identified in this order: Dexter Morgan, Debra Morgan, Vince Masuka, James Doakes, Angel Batista, Thomas Matthews, Joey Quinn, Rita, Frank Lundy. These photographs are visual references only, not textures or redistributed game assets. No watermarks/signatures are removed or copied into generated art.

The latest Debra photo supersedes the earlier blonde direction: dark brown, loose shoulder-length hair and blue checked shirt/jeans. Dexter: dark side-swept short hair, lean build, olive long-sleeve Henley/cargo silhouette. Masuka: bald, rimless-style small glasses, warm check short-sleeve shirt, gray trousers and hanging forensic ID. Doakes: bald, muscular, navy short-sleeve polo, dark trousers and belt shield. Batista: heavier, short facial hair, beige fedora/dark band, patterned brown short-sleeve shirt, cream trousers and hanging ID.

Matthews: older gray swept-back hair, dark formal suit, burgundy tie and shield. Quinn: lean, short light-brown hair, blue striped open shirt over light undershirt, dark trousers. Rita: blonde loose shoulder-length hair, soft green sleeveless dress, warm expression direction. Lundy: older, receding brown/gray hair, dark suit and tie. Lundy fills the investigative authority/story position that would otherwise be assigned to LaGuerta. Matthews remains a distinct command figure. **Maria LaGuerta is excluded from roster, scenes, dialogue and story.** These are user-directed casting changes, not claims about show canon.

## Bounded implementation

Reuse the existing pinned MakeHuman/MPFB CC0 mesh/rig family and offline generation pipeline. Select individual core hairstyle/garment data, plus MargaretToigo's CC0-declared shift dress from the same pinned distributor. Its original community page was unavailable during review; the distributor's license explicitly records the author, CC0 pack and source page. Add authored pattern/color/fit variants. No new engine or authoring-tool install, actor scan, random model pack, or downloaded generator code. Source additions require URL/size/hash/license records and bounded format review. Keep textures at 1K maximum, reuse them between characters, and keep the expanded runtime cast under 45 MB (the former five-profile cap was 25 MB). Browser export must remain below 500 MB compressed.

Primary cast remains playable/placed as before. Add Matthews/Quinn/Lundy to appropriate precinct positions with modest non-progression role dialogue; put Rita in the apartment. Gallery splits primary/supporting groups so nine figures and controls remain readable. This is reference-led styling and cast placement, not new campaign missions, facial animation or finished actor likenesses.


## Art inspection checkpoint

Both gallery groups and all nine portraits have been inspected in a real browser export. The first pass was revised to close Doakes's polo neckline, correct Quinn's heavy fringe/high undershirt, keep hair on Lundy's crown, distinguish eye/face styling, and use hanging IDs/shields where the references show them. The body/garment/floor checks use actual imported posed geometry, not only identity labels.

Remaining limits: actor-specific facial sculpting, expressions/lip movement, detailed hair strands/hairline matching, exact cargo-pocket/costume details and bespoke footwear remain approximate. The supplied photographs are the art direction, not a claim that these models are exact replicas. The new conversations establish roles without adding a new campaign or changing the existing case prerequisites.


The build reimports changed model dependencies before archiving replaced generated textures. This prevents stale image UID errors from an incremental editor preloading its previous scene cache. Archiving is reversible and limited to generated cast textures; no unrelated folder or original input is removed. The test harness also owns its loopback preview server and closes it with the browser, avoiding leftover background preview processes.


## Verification and package preparation

- The baseline five-profile roster failed the new nine-reference/order check before implementation. Current source/runtime integrity, finite positions, normalized nonnegative skin weights, valid joints/indices, source hashes, texture references and size checks pass.
- Native tests pass for nine imported posed models (scale/feet, textures, idle/walk), seven precinct NPCs, Rita at home, the office entrance route, distinct Lundy/Matthews roles, and new conversations at every case stage without changing progression. Existing rules, save/remapping, environment and prop checks pass.
- Local desktop Chrome full investigation finished at stage 5, remapped E to F and preserved case/settings across reload, toured the apartment/interview room and checked existing props with no page/engine console errors. Both gallery groups and nine portraits were rendered and inspected. Full supporting-conversation regression is recorded after its final run below.
- Final review found contradictory older public credits (five-person/blonde/core-only text); those paragraphs were corrected. No important runtime/asset correctness issue was found in the focused review. Actor likeness is not proven by code checks.
- Prepared immutable browser archive: **47,982,923 bytes**, SHA-256 `bfaf9d311df43771b6c8a7c73d5406b87e3cae91ee72e5b0520d032ecfed9cfd`. Previous v0.4.0 archive remains unchanged at 42,844,024 bytes, so this update adds **5,138,899 bytes** compressed.
- Selected source inputs total **7,089,177 bytes** (about 3.1 MB added). Runtime cast models total **15,107,092 bytes**, shared textures **12,695,948 bytes**. No new engine, SDK, authoring application or multi-GB pack was installed.
- Before Git checkpoint creation: working project **287,239,161 bytes**, up **37,046,564 bytes** from this task's start; export **77,947,204 bytes**, import cache **53,993,770 bytes**, separately installed tools/templates unchanged. Free disk **834,070,142,976 bytes** at that milestone. Whole-drive change includes system/app activity and is not a project-only allocation measurement; no attribution of the remainder is claimed.


Final local conversation regression passed: both groups/nine portraits, Escape from initial and started-case entry, gallery J/H/E/background-click isolation, Debra/Doakes/Quinn/Matthews/Lundy conversations, apartment travel and Rita conversation, unchanged stage 0 after those optional conversations, third-person Dexter and pause releasing pointer lock. Browser page/engine error lists were empty. Rita is approached comfortably within the existing 3D reach limit, and pointer release is checked after the browser's asynchronous release event rather than immediately after a key press. The separate complete case/control/room tour also passed.


## Published checkpoint

[PR #6](https://github.com/Giovanni-67/homicidal-tendencies-godot/pull/6) merged as `cec99f562799f4e305998fcccf07f1574be438c5` after both branch/PR source and rule checks passed. [Release v0.5.0-reference-cast](https://github.com/Giovanni-67/homicidal-tendencies-godot/releases/tag/v0.5.0-reference-cast) contains the immutable ZIP recorded above. [Deployment succeeded](https://github.com/Giovanni-67/homicidal-tendencies-godot/actions/runs/43976111619).

Fresh desktop Chrome contexts separately verified the public site: primary/supporting groups and all nine portraits/return navigation; complete investigation to stage 5, F rebinding, preserved progress/settings after reload and pause releasing browser pointer lock. No page or engine console errors were observed. The longer supporting-conversation route and apartment/interview/prop tour were verified locally against this same export, not repeated in full on the public host. Evidence is retained outside source under `work/reference-cast-live-gallery`, `work/reference-cast-live-case`, `work/reference-cast-conversations-verified` and `work/reference-cast-playthrough`.

Final comparable milestone after Git checkpoint/release: working directory **330,836,635 bytes** (~330.8 MB), up **80,644,038 bytes** from this task's start, including source-only intermediates, export, cache and added repository history. Web export **77,947,204 bytes**, import cache **53,993,770 bytes**, selected source inputs **7,089,177 bytes**, runtime cast models/textures **27,803,040 bytes**. The new ZIP remains outside the project at **47,982,923 bytes**, up **5,138,899 bytes** over the previous preserved ZIP. Existing editor/templates are unchanged at **201,535,676 bytes**. Available disk was **834,008,989,696 bytes** at that milestone; the whole-drive difference is not attributed solely to project files. No storage-monitor warnings were reported.

The original Three.js repository remains clean; the retired Unreal repository retains the same four previously modified files. No original game sources, unique original assets, earlier reviewable exports or repository history were removed. Owned browser contexts and their test servers closed in finally blocks. Windows cursor visibility is checked separately after final task tools, with any protected-desktop limitation reported rather than assumed away.
