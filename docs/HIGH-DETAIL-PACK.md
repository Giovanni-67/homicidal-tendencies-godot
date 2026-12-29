# Optional scene-local High graphics packs

Low is the first-launch and legacy-settings default. The old Auto preference
does **not** count as permission to retrieve High assets. Only the visible
**Use High graphics** action writes the new affirmative
preference. The title never retrieves an optional pack even when High is
already selected: it requests only the scene that the player actually enters; the **Use Low graphics** action cancels download/activation and
persists Low again. Settings explain the scene-local download before selection:
High loads only the extra scenery of the current area after opt-in, with other
areas considered separately on entry; Low makes no additional scenery requests.
No quality action updates case, route or evidence records. The High action stays
visible and keyboard reachable even when unsupported; Settings provide the
specific reason before and after an attempted opt-in, including adjacent to the
focused High button when the settings reader is scrolled on a small screen.
WebKit compatibility,
unverified browser graphics, reported software rendering, unavailable GPU
identification and actual session performance lock have distinct explanations.
Portrait viewport size is not an eligibility signal. Apartment preparation
keeps its existing four-second bound; an actual timeout is identified as
preparation exceeding that limit, not reported as missing models.

## Separate resource boundary

The main Web export continues to contain the standard scene and excludes
`art-source/*` and `assets/high_detail/*`. Source assets remain separately stored under `art-source/high_detail/<scope>`.
Every fixed registered GLB must have embedded images/buffers and a static,
visual-only scene. The scope registry lives in `scripts/high_detail_pack.gd`.
The wetland scope keeps the existing V7 foliage IDs and external names. Other
scopes opt in only when their scene provides the visual swap interface:

- `wetland`: `tree_palmDetailedTall`, `tree_oak_soft`, `plant_bushDetailed`
- `courtroom`: `judge_high`, `gallery_observer_high`, `counsel_attorney_high` (V14 geometry-only, exact existing textured counsel material reused after local pose/material validation; no external image URI)
- `metro`: `bookcaseOpen`, `books`, `lampRoundTable`, `officePrinter`, `officeNotepads`
- `apartment`: `bookcaseOpen`, `books`, `lampRoundTable`, `lampRoundFloor`, `apartment_lounge_dressing`
- `harbor`: `harbor_waterfront_facades`

A scope's incomplete asset set is not a valid pack; never publish a partial set.
When a scope has not shipped a visual swap, its scene remains Low. Production
release stages must include all reviewed packs for scenes with implemented swaps.

Produce the optional files only after the normal base export and lawful,
reviewed visuals are available:

```
Godot --headless --path . --script tools/build_high_detail_pack.gd -- <absolute-source-dir> <absolute-output-dir> [scene-scope]
```

The optional third argument defaults to `wetland` for compatibility. Each
non-wetland scope produces `high-detail-<scope>.pck` and
`high-detail-<scope>.json`; wetland retains `high-detail.pck` and
`high-detail.json`. Place the reviewed external pairs alongside Godot's
`game/index.html` at the same origin (or next to the native executable).
Never combine them into the initial base export or preload them in HTML. The offline builder imports raw GLBs into compressed, self-contained visual PackedScenes (.scn), preserving authored material textures. The optional PCK contains these prebuilt scenes and an internal manifest;
each separate PCK has a 12 MiB upper bound. Its external authority records exact byte count
and SHA256. Native and Web paths reject bad sizes/hashes and missing,
unexpected or mismatched manifest entries before using any model; prepared scenes must have zero external dependencies. The
loader additionally reads the pinned Godot 4.7.2 unencrypted version-4 PCK
file table before mounting, rejects unexpected, duplicate, cross-scene,
overlapping or out-of-range file entries, and permits exactly the registered
scene manifest and models. Mounted namespaces cannot replace existing base
resources. Only dependency-free PackedScenes with static visual node types
and no attached scripts may be instantiated; this is not a generic user-upload
or untrusted content loader. This integrity
check detects damaged or mismatched files, not a separate signed publisher
identity. The base resource manifest and asset credits remain authoritative
for Low; optional model provenance/credits travel with the separately
reviewed art source.

High is conservative: unverified/browser software renderers retain Low;
eligible browser hardware must first sustain responsive real gameplay or an actual
visible cinematic camera (not Settings, Pause, title or a background tab)
before adding visual detail and authored shadow passes. Each new scene
requalifies independently; testimony/outcome and harbor/boat reuse one stage. The one-time, visibly announced prepared-scene swap is excluded from gameplay frame sampling, followed by a bounded first-render settling window (minimum 1.2 seconds and 12 completed frames, maximum 4 seconds; the crossing frame is excluded); subsequent sustained slow frames still trigger fallback. Slow renderers
fall back and latch Low for the session. A real failure in the active scope
restores all rendered High detail, retains the failed-scope status, and
persists the overall Low preference with a visible explanation. The player may
explicitly reselect High; there is no repeated automatic failed download.
An inactive or departed scope failure is ignored, and a scope with no approved
High art does not silently change the saved preference. On Low startup the service makes zero optional network requests,
does not mount a pack, and instantiates zero High models. A previously explicitly
saved High preference may retrieve the matching optional pack **after entry**
on a later launch, never during title startup. Leaving a scene cancels its
in-flight request, rejects stale swap/failure callbacks and restores a retained
old stage to Low. Verified mounted pack data may remain available in-process
for a later re-entry; only the active scene can show High visuals.
Switching to Low removes the High visual batches; Godot can keep the mounted
resource namespace/cache for the current process, but no High model is
rendered in Low. A subsequent Low launch requests none of its bytes.

## Visual-only swap contract

The active visible scene provides `high_detail_active` and
`set_high_detail(enabled: bool, pack: Node) -> bool`. The host owns consent,
scene selection, download, qualification and fallback; scenes must not fetch.
Use `pack.make_scene(fixed_id)` to stage *all* candidate meshes, validate their
role-specific geometry/placement/budget, then atomically replace visual nodes
only. Any candidate failure leaves Low untouched and the host persists Low.
Disable restores exact original visuals without changing collisions, routes,
records, player/camera transforms or any staged story progress. Scene-specific
native and browser tests independently check those invariants.

Mile Nine retains exact authored terrain, path boundaries, cover,
collider shapes/positions, interactions, evidence, player transform and
guard/routine state. Only three foreground vegetation categories are
replaced after every new batch is prepared successfully. Distant trees,
reeds, grass and physical geometry remain unchanged. The High source
models retain their materials and fit the same normalized height and
placements. The runtime rejects >6 surfaces or >6000 source triangles per
tree, >1200 per bush. These are bounded complexity limits, not a minimum
hardware or physical Mac/Safari performance claim.

Settings focus is restored and scrolled into view after its layout settles.
The Low and High options are distinct; no confusing Auto/anti-aliasing
toggle appears. WebKit stays on its existing compatibility renderer.

## Verification

`tests/test_high_detail_pack.gd` constructs a small isolated PCK using existing
Low source GLBs as **loader fixtures**, not upgraded visuals. It verifies
fresh/legacy preferences, honest explicit persistence, malformed rejection,
byte integrity, opt-in mount/decode, exact collider/interaction preservation,
all-or-nothing foreground replacement and return to Low. It also checks
per-scene namespaces, correct-hash wrong-scope and unexpected-resource
rejection before mounting, the isolated native host with two separate fixture
scopes, camera-beat pack reuse, new-scene lazy loading, stale failure isolation,
Low restoration and missing-pack fallback without gameplay record changes. The standard
native verifier includes this suite. Actual optional art must be verified
separately with the exact pack and actual renderer.

Each actual scope must pass the offline split gate against the exact base export.
This inspects the standalone base PCK table for raw art-source entries and
exact optional GLB import URI hashes, plus absence of every scope's prepared
resource namespace. Low base assets sharing a basename remain allowed:

```
Godot --headless --path . --script tools/verify_high_detail_split.gd -- <base-pck> <optional-dir> [scene-scope]
```

Use the dedicated local `tools/high-detail-browser.cjs` wetland route (with
`TEST_WEB_ROOT` and an approved earned Mile Nine checkpoint
`EARNED_FIXTURE`). `TEST_FLOW=legacy|failure|success|eligibility` keeps separate
test-owned browser contexts and measures actual requests, settings focus,
gameplay swaps and reloads. It is not a claim of hardware coverage without
a recorded run.

The eligibility-only browser check needs no story fixture. Use `TEST_FLOW=eligibility` with `SOFTWARE=1` (actual software rendering) or `MASK_GPU=1` (test-owned browser deliberately hides GPU identification). An explicit `EXPECT_HIGH_REASON` asserts the exact refusal. Set `TEST_VIEWPORT_WIDTH=540` and `TEST_VIEWPORT_HEIGHT=1168` for narrow portrait. Neither test identifies a different player's hardware.
