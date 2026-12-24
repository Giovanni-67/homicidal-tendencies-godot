# Dexter: polish playtest handoff

## Which version?

The work-in-progress branch is [feat/dexter-polish](https://github.com/Giovanni-67/homicidal-tendencies-godot/tree/feat/dexter-polish). It is separate from the GitHub Pages game on main. A private preview or local export tests that candidate; neither requires merging it. Do not mistake main's public game for the latest polish changes.

The project uses **Godot 4.7.2 standard (GDScript), Compatibility rendering** and a single-threaded WebGL 2 export. Use the matching official Godot version; C#, Unreal, a custom engine build and all-platform templates are not required. The Intel Mac needs a compatible x86-64 or universal macOS editor. No installation is required merely to open a previously built web preview.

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

From the repo root, use the standard Godot editor to import `project.godot` and press F5. The existing PowerShell build script imports, runs native suites and asset checks, and optionally exports Web if its matching template is already installed. It requires an existing Python installation.

```powershell
.\Build-Web.ps1 -Godot 'C:\path\to\Godot_console.exe' -ExportWeb
python -m http.server 8910 --bind 127.0.0.1 --directory exports/web
```

## Controls and saves

Click the game if mouse look does not respond. **WASD** move, mouse or arrow keys look (all four keyboard-look actions are remappable), **E** inspects, **C** crouches, **Z/X** peek, **V** switches camera, **J** opens notebook, **H** asks Harry for optional guidance, **Space** skips speech and **Esc** pauses/releases capture. Menus accept keyboard focus with Tab/Enter; settings allow rebinding, text size, sensitivity and audio levels. If the browser consumes Escape to release pointer lock, press Escape again to open Pause. On WebKit, the game waits for a real canvas click before attempting capture; keyboard look remains available without capture. Existing custom bindings are preserved, so migrated players may have different look keys; check the last keybindings page.

Progress and settings stay on the current browser/device; a new browser, private session, different preview URL or cleared site data may not contain previous progress. Do not clear storage just to test a newer version. If storage fails, the game reports session-only progress. Save/resume is part of the release test.

## Release checks

Use the existing Playwright installation (or set `PLAYWRIGHT_MODULE_PATH` to that installation) rather than adding another dependency tree. For an already installed alternate browser revision, also set `PLAYWRIGHT_BROWSERS_PATH` to the corresponding existing browser directory; the module and browser revision must match. With a current export already generated:

```powershell
node tools/nonlinear-browser-playtest.cjs --serve-local
$env:BROWSER_ENGINE='chrome'
node tools/mac-browser-smoke.cjs
$env:BROWSER_ENGINE='webkit'
node tools/mac-browser-smoke.cjs
```

On macOS, the compact smoke commands use shell environment variables, e.g. `BROWSER_ENGINE=chrome node tools/mac-browser-smoke.cjs`. They test a 1280×800 desktop viewport, 150% text, actual keyboard and mouse input, browser pointer-lock recovery, and evidence/settings reload. The local WebKit run is an engine check, **not** a real Safari-on-Mac acceptance test. No touch/mobile or low-end performance guarantee is implied. Tests create their own clean browser context and close it.

Before merging or deploying:

- Native rule, state/persistence, collision, cast, props, environment, UI, audio and mission tests pass.
- Fresh Missing Sample playthrough reaches a supported resolution; check relevant Mile Nine/Second Signature and apartment continuation routes separately. Seeded visual checkpoints are not substitutes for actual playthroughs.
- On the actual preview, check loading, pointer lock, camera movement, Escape/re-click, notebook, save/reload and readable text on a MacBook-size viewport. Confirm actual performance on the Mac rather than extrapolating from Windows headless results.
- Inspect the improved Metro, lab, apartment, wetland, cast and menus visually. Keep the existing live deployment unchanged until the candidate is accepted.

See [ROADMAP.md](ROADMAP.md) for the original five-phase plan, [POLISH-DEC23.md](POLISH-DEC23.md) and [VERIFICATION.md](VERIFICATION.md) for recorded work and test results. The goal remains a convincing, coherent first slice rather than inflated completion percentages; actor facial likenesses and exact set reproduction are still approximate.
