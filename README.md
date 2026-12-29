# Homicidal Tendencies — Miami Metro

**[Play the browser game](https://giovanni-67.github.io/homicidal-tendencies-godot/)**

A Godot browser remake about Dexter Morgan's work at Miami Metro. Explore records and witness accounts in different orders, compare contradictions, weigh competing hypotheses and submit a supported finding. An unsupported allegation damages trust but can be corrected.

**Status:** this source includes four authored chapters, from Missing Sample through Mile Nine, The Second Signature and The Last Ledger. The Last Ledger follows either prior outcome, asks the player to corroborate three independent sources, and provides distinct official and private-consequence endings. See the [release changelog](CHANGELOG.md) for current and earlier development milestones. The ten-character cast uses authored stylized interpretations guided by the supplied photos; facial likenesses are approximate. The environment includes glazed offices, lab cabinetry, an interview room and a separately explorable apartment. The Second Signature continues both completed reports through apartment preparation, a staged Quinn interview and two persistent narrative outcomes. Four priority colleagues have lightweight work routines and remembered reactions. Harry appears as an optional, nonblocking memory with spoken guidance and timed subtitles; comprehensive schedules remain outside this slice. See the [Mile Nine implementation and source record](docs/EVERGLADES.md) for the outdoor scope and verification limits.

See the [development roadmap and release gates](docs/ROADMAP.md) for the original five phases, current quality priorities and verification limits.

## Available now

- [Voices and sound](docs/MILESTONE-8.md) for ten characters, private thoughts on first discoveries, quieter apartment ambience and a responsive investigation score. Press **Space** to skip speech without selecting a response. Open **Settings and controls → Audio** for the five volume levels. Set Dialogue to zero for subtitles only.

- First- and third-person movement, crouch view, collision-limited corner peeking and camera obstruction checks.
- Interactive R3 laboratory addendum: focused microscopy, rotatable specimen examination, photographic comparisons and computer reports, with recoverable mistakes and persistent colleague reactions. [Forensic gameplay and verification](docs/MILESTONE-7.md).
- Optional Calibration Review: after filing Missing Sample, visit the existing Metro laboratory computer and choose **Case records → Optional calibration archive review**. Transcribe the matching bench identifier from three fictional records, compare the discrepancy and file a limited finding in the notebook. This independent record never changes the main case or ending.
- Reach- and occlusion-checked contextual interactions and a readable two-page case file.
- Dexter as the playable character; Debra, Masuka, Doakes, Batista, Matthews, Quinn and Lundy in the precinct, with Rita at home. Main-menu primary/supporting galleries show all ten profiles.
- Lundy fills the planned investigative authority role; Matthews remains department command. Maria LaGuerta is excluded.
- Contextual conversations, evidence comparison, notebook deductions and recoverable wrong accusations.
- The Second Signature: compare an omitted witness signature and conflicting accounts, prepare at home, choose a witnessed or private Quinn interview, and return to Batista and Rita. Put testimony on record or retain private leverage; a late correction can repair harm without erasing the decision.
- The Last Ledger: physical source collection, an abstract untimed observation challenge, evidence comparison, distinct official and private-consequence decisions, an original official-route courtroom aftermath, checkpointed conclusion and read-only ending review. [Final chapter scope and verification](docs/FINAL-CHAPTER-PLAN.md).
- Seven campaign/laboratory investigation records plus one independent optional Calibration Review record, distinct settings persistence, explicit key swaps, text-size and mouse sensitivity/inversion controls, and safe recovery from unreadable or unavailable checkpoint storage.
- An evidence-gated trip to Mile Nine: examine a cooler tag, survey log and optional field observations, compare records, recover from an unsupported field claim, and report back to Batista. The original case outcome stays intact.
- A closed-bank patrol encounter with actual shrub cover, an unobserved approach or a recoverable supervised inspection. Compressed ambient sound has a saved volume/mute setting.
- Optional tiered Harry guidance on request: a physical, fading memory beside Dexter with contextual subtitles, safe placement and no blocking collider.
- Batista, Debra, Doakes and Masuka walk between work points, review documents, work at equipment, face Dexter in conversations and occasionally exchange a line. Saved rapport and optional initiated conversations extend existing case/story reactions.
- Reference-led bullpen/lab architecture, an opening interview door, precinct exit travel, apartment shelving/shutters, telephone and notebook interactions.
- Reviewed lightweight office/lab props with complete source records: monitors with integrated stands, chairs, phones, keyboards, microscopes and stools. CC BY credits are available under About; no Unreal runtime required.
- A furnished apartment with textured leather seating, timber storage, reading/dining/work areas and bedside furniture. [Interior corrections and CC0 source records](docs/MILESTONE-6-3.md) document the selected 1K/2K assets and doorway fixes.
- Environmental polish: textured institutional floors and ceilings, dressed lab benches, modeled apartment seating/kitchen fixtures, warm lighting, and mixed marsh vegetation with rounded canopies. Doakes and Masuka have clean scalps; Harry has a greyer, older profile. [Milestone 6 comparisons and verification](docs/MILESTONE-6.md).
- Layout corrections: finished glazing/room boundaries, purposeful command and federal workspaces, distinct readable boards, a shared case table, and apartment living/dining/work zones with a continuous kitchen. [Milestone 6.2 comparisons](docs/MILESTONE-6-2.md).

## Development

Godot **4.7.2**, GDScript, Compatibility renderer. Single-threaded WebGL 2 web export. Use the official standard editor and only web export templates; full engine compilation, C# tooling and all-platform templates are unnecessary.

```powershell
python -B tools/verify_project.py release --godot 'C:\path\to\Godot_console.exe' --export-web
python -m http.server 8910 --bind 127.0.0.1 --directory exports/web
```

Open http://127.0.0.1:8910/. Click Begin case to capture the mouse; Escape releases it and opens pause. WASD move, E inspect, C crouch view, Z/X peek, V camera, J notebook, H optional hints. Files stay on the current device/browser; clearing site data can erase them. A failed storage write is reported as session-only progress.

The verification entry point is `python -B tools/verify_project.py`: use `targeted --plan` to review selected tests, `targeted --godot PATH` during development, and `release --godot PATH` for the full native/source gate. Add `--export-web --browser smoke` for a fresh local browser acceptance candidate when relevant. CI uses the same full gate; the per-clone pre-commit hook is opt-in. Build-Web.ps1 remains a compatibility wrapper. For existing browser journeys and safety constraints, see [the playtest handoff](docs/PLAYTEST-HANDOFF.md). No verification command publishes the game.

The two original game repositories remain separate. Godot mission code translates existing design concepts; it does not import Unreal binaries. See [asset credits](assets/CREDITS.md), [design](docs/DESIGN.md), and [verification](docs/VERIFICATION.md).

Unofficial fan project, with original investigation text. No affiliation or finished actor likeness is claimed.

The expanded case uses validated version 2 saves. Existing completed cases remain completed; choose **Start a fresh investigation** to play the expanded case. Controls remain saved separately.

The optional **Archive stealth exercise** adds a patrolling observer, real cover, a contextual detection meter, last-sighting searches and a recoverable caught outcome. Retrieve and return the decoy record; it does not gate the investigation. In Metro, Doakes notices repeated unusual behavior and can question Dexter; legitimate case work and dialogue influence his professional scrutiny. Exercise/social records use a separate local save. See [collision and stealth verification](docs/STEALTH-AND-COLLISIONS.md) for scope, tests and limitations.

`tools/stealth-browser-playtest.cjs` supports `--serve-local` with `--collision-only`, `--stealth`, `--social` or `--storage-failure`. `tools/performance-probe.cjs` runs serial desktop Chrome samples against the currently hosted baseline and local candidate. Both reuse the existing Playwright setup and close their test-owned sessions.

Story progress uses a separate validated checkpoint; older completed investigations unlock it without restarting. See [Milestone 4 scope and verification](docs/MILESTONE-4.md).

See [Milestone 5 routines, cast, source records and verification](docs/MILESTONE-5.md).

### Between cases: Someone Knows
After filing **Missing Sample**, return to the Metro bullpen and speak with **Debra → Someone Knows / speak privately**. Open the folded receipt in your ordinary case notebook (default **J**), then give her your answer in person. Both being candid and asking for personal time are valid. Her later dialogue and the final scene reflect what you actually promise. This optional, unvoiced story uses the existing reader and a separate local checkpoint; old saves can start it without replaying a case, and neither your evidence nor a verdict changes. Its ending can be reread in the notebook.

### A Case After Hours
Finish Debra's optional **Someone Knows** conversation, then ask her about **A Case After Hours / reconstruction** in the Metro bullpen. A caretaker has been blamed for a fallen memorial mural without a reliable identification. Interview two witnesses and examine the reconstruction before submitting a conclusion. Seven turn-based moves give the appointment a deadline; the clock does not run while reading. Debra's interruption varies by the exercise's initial seed, with an explicit warning before her arrival. Retrying preserves that seed. Dismissive or unsupported answers and an expired clock produce a local exercise retry; the previous campaign and relationship records are not reset. The final correction request is recorded in the notebook.
