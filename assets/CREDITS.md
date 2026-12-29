# Asset credits and provenance

Imported models and textures are copied selectively from the preserved projects. No Unreal engine assets are included.

- Preserved former placeholder Player and Lookout (excluded from current export): VibeAssets https://vibeassets.io/a/zpepqtthci
- Preserved former placeholder Voss (excluded from current export): VibeAssets https://vibeassets.io/a/grzp782xf7
- Publishers declared CC0; upstream generated-image rights were not independently verified. These are temporary humans, not licensed actor likenesses.
- Desk: https://polyhaven.com/a/metal_office_desk
- Chemistry props: https://polyhaven.com/a/chemistry_set
- Poly Haven CC0 license: https://polyhaven.com/license
- PaintedPlaster017 and Terrazzo018 source color maps: https://ambientcg.com/ (CC0).

The original source manifests retain URLs and hashes for selected originals and some files not copied into this project. reuse-manifest.json identifies copied character files. The vinyl floor shader and investigation text are original work. Television stills are visual references only and are not distributed in the game. Exact Metro floor-plan accuracy has not been established.

The V11 apartment original rug artwork and two CC0 upholstery-map derivatives are documented in [apartment surface provenance](materials/apartment/README.md), including exact source and output hashes.

## Reviewed office/lab replacements (2026-11-15)

Individual asset downloads only. Source model bytes are unchanged; placement pivots, uniform scale and orientation are set in Godot. Visitor-chair upholstery has an in-game charcoal material override. Embedded monitor/mouse textures were extracted by the importer. No model bundle, downloaded code or executable is included.

| Asset | Creator | Source | License |
| --- | --- | --- | --- |
| monitor | CreativeTrio | [Asset page](https://poly.pizza/m/PvSjEbz11k) | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| office-chair | Quaternius | [Asset page](https://poly.pizza/m/UfKvrZBK6C) | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| office-phone | dook | [Asset page](https://poly.pizza/m/YxfMuchpUF) | [CC-BY-3.0](https://creativecommons.org/licenses/by/3.0/) |
| keyboard-detailed | Alex Safayan | [Asset page](https://poly.pizza/m/fOy2zvPJAj-) | [CC-BY-3.0](https://creativecommons.org/licenses/by/3.0/) |
| mouse | CreativeTrio | [Asset page](https://poly.pizza/m/V2Ebx3pvo4) | [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/) |
| industrial_microscope | Lukas Walzer | [Asset page](https://polyhaven.com/a/industrial_microscope) | [CC0-1.0](https://polyhaven.com/license) |
| vintage_microscope | Luis JosÃ© FernÃ¡ndez RodrÃ­guez | [Asset page](https://polyhaven.com/a/vintage_microscope) | [CC0-1.0](https://polyhaven.com/license) |
| metal_stool_01 | Ulan Cabanilla | [Asset page](https://polyhaven.com/a/metal_stool_01) | [CC0-1.0](https://polyhaven.com/license) |

Office Phone by dook and Keyboard by Alex Safayan are used under Creative Commons Attribution 3.0. The source and license links above, and the in-game About â†’ Asset credits screen, provide attribution. Their source GLBs are unchanged; in-game scale/orientation/placement differ from the originals. No endorsement by the creators is implied.

The [machine-readable source log](props/source-log.json) records direct download URLs, creator, license, review date, file sizes, SHA-256 hashes and geometry counts. Poly Haven downloads also matched the MD5/length published by its API before import. Format/reference checks are structural review, not an antivirus guarantee.

The framed department notices and two coastal prints are original raster artwork created for this fictional precinct/apartment. The notices are environmental fiction, not a real police department policy. Television photos are not redistributed.


## Shared human asset family (current nine-profile cast)

Dexter, Debra, Masuka, Doakes, Batista, Matthews, Quinn, Rita and Lundy use a shared **MakeHuman/MPFB core CC0 human mesh/rig family**, fitted core clothing/hair/eyes/brows, and original profile morphs, styling, facial hair/scalp texture edits, badges, glasses and Idle/Walk animation. These are stylized fan interpretations, not actor scans or extracted television/game models. Debra follows the latest dark-brown loose-hair photo reference. The previous blonde direction is superseded.

- Original creators: MakeHuman Community / MPFB contributors, core system human assets.
- Primary license: [MakeHuman asset license](https://github.com/makehumancommunity/makehuman/blob/master/LICENSE.md), [license explanation](https://www.makehumancommunity.org/about/license.html). Core asset data is CC0; this does not relicense MakeHuman program code.
- Converted data distributor: [HumanForge by abdulrehman043](https://github.com/abdulrehman043/humanforge/tree/2226df1f50a04c5a8e1c02ea33780d28337dfbb1/assets/human), pinned commit `2226df1f50a04c5a8e1c02ea33780d28337dfbb1`.
- Mirror asset declaration: [LICENSE.ASSETS.md](https://github.com/abdulrehman043/humanforge/blob/2226df1f50a04c5a8e1c02ea33780d28337dfbb1/LICENSE.ASSETS.md), CC0-1.0. Selected core assets supply the human family; Rita's individual community dress is recorded separately below. No complete community collection or mirror SDK/code is installed or executed.
- The first-party model server was unavailable during review. The converted mirror and primary licensing records are distinguished here deliberately. No ownership of Dexter or its characters is claimed.
- [Exact source/download/hash record](../art-source/cast/selected-inputs.json), [authored profiles](../art-source/cast/profiles.json), [generated runtime inventory](cast/manifest.json), [implementation and limitations](../docs/CAST-CORRECTION.md).

Selected source data files total about 7.1 MB compressed. Review covers pinned URLs, lengths/hashes, bounded decompression, data-only formats, local texture references, rig/animation structure and 1K texture limits. This is structural inspection and provenance tracking, not an antivirus guarantee. No executable/model downloader, engine, giant asset pack, paid API, or actor photographs were added. Source-only inputs and unused prepared textures stay outside the browser export.


## Nine reference-led profiles (2026-11-16)

The user supplied nine visual references, now mapped in order to Dexter, Debra, Masuka, Doakes, Batista, Matthews, Quinn, Rita and Lundy. They are not distributed, sampled into textures or treated as reusable source art. Debra's latest brown-haired reference supersedes the previous blonde direction. Lundy occupies the planned investigative authority role, with LaGuerta excluded.

The existing pinned CC0 family above supplies the additional individual core garments (long-sleeve casual top/jeans and formal suit), short/long hairstyles, aged skin, eyes and shoes. New source files use the same commit and exact per-file records in [selected-inputs.json](../art-source/cast/selected-inputs.json). No downloaded code is executed.

Rita's shift dress is **Shift dress by MargaretToigo**, declared **CC0-1.0** by the pinned distributor's [asset license table](https://github.com/abdulrehman043/humanforge/blob/2226df1f50a04c5a8e1c02ea33780d28337dfbb1/LICENSE.ASSETS.md). [Original community source](https://www.makehumancommunity.org/node/1724), via the MakeHuman CC0 dress01 pack. The primary page was unavailable during this review; attribution and CC0 evidence were checked in the pinned distributor record, not independently retrieved from that page. Only its individual compressed geometry and 1K texture were selected; no whole pack was downloaded.

Original small fabric patterns, garment cutting/fitting, neckline/ID/tie accessories and profile face/body adjustments were authored for this game. Existing garment vertices, UVs and skin weights are clipped/interpolated together, then deduplicated; source bytes stay preserved. Replaced runtime textures are moved to the source-only intermediate archive and remain in history. Shared 1K-or-smaller PNGs and one rig avoid a separate high-resolution human library for every person.

The exact scope, current cast roles, known art limitations and verification are in [REFERENCE-CAST.md](../docs/REFERENCE-CAST.md). Structural verification and hashing are not an antivirus guarantee; these remain stylized interpretations rather than licensed actor scans.

## Mile Nine wetland

Selected Kenney Nature Kit vegetation, Wolfgang_ crickets, Peludo water foley and Thimras park ambience use CC0-1.0. The [complete source, creator, license and modification record](../docs/EVERGLADES.md) distinguishes the atmospheric recordings from authentic Florida field recordings. Exact URLs, bytes and SHA-256 checks are in [the selected-asset manifest](wetland/manifest.json). No television soundtrack or extracted game assets are used.

## Voices, rooms and music

The cast performs original lines synthesized with stock voices from [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M) by hexgrad (Apache-2.0 weights), using [kokoro-onnx](https://github.com/thewh1teagle/kokoro-onnx) (MIT) and [converted ONNX and voice data](https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.1). Only the rendered Ogg speech ships. The [production manifest](audio/voices/manifest.json) records captions, speaker, duration, synthesis fingerprint and file SHA-256 for each recording. The toolchain and model hashes are in [voice_audition.py](../tools/voice_audition.py) and [the temporary dependency lock](../tools/voice-requirements.txt). No actor voice models, show recordings or commercial music were used.

Kenney supplied twelve CC0 effects from [Interface Sounds](https://kenney.nl/assets/interface-sounds) and [RPG Audio](https://kenney.nl/assets/rpg-audio). The seven other cues are original project creations under CC0, including the slow tension score, passing traffic, ventilation and lab equipment. See the [source and checksum ledger](audio/sources.json), [interface license](audio/LICENSE-Kenney-interface-sounds.txt), [RPG license](audio/LICENSE-Kenney-rpg-audio.txt) and [original synthesis code](../tools/build_immersion_audio.py).

## Static courtroom supporting cast

Seven original judge, counsel, respondent, uniformed officer and gallery profiles use the same pinned CC0 MakeHuman/MPFB core anatomy, clothing, hair and shared textures credited above. The new characters are not based on actors. [Build, provenance and performance](../docs/COURT-EXTRAS.md).
