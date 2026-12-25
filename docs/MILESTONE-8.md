# Milestone 8 · Voices and immersion

## Playing

Press **H** for a spoken hint from Harry. **Space** skips the entire current exchange without selecting an answer. The panel still contains the full text. During free movement, an existing Space binding takes priority. In **Settings and controls → Audio**, adjust master, dialogue, music, environment and effects. Dialogue at zero leaves the subtitles on.

The first time Dexter logs certain documents, he thinks aloud. Collecting the same document again won't repeat the observation, including on a resumed investigation. The same evidence record determines this. No case migration is needed. The department, home and field use different mixes. The apartment has a softer air bed, a phone and occasional traffic. At Metro, the spatial pool plays workstation activity and short exchanges when Debra and Batista actually meet. The low original score responds to exposure in the field or archive and the interview. Dialogue lowers room tone and music.

## Scope and sources

The ten approved profiles produced 148 clips totaling 1,005.9 seconds and 6,132,985 bytes. They include all 46 Harry cues, 21 Batista, 18 Dexter, 16 Debra, 16 Doakes, 13 Quinn, 12 Masuka, four Rita, one Lundy and one Matthews. The two office supervisors have short speaking roles. Documents, action labels, journal summaries, most onscreen status updates and the unseen witness's transcript stay written. The [source ledger](../assets/CREDITS.md#voices-rooms-and-music) and [audition notes](VOICE-PERFORMANCE-REVIEW.md) document the method.

Production uses the approved stock voice mixtures, speeds and per-context timing. Only compressed recordings and presentation data ship. No speech service, account or model runs in the browser. The temporary CPU environment was removed. No paid speech API, actor voice cloning or television recordings were used. The model has limited emotional and accent control. Subtitle timing uses low-energy breaks near punctuation. It is approximate, without phoneme alignment. The current rigs have no articulated jaw. Head and arm gestures convey speech.

The original roster and routines remain. Matthews reads at his existing command desk. One solid covers his chair and interaction region. Paper follows the hand midpoint, and procedural rotations reset before the next staggered animation sample. Crouch bends knees forward. A twelve-player pool handles scene audio and a twelve-entry recent speech cache bounds retained dialogue. The existing outdoor sound players remain separate.

## Checks and future changes

- Scripted paragraphs are in [dialogue.json](../data/dialogue.json) plus the two original case statements. The prefix of each key selects its speaker. Present each paragraph on its own line. The director matches exact paragraphs in order and ignores unrecorded prose.
- Run `python -B tools/build_dialogue.py` and `python -B tools/verify_audio_assets.py` for offline validation. Only the explicit `--render` mode with an approved, inspected, disposable model directory and scratch directory may create speech. The generator hashes the model, voice bank, normalized dependency lock, script, pronunciation, timing and profile. It reuses matching Ogg hashes. Timed captions use decoded samples and do not require the voice model.
- The native candidate covered 15 suites and nine verification scripts. On first pass a forensic UI test quit with active audio buffers. Its teardown now waits for the mixer to release them. The remaining checks and export succeeded. The lineup test checks seat height, hand and foot placement through 25 samples and clearance from other furniture.
- One focused browser route resumed a real completed case with the private ending and a corrected forensic report. The first probe tapped the sample bus alone. The corrected probe also monitored the streaming worklet. Chrome measured nonzero Metro, Harry and apartment output and zero after master mute. Real controls verified the five persisted levels, Harry's appearance, Space skip, crouching, Quinn's exchange, cancellation, travel and retained case, story and lab state. No browser errors were reported.
- At the Metro comparison viewpoint the browser frame intervals were 4.2 ms median and 8.4 ms at the 95th percentile, matching the stored M7 timings. This is one headless Chrome measurement, not a mobile performance guarantee. The earlier campaigns were not replayed end to end.
