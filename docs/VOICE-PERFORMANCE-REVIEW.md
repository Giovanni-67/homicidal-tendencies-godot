# Milestone 8 voice-selection stage

The addendum supersedes bulk voice production: review three original passages per character, obtain individual approvals, then continue gameplay dialogue integration. The current game and existing case/save identifiers are unchanged by this preview stage.

## Direction and references

Performance directions are authored from the user's detailed brief and the official scene context, English captions, timing and publisher descriptions below. This is a caption/reference study, not a claim that an AI listened to every actor performance or measured their pitch. No reference recording, transcript passage or actor embedding enters the synthesis pipeline. No television plot development enters the alternate-continuity game.

- Dexter Official, Doakes vs. Everyone: https://www.youtube.com/watch?v=wSysKQ4j8xE — laboratory confrontation and professional scrutiny. Caption access succeeded; the opening exchange contrasts Dexter's formal deflection with pointed personal questions.
- Dexter Official, Deb's Best Detective Moments: https://www.youtube.com/watch?v=W0TYC3u4_Sw — short questions, pressure on colleagues and direct investigative reasoning. English publisher captions reviewed.
- Dexter Official, Best of Masuka: https://www.youtube.com/watch?v=cOf4Gso4Vx4 — captioned cackling and scientific vocabulary contrast with playful, inappropriate commentary. Humor must not erase competence.
- Dexter Official, Harry Seasons 1 and 2: https://www.youtube.com/watch?v=MoHOlvR-19c — private narration contrasts with public conversation; paternal questions become firm when trust is challenged. English captions reviewed.
- Dexter Official, Agent Lundy: https://www.youtube.com/watch?v=lpTz9jwLjyw — introductory case briefing and interview context; structured, unhurried investigative wording. English captions reviewed.
- Dexter Official, Best of Batista: https://www.youtube.com/watch?v=yg8yoxKbQlc — informal colleague familiarity, occasional Spanish, irritation at work and competent crime-scene discussion. English captions reviewed.
- Official SHOWTIME cast discussion: https://www.youtube.com/watch?v=JZEXzAcMmHE — publisher description identifies the original colleagues discussing Dexter's concealment and their relationships. Used for context, not actor-voice extraction.
- Paramount's official anniversary scene guide: https://stage.paramountplus.com/sneak-peak/dexter-20th-anniversary-fan-favorite-moments/ — publisher scene timestamps and original-series context. The linked ensemble compilation and Quinn short did not expose the requested English captions. Rita, Quinn and Matthews direction therefore relies more heavily on the supplied brief; direct audiovisual performance review remains a limitation. https://www.youtube.com/watch?v=AAhIpS7WOUk

## Selection and practical limits

Lundy's approved voice/base speed and the user's Dexter/Harry swap are retained. The remaining men use distinct stock presets rather than identical speech shifted in pitch. Batista and Matthews now use American stock candidates to avoid imposing a British formal voice. A convincing Cuban-American cadence, reliable acted anger, emotional vulnerability and natural character laughter are not controllable in this compact model. The samples expose those limits for human review; there is no claim of actor resemblance or finished commercial acting.

The shared casting configuration is data/voice_profiles.json. The 30 original audition texts and contextual pacing are data/voice_performance_samples.json. These include sibling banter, professional familiarity, suspicion, boundaries, innuendo, paternal challenge and private narration without supplying new game solutions. Rita's professional test is practical boundary-setting, not forensic expertise.

## Method and distribution records

Kokoro-82M model card: https://huggingface.co/hexgrad/Kokoro-82M (Apache-2.0 weights; publisher states permissive training sources and no custom voice clones). ONNX wrapper: https://github.com/thewh1teagle/kokoro-onnx (MIT). Exact converted model/voice-bank hashes and pinned wheel hashes remain in tools/voice_audition.py and tools/voice-requirements.txt. Software licenses and the model card permit the chosen production use; no paid service terms or actor voice rights are relied on. Original game dialogue is the only text synthesized. Tools/models are temporary and are not distributed with the game.

Thirty preview Ogg files only: no full dialogue library. Content fingerprints include voice settings, text, timing, model hash and dependency lock, so unchanged clips are reused. Generated file hashes are recorded with each sample. The browser gallery plays one clip at a time, keeps transcripts available, and stores review choices only on that browser/device. Exporting review JSON does not generate audio or publish a release.

## User-reviewed revision 2

The exported character-review-v1 review was checked against all ten gallery fingerprints. Debra, Doakes, Harry, Rita, Lundy and Matthews were approved. Dexter's voice was explicitly accepted; his characterization needed revision. Batista, Masuka and Quinn needed different voices.

The v2 gallery carries forward the six actual approvals. Their eighteen recordings are byte-identical. Only twelve clips were generated: three for each revised character. Dexter keeps his voice and gains deliberately social public dialogue, detached private reasoning and careful professional wording. Batista gets a different mature male stock candidate and more compassionate colleague dialogue. Masuka gets a less bouncy neutral male candidate, crude innuendo and defensive pride in his forensic competence. Quinn gets a different baritone candidate at a brisker pace. The last three remain candidates, not claims of proven accent or actor resemblance.

The new page defaults to the four unfinished reviews; approved characters remain accessible through the filter. Dexter's button requests writing approval. The Not approved yet filter keeps a Needs changes card visible so the reviewer can enter notes. No full-library generation or game release occurs at this stage. Original review notes remain outside the repository; only the approval decisions are carried into the gallery. Temporary speech tools/models were removed after generation.

## Production approval

The player approved all ten revised voices in chat. The [production pass](MILESTONE-8.md) uses those profiles, scripted performances and context-specific timing. The gallery is a historical audition record. No private notes, review export, voice tool or model is needed for game playback.
