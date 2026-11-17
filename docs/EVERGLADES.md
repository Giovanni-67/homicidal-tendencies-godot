# Mile Nine field follow-up

This compact fictional service access extends The Missing Sample. It does not replace or invalidate the original custody finding. A source supplement on the west laboratory bench links B-17's collection site to a photographed, unverified empty survey cooler. Read the custody request and independent analysis too, then deliberately choose field travel at the notice beside Metro's exit.

## Environment and references

The direction is a marsh-edge service trail beside a palm/shrub hammock, with sawgrass-like clumps, shallow water, mud, a short boardwalk and an isolated numbered evidence station. It is a stylized fictional location, not a surveyed recreation or a botanical simulation. No alpine trees, mountain terrain or arbitrary boulder field are used. Vegetation is modelled opaque mesh, rendered in batches; water uses two opaque ripple surfaces, avoiding transparent-overdraw stacks.

- [NPS Everglades habitats](https://www.nps.gov/ever/learn/nature/habitats.htm)
- [NPS mangroves](https://www.nps.gov/ever/learn/nature/mangroves.htm): tidal mangrove habitat is distinct from inland sawgrass/cypress marsh. This scene does not claim to reproduce both together.
- [USGS Everglades ecology](https://www.usgs.gov/geology-and-ecology-of-national-parks/ecology-everglades-national-park)
- [Florida Museum South Florida environments](https://www.floridamuseum.ufl.edu/southflorida/regions/everglades/)
- [Dexter establishing-shot locations](https://www.seeing-stars.com/Dexter/EstablishingShots.shtml), secondary filming reference. California locations doubling Miami are not treated as botanical evidence of Florida habitat.

## Playable investigation

The western trail is open. The protected cooler tag and independently dated survey log can be examined in either order. The screening packet and maintenance tracks are additional observations. The field notebook separates attributed observations from interpretations and requires an explicit comparison before the supported finding. An early dumping allegation requires the extra screening observation before correction. There is no irreversible failure.

The eastern survey bank is closed for erosion. Quinn uses the existing guard/perception/navigation architecture to patrol the bank, acquire visual suspicion, investigate and search. Shrub interiors provide simplified, opaque physical cover; crouching in open ground still remains visible. A challenge leads to a supervised inspection, retaining access to the physical log. It does not teleport the player, invent evidence or reset the case. The field finding is submitted to Batista after physically returning to Metro.

The version-1 field record uses its own browser checkpoint key and validated native record. Original version-2 case and social records remain separate. Reloads retain field evidence, conclusions and escort consequences, and resume field travel at the safe arrival boardwalk. Patrol position is transient and restarts on arrival. Replaced locations are removed and freed rather than retained as hidden duplicate maps.

## Selected assets and safety review

Exact filenames, byte counts, SHA-256 hashes, creators, source/download URLs, licenses and audio modifications are in [the runtime manifest](../assets/wetland/manifest.json). `tools/verify_wetland_assets.py` verifies bounded data formats and safe model references. Source review is structural and provenance review, not an antivirus guarantee. No downloaded scripts/installers were executed.

- **Kenney Nature Kit 2.1**, Kenney, **CC0-1.0**. [Primary asset page](https://kenney.nl/assets/nature-kit), [creator's OpenGameArt distribution](https://opengameart.org/content/nature-kit), [license](https://creativecommons.org/publicdomain/zero/1.0/). The primary download URL returned an HTML page, and its current signed-link endpoint refused access; the creator's OpenGameArt ZIP was used instead. Archive license retained in `assets/wetland/LICENSE.txt`. Only selected GLB data was extracted; no complete pack is imported. Palette surfaces are embedded; models have no external file or network references. Scale, placement, palette, trunk proportions and instancing changed in-engine; source model bytes remain unchanged.
- **Crickets Ambient Noise (Loopable)**, Wolfgang_, **CC0-1.0**. [Original page](https://opengameart.org/content/crickets-ambient-noise-loopable). Selected MP3 unchanged.
- **Water Splash and sand footsteps**, Peludo, **CC0-1.0**. [Original page](https://opengameart.org/content/water-splash-and-sand-footsteps). Only splash1 recording selected for quiet wet-ground footfalls; pitch/level changed in-engine.
- **Park ambiences**, Thimras, **CC0-1.0**. [Original page](https://opengameart.org/content/park-ambiences). Bounded prefixes of the bird, river and wind recordings were fetched, trimmed to at most eight seconds, downsampled to mono 22.05 kHz PCM and faded. Godot imports WAV using compression mode 2. These were recorded in Adelaide, Australia: they are atmospheric sound-design ingredients, **not recordings claimed to be from Florida**, nor a guarantee of region-specific bird species. No television audio/music is included.

Ambient volume has mute/25/50/75/100% controls. Ambience pauses in menus and unloads with the area; footfalls follow actual movement rather than an always-running loop.

## Verification status

See the milestone report for actual browser route results, comparable profiling, storage and remaining limitations. A rendered scene or passing state tests alone does not certify completion.
