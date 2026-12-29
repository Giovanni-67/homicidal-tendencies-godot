# Graphics profiles

**Save preference versus effective quality.** Low/Auto remains the player's saved setting, not a device fingerprint or a permanently forced rendering tier. A first-time Chromium/Gecko browser with a known software or unverified renderer starts at Low; an existing saved Auto or Low is retained, along with every other control and case record. Settings explains the effective tier.

| Renderer | Low | Auto |
|---|---|---|
| Native desktop | 0x MSAA; 2048px atlas; fewer shadow passes | Existing authored shadow maps and 4x MSAA |
| Browser, identified hardware | Stable 0x MSAA and original atlas; fewer shadow passes | Starts at Low, qualifies authored shadows after sustained responsive gameplay |
| Browser, unverified renderer | Stable 0x MSAA and at most 2048px atlas; at most one directional split | Same safe Low for the session; no speculative expensive upgrade |
| Browser, identified software renderer | Stable 0x MSAA, 1024px atlas, no shadow passes; lighting retained | Same safe Low; explicitly says why |
| WebKit / unknown engine | Previous 0x MSAA and authored shadows; no new shadow or atlas mutations | Same compatibility path |

Browser Low/Auto never reallocates multisampling or shadow-atlas textures at runtime. For hardware Auto, a new room or requested change starts conservative. Only foreground, focused, active gameplay contributes frame-time samples. At least 135 frames in 3 seconds with ≤8% above 35ms and no frame over 100ms qualify full shadows. Three severe frames or a sustained slow full-quality window falls back and latches Low for the session; the persisted requested mode is not overwritten. A new browser session starts safe again rather than immediately retrying full quality. The unknown-engine/WebKit compatibility path is unchanged; the repeated WebKit Low reload issue from earlier tests is **not** a claimed fix.

Low preserves all geometry, textures, light color/energy, full-resolution game world, HUD, notebook and independent evidence reader. Hardware Low uses at most two directional splits and disables secondary omnidirectional shadow maps when another directional shadow exists. The stronger verified software-renderer fallback removes the shadow pass, not the lights or scene. Browser Auto restores the authored shadow configuration after qualification (not 4x MSAA). No new assets, gameplay rules, or storage formats. A prior 80% world-scale experiment was rejected due to WebKit same-image framebuffer blits and an unproven desktop win; no world/UI downsampling is used here.

## Evidence and repeatable checks

Run the canonical native test suites, then an exact local export. Browser probes use real Settings buttons, physical keyboard input and isolated browser save contexts. No normal game-origin checkpoint seeds or user-profile writes.

- tools/adaptive-graphics-browser.cjs compares repeated Low/Auto/Low/Auto and persisted Auto reload/continue, checks actual requested/effective settings and stable browser framebuffer, samples real WebGL draws, submitted triangles, frame intervals, resource fetch versus engine-ready times, screenshot and keyboard turn. Set TEST_WEB_ROOT to the exact export, TEST_OUTPUT to an ignored test folder, SOFTWARE=1 for forced SwiftShader or SOFTWARE=0 for hardware; use CANDIDATE=1 for new runtime assertions. TEST_WIDTH/TEST_HEIGHT default 960x600. TEST_SCENE=swamp and QUICK_FIELD=1 require EARNED_FIXTURE containing already earned, approved loopback key/value checkpoint data; no fixture is committed.
- tools/graphics-browser-probe.cjs verifies requested/effective profiles, full-resolution notebook/document text and reload. BROWSER_ENGINE=chrome or webkit and EXPECT_PROFILE=1 verifies actual profiles. PLAYWRIGHT_MODULE_PATH may point to the existing matching Playwright install.
- Existing Windows Playwright WebKit baseline had same-image glBlitFramebuffer warnings before profile changes. Only that exact known warning can be explicitly recorded with ALLOW_KNOWN_WEBKIT_BLIT=1; repeated reload context loss still unresolved. Chromium probes reject renderer/page errors and lost contexts.

### Measured software renderer (exact local Chrome, 960x600; unchanged same Metro desk camera)

| | Original 5f13ae2 PCK | Adaptive candidate |
|---|---:|---:|
| Auto median frame interval, repeated toggles/reload | 558–579 ms | 116.7–120.8 ms (safe software profile) |
| Low median frame interval | 166.6–179.1 ms | 104.1–125.0 ms |
| 3D draw submissions / triangles, first comparable camera | 1,509 / 3,567,908 (Auto) | 425 / 576,374 |
| Raw engine ready after initial loopback load | 4.17 s | 3.45 s |
| Raw reload to engine ready | 3.83 s | 2.57 s |
| Enter case, initial / after reload | 3.63 / 3.22 s | 0.93 / 0.97 s |
| Repeated actual keyboard menu/toggle route | 2.1–12.8 s | 2.6–2.8 s |

Candidate fresh requested Low, toggled Auto retained explicit requested mode while safely rendering the software profile, and reload preserved that requested Auto. Zero page/GL errors or context loss. Actual keyboard turning and readable notebook passed; case stage/evidence remained unchanged. Initial 144 MB raw PCK/WASM loopback transfers completed in under .6s; a remote cold load also depends on real network/CDN/cache performance, not represented by these timings. The software stress renderer still renders slowly; these measured improvements are not a minimum-machine FPS or macOS Safari/Opera guarantee. Earlier exact hardware RTX 5080 baseline at 1440x900 had 5.9ms median intervals both Auto and Low, so low-end software responsiveness and hardware shadow quality must be evaluated separately.

### Hardware confirmation (same 1440x900 Metro camera, RTX 5080)

The exact adaptive candidate's first cold hardware session took 25.77 s to engine-ready despite PCK/WASM response-end below 0.48 s. Auto began Low, then promoted, but genuine slow transitional frames triggered the deliberate session latch; Settings showed "Auto chose Low for this session after slow frames." Repeated Low/Auto toggles took 0.28–0.29 s and the camera rendered around 5.6–5.7ms/frame. No MSAA/atlas allocation churn.

An ordinary reload took 2.32 s, retained requested Auto, initially selected Low, and promoted full authored shadows in actual focused gameplay: four directional splits, two omni shadows, 1,463 draws / 3,621,295 triangles, median 5.7ms / p95 6.2ms. The old same-camera hardware median was 5.9ms; no dramatic RTX performance gain is claimed. The full-quality screenshot has the authored floor/desk/character shadows; browser 4x MSAA remains intentionally off for framebuffer stability. The exact hardware repeated-toggle/reload gate passed with no context loss or console/page errors and preserved case records; the primary concern is reliability on slower hardware, not a cosmetic benchmark claim.
