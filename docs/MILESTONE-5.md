# Milestone 5: reactive Metro colleagues

Extends v0.9.1 without replacing its case, story, dialogue, controls, stealth or save systems. No environment overhaul, new engine, dependency installation or external character library.

## Work routines

Batista, Debra, Doakes and Masuka now walk between authored work points, review papers, work beside desks/computers or lab equipment, and stop to face Dexter. Batista and Debra coordinate a brief exchange at a shared work point. These are small finite-state routines, not daily schedules.

Each existing visual is reparented under a moving `CharacterBody3D`; its original stationary interaction body is removed. The moving capsule carries the same interaction identity. A shared instance of the existing collision-tested navigation grid is built once per Metro visit. Paths are requested on intent changes or bounded recovery, not every frame. Two ordinary walking slots, five-Hz intent checks, collision-based motion, yielding to Dexter and nearby-person spacing limit contention. Dialogue freezes work movement while the speaker turns toward Dexter. Story staging for Quinn/Lundy remains separate.

Idle and standing work poses retain staggered ten-Hz animation advancement. Routine walkers opt into thirty-Hz animation, with physical movement still on the physics tick; player and existing guard walking behavior retain their previous default. Standing work, document review and modest conversation gestures reuse the shared rig. Fully seated work, hand IK and complex prop handling are not implemented.

## Reactions and memory

Existing case, field, story and social saves remain the authoritative history. Conversation entries and aftermath panels append contextual reactions to discovered analysis, the custody finding, allegations/corrections, professional trust, Doakes scrutiny, and both Second Signature outcomes, including late handover. Existing choices remain available, including Doakes's recorded-work explanation.

A separate validated `relationships.v1` checkpoint stores only four colleagues' bounded rapport, unique responses, offered topics and an optional pending conversation. Each topic can change rapport once. An honest acknowledgement or brush-off is remembered; it does not overwrite original professional trust or erase a case consequence. Old saves without this record start neutral. Malformed input is rejected atomically; failed storage writes are disclosed as session-only. Fresh investigation resets the additional relationship record.

Relevant colleagues may initiate a short nearby offer after a case discovery/outcome. One optional offer is pending at a time, respects occlusion and modal UI, and uses the normal interaction/conversation system. It never forces a popup or gates the investigation. Ignored offers remain optional.

## Cast and Harry

The five priority models keep their identities, existing meshes/wardrobes and licensed source family. Authored changes strengthen Dexter's jaw/brow/cheeks and brown hair silhouette, Debra's longer narrower face and dark hair, Batista's fuller proportions and fedora brim, Doakes's muscular proportions/jaw/brow, and Masuka's rounder proportions and wire glasses. Dexter's darker trousers better distinguish the olive henley. Supporting characters retain their previous reference-led styling.

Harry adds one authored model from the same pinned CC0 inputs: swept greying hair, a longer mature face, blue eyes, a grey button-down shirt and dark trousers. The [official Showtime portrait](https://www.sho.com/site/image-bin/images/323_0_0/323_0_0_prm-jamesremar_1024x640.jpg) was consulted visually, alongside the user's supplied cast photographs. Photographs are reference-only, never sampled into textures or redistributed. The only new downloaded file was that 128,293-byte JPEG, retained outside the game. Runtime models/materials are authored from the already-reviewed sources in `art-source/cast/selected-inputs.json`; source URLs, creators/licenses and SHA-256 inventory remain in that record and `assets/cast/manifest.json`. No third-party scripts or installers were executed.

H now summons Harry as a physical memory beside Dexter with a brief fade and contextual subtitles, including an appropriate reflection after a completed ending. Placement checks body clearance and sight; if there is no safe nearby space, guidance remains readable and the player is told to move clear. Harry has no physics body, interaction collider or NPC identity in the department. He cannot block movement or steal an interaction. Dismissal fades him out; travel removes him. His materials are instance-local, and fade updates stop at full opacity. Optional hints can still be disabled. Explicitly requesting guidance no longer requires waiting for a stalled-progress timer.

## Verification and limits

Native coverage includes station reachability, real physical movement for all four colleagues, furniture penetration, yielding, conversation facing, actual coworker coordination, save/load, unique responses, malformed records, save failure and Harry's placement/nonblocking/dismissal. Existing cast, collision, investigation, story and stealth checks are retained. The twelve-suite candidate build and four source verifiers passed; Harry's visual correction received a focused lineup/source check and the story hint change received a focused story check.

Browser acceptance uses keyboard/mouse input and read-only canvas observations. Completed v0.9.1 fixtures use unchanged records captured from actual earlier browser play; no campaign stages are advanced through test APIs. The primary pass exercised routines, coworker exchange, initiated conversation, response memory, all four conversations, Doakes's existing explanation and a physical case document. A test expectation incorrectly compared against a relationship snapshot taken before another legitimate saved offer; it was corrected to compare the full current record before reload. The scoped retest checked exact persistence, completed outcome retention and Harry appearance/dismissal, without replaying the campaign. See `milestone5-results.json` and the release notes for measured performance, storage and hosted verification.

The visual check found a hair-trimming hole in Harry's first candidate; it was removed before release and his hair/shirt were checked again. Likeness remains an authored stylized approximation, not an actor scan or independently certified recognition result. There is no voice acting, lip sync, full seating, comprehensive schedule, crowd simulation or new environment work. Physical lower-end hardware, additional browsers and long-duration crowd endurance remain unverified.

## Representative views

![Coworkers meeting during Metro routines](screenshots/m5-routines.png)

![Physical Harry with contextual guidance](screenshots/m5-harry.png)

![The priority cast at ordinary viewing distance](screenshots/m5-primary-cast.png)

Matched five-second desktop samples: engine FPS at sample end 220 before / 223 candidate; median frame interval 4.2 ms and p95 8.3 ms in both. Walking was present in 9 of 18 sampled candidate observations. This is no material regression in the tested view, not a claimed speedup or low-end guarantee.

Storage before the screenshot/verification commit: project 353,306,347 bytes (+14,981,065 from start), assets 58,646,501, cache 55,491,316, raw web export 79,627,152 and one new compressed export 49,569,318 bytes. No external 3D asset downloads or new dependencies. Final hosted/private-save verification and postpublication storage appear in the [release notes](https://github.com/Giovanni-67/homicidal-tendencies-godot/releases/tag/v0.10.1-reactive-metro).

## Corrective checkpoint patch

v0.10.0 could offer a topic that had already been answered manually. That wrote a redundant pending topic; strict loading then rejected the relationship record. The hosted private-ending check caught this in real saved data. v0.10.1 excludes answered topics from offers and clears only this known redundant pending entry when loading an otherwise valid v1 record. Rapport and response history are retained; all other validation stays strict. Original case, social and story saves were unaffected. Native regressions cover manual-answer deduplication and old-record recovery/resave. A scoped browser retest loaded the actual affected checkpoint, recovered the score, verified the exact identities of all four approached colleagues and retained the full record across another reload. The initial archive remains preserved; no campaign was replayed or rendering profile repeated for this save-only fix.
