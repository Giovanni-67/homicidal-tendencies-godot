# Character source art and actual Unreal import

Verified 13 November 2026. This pipeline prepares the approved local browser cast
for Unreal; it does not provide an exact actor likeness or a MetaHuman. The models
are generated human placeholders with skinned geometry, embedded textures, and
24-joint rigs. They replace box figures only after the editor imports the assets
and the runtime uses those imported meshes and animation paths.

## Sources and license

- **Player:** the existing olive-shirt, khaki-trouser adaptation of
  [VibeAssets zpepqtthci](https://vibeassets.io/a/zpepqtthci). The original local
  adaptation retains gloves, dark boots, source skinning, and outfit materials.
- **Lookout:** the original red plaid camper from
  [VibeAssets zpepqtthci](https://vibeassets.io/a/zpepqtthci).
- **Voss:** the navy quarter-zip character from
  [VibeAssets grzp782xf7](https://vibeassets.io/a/grzp782xf7).

Both primary publisher pages currently declare **CC0 / public domain**. The
publisher describes Meshy image-to-3D generation and automated rigging. The
project has not independently audited the upstream generation histories or image
rights. The local adaptation and these data derivatives use
[CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/).
This does not grant rights to a television franchise or actor likeness.

`SourceArt/Characters/Original/` preserves the actual local input GLBs byte for
byte. `ORIGINAL-LICENSES.md` preserves the browser project's existing provenance
text. That historical file's Player hash is stale: it lists `f64aa040...`, while
the current Player copied for this pipeline measures
`4d549e0e3774f174bcc17b66061d9ab2edb9cd5b1e358be3a455bce9c2b9ce81`.
Lookout and Voss match their historical credit hashes. The authoritative measured
hashes for these particular copies and their derivatives are recorded in
`SourceArt/Characters/manifest.json`. No new third-party downloads or installs
were needed for this work.

## Prepared derivatives

The prepared `Player.glb`, `Lookout.glb`, and `Voss.glb` preserve the input mesh,
skin, joint hierarchy, materials, and embedded texture bytes. Locomotion
translations for Hips/root nodes are held at their bind-position X/Z coordinates
in glTF's Y-up coordinate system; vertical gait is retained. Gameplay movement
must continue to move the actor, while animation drives the skeleton.

Each derivative adds a one-second **Idle** clip with two identical transform
keys. It samples upper-body Walk tracks at 24% of the cycle and resets hips and
legs to their bind transforms, avoiding a frozen walking leg. This is a static
planted pose, not an authored breathing or performance animation. Visual pose
quality still needs inspection in Unreal.

| Character | Original bytes | Prepared bytes | Prepared clips |
| --- | ---: | ---: | --- |
| Player | 3,439,020 | 3,456,428 | Walk, Run, Idle |
| Lookout | 3,062,188 | 3,079,604 | Walk, Run, Idle |
| Voss | 2,052,428 | 2,070,940 | Walk, Idle |

Voss has **no Run clip**; no fake animation is labeled Run. Both source and
prepared art remain outside `Content/` and are not cooked as loose game assets.
Their combined size is 17,160,608 bytes before the small manifest and credit files.

## Running the import

Enable `PythonScriptPlugin`, `EditorScriptingUtilities`, `Interchange`,
`InterchangeEditor`, and `InterchangeAssets`, then restart the editor if needed.
With Play mode stopped, execute `Tools/ImportCharacters.py` using the editor's
Python script command. No GLB factory is forced: `AssetTools.import_asset_tasks`
routes supported GLB files through Interchange. The script uses an
`InterchangePipelineStackOverride` containing a configured
`InterchangeGenericAssetsPipeline`, enables skeletal meshes and bone animation,
combines source sections into one skeletal mesh, and disables static mesh import.

Import destinations:

- `/Game/Characters/Player`
- `/Game/Characters/Lookout`
- `/Game/Characters/Voss`

The script inspects actual results, requires exactly one real `SkeletalMesh` for
each character and recognizable `AnimSequence` assets for every listed clip,
then saves those assets. It writes **actual object paths returned by the editor**
to `SourceArt/Characters/runtime-assets.json`; it does not predict or fabricate
asset names. The JSON is emitted only after all three imports validate and save.
The runtime should use these recorded mesh, skeleton, and animation paths.

The destination folders must initially be empty. Repeat runs reuse assets tagged
`HT_CharacterPipeline=cc0-glb-v1` with the same source hash and validate their
contents again. The script refuses to overwrite unrelated or untagged content.
A failed first import may leave partial assets; inspect the editor log and those
assets before repairing and rerunning. The importer does not assign meshes to
actors, adjust their runtime facing/height, build an Animation Blueprint, or
establish visual quality by itself.

Offline commands from the Unreal project directory:

```powershell
python Tools/ImportCharacters.py --verify-only
python Tools/ImportCharacters.py --prepare
```

The second command deterministically rebuilds the prepared GLBs from the retained
originals; it does not invoke Unreal or produce `.uasset` files.

## Verified and pending

Offline checks passed for the six GLB hashes and headers, embedded-only resources,
real skins and animation tracks, preserved geometry/material/texture data, fixed
root X/Z channels, and identical planted Idle keys. Python syntax passed.

**Unreal import is unrun as of this preparation.** There are no generated character
`.uasset` files or runtime mapping yet. The editor must verify GLB support, mesh
and skeleton scale, imported material fidelity, clip naming, animation playback,
Idle posture, shader compilation, and scene integration.

Primary API references:
[AssetImportTask](https://dev.epicgames.com/documentation/en-us/unreal-engine/python-api/class/AssetImportTask?application_version=5.7),
[InterchangePipelineStackOverride](https://dev.epicgames.com/documentation/en-us/unreal-engine/python-api/class/InterchangePipelineStackOverride?application_version=5.7),
[InterchangeGenericAssetsPipeline](https://dev.epicgames.com/documentation/en-us/unreal-engine/python-api/class/InterchangeGenericAssetsPipeline?application_version=5.7),
[InterchangeGenericMeshPipeline](https://dev.epicgames.com/documentation/en-us/unreal-engine/python-api/class/InterchangeGenericMeshPipeline?application_version=5.7),
[InterchangeGenericAnimationPipeline](https://dev.epicgames.com/documentation/en-us/unreal-engine/python-api/class/InterchangeGenericAnimationPipeline?application_version=5.7).
The checked-out UE 5.9 `AssetTools.cpp` also confirms that unset-factory asset
tasks use Interchange and accept pipeline overrides from the task's options.
