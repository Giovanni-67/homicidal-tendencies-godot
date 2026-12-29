# Dexter: polish playtest handoff

## Which version?

The work-in-progress branch is [feat/dexter-polish](https://github.com/Giovanni-67/homicidal-tendencies-godot/tree/feat/dexter-polish). It is separate from the GitHub Pages game on main. A private preview or local export tests that candidate; neither requires merging it. Do not mistake main's public game for the latest polish changes.

The project uses **Godot 4.7.2 standard (GDScript), Compatibility rendering** and a single-threaded WebGL 2 export. Use the matching official Godot version; C#, Unreal, a custom engine build and all-platform templates are not required. The Intel Mac needs a compatible x86-64 or universal macOS editor. No installation is required merely to open a previously built web preview.

## Open the private browser preview

Use the owner-only preview link already provided in chat, with the authorized account. The hosted snapshot may lag the latest branch: getting to its title screen does not prove that it contains every recent change. Compare the stated build/commit with the branch source before reporting a regression.

- **Recommended on the Intel MacBook: Opera GX or another Chromium desktop browser.** Chromium passed the compact controls and reload gates; a Windows WebKit engine test reached playable state via keyboard look but failed mouse capture and reported WebGL framebuffer errors even with multisampling disabled. This is not proof of actual Mac Safari behavior, and Safari is not yet accepted.
- The Web export is roughly **140 MB uncompressed**: about 101 MB of game data and 40 MB of WebAssembly. A first load may take time on a slow connection. Godot's built-in splash and progress bar report download progress; compilation/initialization can continue after download. Keep the tab open until the title screen appears.
- If the preview itself asks you to sign in, use the authorized account. If opening it shows the game splash or an engine error instead, wait for loading to finish, note the exact error, and try the same URL in a desktop Chromium browser. Use a normal browser window rather than a private session for persistent progress. Do not clear the site's data or change the preview to public access as a troubleshooting step. If the title shows STORAGE READ WARNING, use Retry loading investigation rather than starting fresh if you want to preserve past progress. A confirmed fresh start replaces the existing investigation records; cancel leaves them intact. A STORAGE WARNING for a failed write instead offers Retry saving current investigation.
- A usable game requires WebGL 2, WebAssembly and a desktop keyboard. Touch controls and mobile browser acceptance are not established. If visual rendering or mouse capture fails on the Mac, use the keyboard look fallback below (when available in that candidate), or run the source locally.

## Run the branch on the MacBook

If you want the source rather than a preview link, clone it into a separate folder. This keeps any existing project and main checkout untouched.

```sh
git clone --single-branch --branch feat/dexter-polish https://github.com/Giovanni-67/homicidal-tendencies-godot.git Dexter-Polish
cd Dexter-Polish
```

Open the cloned `project.godot` with Godot Project Manager, let the first resource import finish, and press **F5 (Run Project)**. For an already installed Godot application with the default bundle name, the terminal equivalent is:

```sh
/Applications/Godot.app/Contents/MacOS/Godot --path "$PWD"
```

Native gameplay on the Mac has not been independently validated. If the editor is unavailable, use the browser preview instead.

If you have a complete candidate web export on the Mac, keep its `index.html`, JavaScript, WebAssembly and PCK files together. From the containing project folder, serve the export with an existing Python 3 installation:

```sh
python3 -m http.server 8910 --bind 127.0.0.1 --directory exports/web
```

Open [http://127.0.0.1:8910/](http://127.0.0.1:8910/) in a desktop browser. Do not open `index.html` directly from Finder; the export needs HTTP to load its resources. Stop the local server with Control-C when finished.

## Run or export on Windows

From the repo root, use the standard Godot editor to import `project.godot` and press F5. Use the shared verification entry point with existing Python and Godot. It runs the native, UID and asset checks before optionally exporting Web if its matching template is already installed. Build-Web.ps1 remains a compatibility wrapper.

```powershell
python -B tools/verify_project.py release --godot 'C:\path\to\Godot_console.exe' --export-web
python -m http.server 8910 --bind 127.0.0.1 --directory exports/web
```

## Controls and saves

Click the game if mouse look does not respond. **WASD** move, mouse or arrow keys look (all four keyboard-look actions are remappable), **E** inspects, **C** crouches, **Z/X** peek, **V** switches camera, **J** opens notebook, **H** asks Harry for optional guidance, **Space** skips speech and **Esc** pauses/releases capture. Menus accept keyboard focus with Tab/Enter; settings allow rebinding, text size, sensitivity and audio levels. If the browser consumes Escape to release pointer lock, press Escape again to open Pause. On WebKit, the game waits for a real canvas click before attempting capture; keyboard look remains available without capture. Existing custom bindings are preserved, so migrated players may have different look keys; check the last keybindings page.

In Settings, **Graphics: toggle Auto / Low** is saved on this device. Auto retains the original quality and browser compatibility behavior; Low disables multisample anti-aliasing (4x to off on native and recognized Chromium/Gecko). WebKit and unknown web engines remain at off either way. Low may ease GPU load, with more jagged edges; it does not promise a particular frame rate or change the investigation.

For documents, use **Page Up / Page Down / Home / End** to scroll. At 150% text, the lab workspace's five tabs and footer remain keyboard- and mouse-accessible in the current candidate. To mute spoken dialogue but keep subtitles, set Dialogue to zero in Audio settings.

To erase the case deliberately, use **Start a fresh investigation** at the main menu, then **Start fresh case**; all six case progress records are replaced, including social and optional archive history. **Keep current case** cancels. Settings and keybindings stay intact.

Progress and settings stay on the current browser/device; a new browser, private session, different preview URL or cleared site data may not contain previous progress. Do not clear storage just to test a newer version. If storage fails, the game reports session-only progress. Save/resume is part of the release test.

## Release checks

During development, use `python -B tools/verify_project.py targeted --plan` to see the selected checks, then run `targeted --godot PATH`. At a milestone use `python -B tools/verify_project.py release --godot PATH`; optionally add `--export-web --browser smoke` or `--browser campaign` to build a fresh local candidate and exercise the required route. Select a real Python executable if the Windows alias is unavailable. The entry point is used by CI, and never publishes. If using the optional per-clone pre-commit check, set GODOT and DEXTER_PYTHON if necessary, then `git config --local core.hooksPath .githooks`; do not overwrite existing unrelated hooks. The hook fails rather than silently testing mixed staged/unstaged source. Native tests use a new temporary Godot user-data root per verification run and fail before gameplay tests if the engine does not honor it. Windows isolation is verified; Linux/macOS overrides are intended but require their own validation. The temporary test root is cleaned after the run; export retains the existing environment to find approved templates.

Use the existing Playwright installation (or set `PLAYWRIGHT_MODULE_PATH` to that installation) rather than adding another dependency tree. For an already installed alternate browser revision, also set `PLAYWRIGHT_BROWSERS_PATH` to the corresponding existing browser directory; the module and browser revision must match. With a current export already generated:

```powershell
node tools/nonlinear-browser-playtest.cjs --serve-local
$env:BROWSER_ENGINE='chrome'
node tools/mac-browser-smoke.cjs
$env:BROWSER_ENGINE='webkit'
node tools/mac-browser-smoke.cjs
```

Use the full route on Windows for fresh-session campaign acceptance:

```powershell
node tools/nonlinear-browser-playtest.cjs --full-campaign
```

The current Windows nonlinear harness expects installed Chrome. Its checkpoint continuation flags require genuinely earned, local storage-state artifacts and the corresponding original loopback port (not seeded progress). Use `--resume-fresh-reset`, or `--resume-forensics` with `--forensics-compact` or `--forensics-aftermath-only` for the relevant separate checks. See the guard conditions at the start of the harness; never point destructive reset acceptance at your personal preview/profile.

On macOS, the compact smoke commands use shell environment variables, e.g. `BROWSER_ENGINE=chrome node tools/mac-browser-smoke.cjs`. They test a 1280×800 desktop viewport, 150% text, actual keyboard and mouse input, browser pointer-lock recovery, and evidence/settings reload. The local WebKit run is an engine check, **not** a real Safari-on-Mac acceptance test. No touch/mobile or low-end performance guarantee is implied. Tests create their own clean browser context and close it.

Before merging or deploying:

- Native rule, state/persistence, collision, cast, props, environment, UI, audio and mission tests pass.
- Fresh Missing Sample playthrough reaches a supported resolution. Mile Nine and both Second Signature endings have been completed/reloaded via actual-input paths and genuinely earned checkpoints; retain both branch replays as separate acceptance checks. Seeded visual checkpoints are not substitutes for actual playthroughs.
- Check the cast gallery at 150% text and compact 1280x800 (supporting group, longest name, portrait rotation and return); this browser route and native layout checks passed. Check optional lab completion, correction and aftermath reload without altering the main case; test the five workspace tabs at compact 1280x800 and 150% text. Confirm a cancelled fresh reset retains all six case records and a confirmed fresh reset clears all six, including field location/social-history sidecars, while preserving user preferences on reload. Tenth-candidate earned-checkpoint tests passed these checks.
- On the actual preview, check loading, pointer lock, camera movement, Escape/re-click, notebook, save/reload and readable text on a MacBook-size viewport. Confirm actual performance on the Mac rather than extrapolating from Windows headless results.
- Inspect the improved Metro, lab, apartment, wetland, cast and menus visually. Keep the existing live deployment unchanged until the candidate is accepted.

See [ROADMAP.md](ROADMAP.md) for the original five-phase plan, [POLISH-DEC23.md](POLISH-DEC23.md) and [VERIFICATION.md](VERIFICATION.md) for recorded work and test results. The goal remains a convincing, coherent first slice rather than inflated completion percentages; actor facial likenesses and exact set reproduction are still approximate.
