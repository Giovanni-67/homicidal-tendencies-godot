# V7 Metro ordinary NPC clearance and hallway wayfinding

The original navigation margin used a torso-only approximation. Actual imported arm and hand envelopes extend beyond it; widened route-clearance checks prevent contact at reachable furniture edges while preserving ordinary NPC interactions.

Use a .48m Metro-only navigation clearance, retaining the original physical body colliders, .31m shared guard-path default, existing authored stations, speeds, movement/yield decisions, perception, dialogue and save records. The two representative old-grid waypoints now resolve to (2.8,0,1.6) and (-9.2,0,2.0); the native regression samples the actual posed arms at each old and replacement point and checks old contact/new no contact. Every authored station-to-station route and edge remains reachable. A blanket .62m trial was rejected because it increased Batista recoveries.

Same 900-frame native movement/yield observation: baseline vs .48m Batista walked 15.33 vs 15.75m, recoveries 1 vs 1; Debra 7.87 vs 7.66m, 3 vs 3; Doakes 15.75 vs 15.75m, 1 vs 1; Masuka 27.93 vs 27.93m, 0 vs 0. No observed arm-envelope contacts in either general run; the targeted test demonstrates the specific removed risk. This is not a universal skinned-mesh collision guarantee.

All five blind runs, materials, opaque perception layers, movement collision and interaction restrictions remain unchanged. The real open lab-to-bullpen aisle gets a fitted lab-facing BULLPEN / EAST DESKS sign above the existing header, not an out-of-world NPC locator or transparent wall. A real navigation route crosses the opening to the Debra vicinity; native layout assertions verify the sign, original opaque blinds, and open path. No new assets or audio.

Canonical targeted props, stealth/perception, reactive cast, layout and After Hours all passed, with isolated save/UID gates. Actual browser camera proof and merged export remain pending.
