# Immersion audio sources

`sources.json` records canonical URLs, creators, CC0 licenses, exact selected archive members and SHA-256 hashes. The two original Kenney license notices are retained. Only twelve selected Ogg files were extracted from the official Interface Sounds and RPG Audio archives; no scripts, installers, shortcut files or bundled previews were imported. Archive paths and Ogg signatures were inspected; Windows Defender custom scan completed successfully before import.

Six original textures/cues are reproducible with `tools/build_immersion_audio.py` using standard Python and the already installed FFmpeg. These original generated recordings are dedicated to CC0. They use mathematical tones/noise, not television audio, commercial recordings or recognizable compositions.

Voice generation is separate from the game. Three short auditions were generated in a user-approved disposable local CPU environment using pinned, inspected wheels and checksum-verified Kokoro weights. Windows Defender scans completed before execution. The complete 484,632,096-byte temporary environment and models were removed after generation. No GitHub Actions job or paid API was used. The generation tool never runs during a game build; only final audio can be shipped. No voice quality or full-dialogue coverage is claimed before the audition is reviewed.
