# December 23 quality pass

This pass builds on the existing December 20 polish branch, not a new story milestone. Existing investigations, dialogue recordings, keys, save versions and deployment are unchanged.

## Player-facing improvements
- Stronger HUD contrast, dimmed modal backgrounds, keyboard reading shortcuts, text-scaled audio settings and corrected Settings-to-title navigation.
- Forensic workbench layout scales for larger text, slides keep their own focus, controls display adjustment values and photo zoom preserves keyboard focus.
- Character speech and reading gestures ease between poses, visible active characters sample more smoothly, paper attaches after torso movement, and hidden cast-viewer characters stop updating.
- Reception woodwork, interview-room lower-wall finishes, apartment trim, shutter details, bedding and rugs use existing materials and non-solid decoration.
- Dialogue ducking and ambient transitions are smoother; menu suspension preserves audio timing; footstep and UI-cue priorities avoid pool contention.
- Native checkpoints are staged before replacing the previous file; malformed records are rejected without losing current session state.

## Verification
Godot 4.7.2 clean headless import; 19/19 native suites passed, including new checkpoint integrity tests and the existing controls, UI and audio polish suites. CI and the Windows build script now run all 19 suites. Web release export succeeded. A short real Chromium session started a fresh investigation, paused and resumed, opened and recorded both pages of the first file, reloaded, and continued with the saved document. No browser errors were reported. Screenshots were inspected from that route.

No full-story browser replay, mobile-device performance benchmark or visual review of every environment was performed. No new large assets or dependencies, and no merge or deployment.

## Second finish pass

The title menu now has a separated primary action and leaves the room visible; in-game HUD panels fit their text without overlapping the toast or captions. Monitor screens display a shared procedural desktop graphic, signs/nameplates are clearer, and chair/stool finishes are more distinguishable. The field environment uses crossing water ripples, silty banks, damp mud tint, subtle deck variation and 30 extra reeds in the existing batch. The forensic workstation keeps the specimen and controls together at 1280px with 150% text, and keyboard focus skips disabled actions.

The expanded browser route identified a real immediate-refresh settings persistence defect. A fully validated synchronous browser checkpoint now stores all keybindings, text size, sensitivity, hints and audio preferences, while retaining existing file and audio fallbacks. Native configuration storage is unchanged. It does not claim success when the browser write fails.

The first pass also passed GitHub Actions (run 51430099397). The second pass passed 12 targeted native suites after a shader swizzle correction; settings/rules/persistence and UI/audio/forensics/controls were retested after the final fixes. The final Web export and expanded Chromium smoke passed: a real fresh save and reload, title/settings navigation, 110% text size and custom F interaction binding retained immediately after reload, and a separate explicitly seeded visual checkpoint rendered the wetland shader without browser errors. Visual inspection confirmed the HUD rectangles no longer overlap. No new large assets or gameplay additions.
