# Miami Metro Implementation Plan

Goal: verify Godot browser viability through one playable investigation foundation.
Architecture: separate case rules, input/settings persistence, player, world construction and interface. Godot 4.7.2 GDScript Compatibility, no third-party runtime plugins. Spec: DESIGN.md.

- [x] Write and run failing case/settings regression tests: stage gates, wrong deduction, malformed saves, remap/reload, conflict rejection.
- [x] Implement data-driven case and settings; tests must pass, including a fresh process.
- [x] Import selected existing CC0 source assets, preserve provenance and hashes.
- [x] Build furnished reconstruction and camera/interaction/menu boundaries.
- [x] Native import/parse and headless tests; export single-thread web.
- [x] Real browser playthrough and persistence after reload; capture screenshots and report measured performance/storage.
- [x] Review diff, commit coherent checkpoints, publish source and tested preview when verified.

Review focus: blocking storage, corrupt or future-version saves, input conflicts/Escape, interaction through walls, restoring pointer after browser testing. Full character likeness and final environment art are later gates, never implied by a successful build.
