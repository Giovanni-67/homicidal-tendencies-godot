#!/usr/bin/env python3
"""Risk-based verification, using only existing tools and no network/publishing."""
import argparse
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
TESTS = (
    "test_rules", "test_persistence", "test_checkpoint_integrity", "test_cast",
    "test_environment", "test_props", "test_lineup", "test_collision",
    "test_stealth", "test_wetland", "test_batching", "test_story", "test_reactive",
    "test_layout", "test_forensics", "test_audio", "test_polish_controls",
    "test_ui_polish", "test_audio_polish", "test_lab_set", "test_mission_status",
    "test_finale_state", "test_finale_flow", "test_finale_scenery", "test_finale_host", "test_courtroom_scenery", "test_calibration", "test_someone_knows", "test_after_hours", "test_dialogue_composition", "test_high_detail_pack", "test_v9_review_presentation", "test_responsive_viewport", "test_cast_presence",
)
ASSETS = (
    "verify_assets.py", "verify_prop_assets.py", "verify_cast_assets.py",
    "verify_wetland_assets.py", "verify_marsh_foliage.py", "verify_polish_assets.py", "verify_interior_assets.py",
    "verify_forensic_assets.py", "verify_audio_assets.py", "build_dialogue.py",
)
GROUPS = {
    "cast": {"test_cast", "test_lineup", "test_reactive", "test_ui_polish", "test_dialogue_composition", "test_cast_presence"},
    "audio": {"test_audio", "test_audio_polish", "test_ui_polish", "test_finale_host", "test_dialogue_composition"},
    "room": {"test_environment", "test_props", "test_collision", "test_batching",
             "test_layout", "test_lab_set", "test_finale_host", "test_v9_review_presentation"},
    "field": {"test_wetland", "test_collision", "test_environment", "test_mission_status", "test_high_detail_pack", "test_v9_review_presentation"},
    "lab": {"test_forensics", "test_ui_polish", "test_mission_status", "test_checkpoint_integrity", "test_calibration"},
    "state": {"test_rules", "test_checkpoint_integrity", "test_persistence",
              "test_story", "test_reactive", "test_mission_status", "test_forensics", "test_calibration", "test_someone_knows", "test_after_hours",
              "test_finale_state", "test_finale_flow", "test_finale_host", "test_dialogue_composition"},
    "controls": {"test_rules", "test_persistence", "test_checkpoint_integrity",
                 "test_polish_controls", "test_ui_polish", "test_collision", "test_finale_host", "test_dialogue_composition", "test_high_detail_pack", "test_v9_review_presentation"},
    "finale": {"test_finale_state", "test_finale_flow", "test_finale_scenery", "test_finale_host", "test_courtroom_scenery", "test_calibration", "test_someone_knows", "test_after_hours",
               "test_story", "test_checkpoint_integrity", "test_mission_status", "test_ui_polish", "test_v9_review_presentation"},
}
# Explicit mappings are conservative. New, central or unknown code receives
# the entire native suite, not an accidental no-test result.
SCRIPT_GROUPS = {
    "cast_actor.gd": "cast", "cast_lineup.gd": "cast", "cast_library.gd": "cast",
    "audio_director.gd": "audio", "voice_lines.gd": "audio",
    "room_kit.gd": "room", "office.gd": "room", "apartment.gd": "room",
    "wetland.gd": "field", "wetland_state.gd": "state", "high_detail_pack.gd": "field",
    "forensic_workspace.gd": "lab", "forensic_state.gd": "state", "calibration_state.gd": "state", "calibration_flow.gd": "lab",
    "case_state.gd": "state", "story_state.gd": "state", "story_flow.gd": "state",
    "social_state.gd": "state", "relationship_state.gd": "state",
    "reactive_conversations.gd": "state", "checkpoint_io.gd": "state",
    "game_settings.gd": "controls", "player.gd": "controls",
    "finale_state.gd": "finale", "finale_flow.gd": "finale", "finale_scene.gd": "finale",
    "harbor_epilogue_scene.gd": "finale", "scenic_stage.gd": "finale", "courtroom_scene.gd": "finale",
}
GENERATED = (".godot/", "exports/", ".playtest/", ".stealth-playtest/",
             "art-source/cast/prepared-textures/", "art-source/cast/unused-prepared-textures/")
UNSAFE_ASSET_SUFFIXES = {".exe", ".msi", ".dll", ".so", ".dylib", ".bat", ".cmd",
                         ".ps1", ".sh", ".py", ".js", ".mjs", ".cjs", ".zip", ".rar",
                         ".7z", ".tar", ".apk", ".dmg", ".pkg"}
ERROR = re.compile(r"^(?:SCRIPT ERROR|SHADER ERROR|ERROR):|invalid UID|UID reference.*(?:invalid|not found)|failed to load.*dependenc|could not resolve.*uid", re.I)


def fail(message):
    raise SystemExit(message)


def git(*args):
    out = subprocess.run(["git", *args], cwd=ROOT, capture_output=True, check=False)
    if out.returncode:
        fail("Git check failed: " + out.stderr.decode(errors="replace").strip())
    return out.stdout.decode("utf-8", errors="strict")


def names(*args):
    return set(filter(None, git(*args).split("\0")))


def path_list(args):
    if args.paths:
        return set(args.paths)
    if args.staged:
        return names("diff", "--cached", "--name-only", "-z", "--no-renames")
    if args.base:
        return names("diff", "--name-only", "-z", "--no-renames", args.base, "HEAD")
    return names("diff", "--name-only", "-z", "--no-renames", "HEAD") | names(
        "ls-files", "--others", "--exclude-standard", "-z")


def guarded_paths(paths):
    for name in sorted(paths):
        p = PurePosixPath(name)
        if p.is_absolute() or ".." in p.parts or "\\" in name:
            fail(f"Unsafe changed path: {name}")
        if name.startswith(GENERATED) or p.suffix in {".tmp", ".log"}:
            fail(f"Generated output must not be committed: {name}")
        if name.startswith(("assets/", "art-source/")) and (p.suffix.lower() in UNSAFE_ASSET_SUFFIXES or (p.suffix.lower()==".gz" and not name.startswith("art-source/cast/inputs/"))):
            fail(f"Unreviewed executable/archive asset is forbidden: {name}")
        actual = ROOT / p
        if actual.is_symlink():
            fail(f"Changed symbolic link requires manual review: {name}")
        if actual.is_file() and actual.stat().st_size > 500_000_000:
            fail(f"Changed file exceeds the 500 MB compressed release budget: {name}")


def docs_only(name):
    p = PurePosixPath(name)
    return (name.startswith("docs/") or name in {"README.md", "AGENTS.md", ".gitignore"}
            or (name.startswith(".agents/skills/") and (p.suffix in {".md", ".yaml", ".yml"} or p.name.lower().startswith("license"))))

def select(paths, release):
    tests, assets, nodes = set(), set(), set()
    if release:
        return set(TESTS), set(ASSETS), {p.relative_to(ROOT).as_posix() for p in (ROOT / "tools").glob("*.cjs")}
    for name in sorted(paths):
        p = PurePosixPath(name)
        if docs_only(name):
            continue
        if name.startswith("tests/") and p.suffix == ".gd" and p.stem in TESTS:
            tests.add(p.stem)
        elif name.startswith("scripts/"):
            group = SCRIPT_GROUPS.get(p.name)
            tests.update(GROUPS[group] if group else TESTS)
        elif name.startswith(("assets/", "art-source/", "data/")):
            # The complete offline provenance/hash checks are cheap and
            # avoid overlooking shared manifests or authoring dependencies.
            assets.update(ASSETS)
            if name.startswith(("assets/cast/", "art-source/cast/")):
                tests.update(GROUPS["cast"])
            elif name.startswith("assets/audio/"):
                tests.update(GROUPS["audio"])
            elif name.startswith("assets/wetland/"):
                tests.update(GROUPS["field"])
            elif name.startswith("assets/forensics/"):
                tests.update(GROUPS["lab"])
            elif name.startswith(("assets/props/", "assets/materials/")):
                tests.update(GROUPS["room"])
            else:
                tests.update(TESTS)
        elif name.startswith("tools/") and p.suffix == ".cjs":
            if (ROOT / p).is_file():
                nodes.add(name)
        else:
            tests.update(TESTS)
            assets.update(ASSETS)
    if "test_persistence" in tests:
        tests.add("test_rules")  # prerequisite that creates test-controls.cfg
    return tests, assets, nodes


def run(command, strict=False, env=None):
    print("+", " ".join(map(str, command)), flush=True)
    proc = subprocess.Popen([str(a) for a in command], cwd=ROOT, env=env,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, errors="replace")
    bad = False
    for line in proc.stdout:
        # Import emits hundreds of ANSI progress frames. Keep substantive logs
        # and all errors, but avoid inflating every test transcript.
        clean = re.sub(r"\x1b\[[0-9;]*m", "", line)
        bad |= bool(strict and ERROR.search(clean))
        if not (strict and re.match(r"^\s*\[\s*(?:\d+%|DONE)\s*\]", clean)):
            if clean.strip() or not strict: print(clean, end="", flush=True)
    if proc.wait() or bad:
        fail("Verification failed; inspect the first relevant diagnostic above.")


def verify_export_exclusions():
    """Generated exports and private playtest artifacts never belong in a game pack."""
    config = (ROOT / "export_presets.cfg").read_text(encoding="utf-8")
    match = re.search(r'(?m)^exclude_filter="([^"]*)"', config)
    if not match or not {"exports/*", ".playtest/*"}.issubset(set(match.group(1).split(","))):
        fail("The Web export must exclude old exports and private playtest artifacts.")
    print("EXPORT EXCLUSIONS: PASS")

def static_inventory():
    # Measure selected source/runtime files without duplicating assets or
    # traversing unrelated projects. Existing specialized verifiers enforce
    # their tighter cast/texture/source-manifest bounds.
    size = 0
    for folder in ("assets", "art-source", "data", "scripts", "scenes"):
        for path in (ROOT / folder).rglob("*"):
            if path.is_file():
                size += path.stat().st_size
    if size > 50_000_000_000:
        fail(f"Selected project source exceeds 50 GB: {size}")
    print(f"Selected source/runtime inventory: {size:,} bytes")


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("mode", choices=("targeted", "release"))
    ap.add_argument("--godot", default=os.environ.get("GODOT"))
    source = ap.add_mutually_exclusive_group()
    source.add_argument("--staged", action="store_true", help="only staged path selection; reject mixed relevant unstaged edits")
    source.add_argument("--base", help="compare BASE with HEAD")
    source.add_argument("--paths", nargs="+", help="explicit repository-relative paths (including deleted names)")
    ap.add_argument("--plan", action="store_true", help="show deterministic selection without executing checks")
    ap.add_argument("--export-web", action="store_true", help="export one candidate only after verification")
    ap.add_argument("--browser", choices=("smoke", "campaign"), action="append", default=[],
                    help="run existing local acceptance harness after a fresh export; no hosting")
    args = ap.parse_args()
    if args.browser and not args.export_web:
        ap.error("browser acceptance requires --export-web, so results cannot come from a stale export")
    if args.mode == "release" and (args.staged or args.base or args.paths):
        ap.error("release mode already selects every existing native and asset check")
    release = args.mode == "release"
    if release:
        # CI checks every tracked path, including generated/unsafe additions;
        # a source-only download can still run the existing offline/native gates.
        paths = (names("ls-files", "-z") | names("ls-files", "--others", "--exclude-standard", "-z")) if (ROOT / ".git").exists() else {
            f.relative_to(ROOT).as_posix() for folder in ("assets", "art-source", "data", "scripts", "scenes")
            for f in (ROOT / folder).rglob("*") if f.is_file() and not f.relative_to(ROOT).as_posix().startswith(GENERATED)}
    else:
        paths = path_list(args)
    guarded_paths(paths)
    tests, assets, nodes = select(paths, release)
    if args.export_web:
        # An actual release export is never based on a narrow test selection.
        tests, assets = set(TESTS), set(ASSETS)
    if args.staged:
        unstaged = names("diff", "--name-only", "-z", "--no-renames") | names("ls-files", "--others", "--exclude-standard", "-z")
        # Native/static checks read the working tree, not the staged blob.
        # Do not pretend mixed versions were verified.
        if unstaged & paths or ((tests or assets) and any(
            not docs_only(p) for p in unstaged)):
            fail("Relevant unstaged changes differ from the staged snapshot; stage or stash them before verifying.")
    print("Mode:", args.mode)
    print("Paths:", f"{len(paths)} repository paths" if release else (", ".join(sorted(paths)) or "(none)"))
    print("Native:", ", ".join(t for t in TESTS if t in tests) or "(none)")
    print("Offline:", ", ".join(a for a in ASSETS if a in assets) or "(none)")
    print("Node syntax:", ", ".join(sorted(nodes)) or "(none)")
    print("Resource UID check:", "yes" if tests else "not needed")
    print("Export / browser:", args.export_web, ", ".join(args.browser) or "(none)")
    if args.plan:
        return
    if args.staged:
        run(["git", "diff", "--cached", "--check"])
    elif not release and not args.paths and not args.base:
        run(["git", "diff", "HEAD", "--check"])
    if release or args.export_web or "export_presets.cfg" in paths:
        verify_export_exclusions()
    if assets:
        static_inventory()
        for script in ASSETS:
            if script in assets:
                run([sys.executable, "-E", "-B", "tools/" + script])
    for script in sorted(nodes):
        run(["node", "--check", script])
    if tests:
        gd = args.godot or shutil.which("godot4") or shutil.which("godot")
        if not gd:
            fail("Godot is required for selected native tests. Set GODOT or pass --godot; never report an unrun check as passed.")
        gd = str(Path(gd).resolve()) if Path(gd).is_file() else gd
        prefix = [gd, "--headless", "--path", str(ROOT)]
        # Godot's custom user:// directory is shared across checkouts by
        # default. Give this run a new data root; the UID gate verifies the
        # engine actually honored it before any native gameplay test.
        with tempfile.TemporaryDirectory(prefix="dexter-native-verify-") as scratch:
            scratch = str(Path(scratch).resolve())
            test_env = dict(os.environ, DEXTER_VERIFY_USER_DATA_ROOT=scratch)
            if os.name == "nt":
                test_env["APPDATA"] = scratch
            else:
                test_env["XDG_DATA_HOME"] = scratch
                test_env["XDG_CONFIG_HOME"] = scratch
                if sys.platform == "darwin":
                    test_env["HOME"] = scratch
            run(prefix + ["--editor", "--import"], strict=True, env=test_env)
            run(prefix + ["--script", "res://tools/verify_resource_uids.gd"], strict=True, env=test_env)
            for test in TESTS:
                if test in tests:
                    run(prefix + ["--script", f"res://tests/{test}.gd"], strict=True, env=test_env)
        # Export uses the original environment so existing official engine
        # templates remain discoverable; it does not run gameplay.
        if args.export_web:
            (ROOT / "exports/web").mkdir(parents=True, exist_ok=True)
            run(prefix + ["--export-release", "Web"], strict=True)
            for file in ("index.html", "index.wasm", "index.pck"):
                if not (ROOT / "exports/web" / file).is_file():
                    fail(f"Export missing {file}")
            total = sum(f.stat().st_size for f in (ROOT / "exports/web").iterdir() if f.is_file())
            if total > 500_000_000:
                fail(f"Browser candidate raw exceeds the conservative 500 MB cap (compressed release target remains 500 MB): {total}")
            print(f"Browser candidate raw: {total:,} bytes")
    for route in dict.fromkeys(args.browser):
        # Acceptance must drive this very export in an isolated new browser
        # context, not an inherited hosted URL, stale export or user save.
        env = dict(os.environ, BROWSER_ENGINE="chrome",
                   TEST_WEB_ROOT=str(ROOT / "exports/web"))
        for key in ("TEST_URL", "TEST_PROFILE", "TEST_STORAGE_STATE", "TEST_PORT"):
            env.pop(key, None)
        if route == "smoke":
            run(["node", "tools/mac-browser-smoke.cjs"], env=env)
            run(["node", "tools/keyboard-focus-browser-route.cjs"], env=env)
        else:
            run(["node", "tools/nonlinear-browser-playtest.cjs", "--full-campaign"], env=env)
    print("VERIFICATION PASS (selected checks only; no deployment)")


if __name__ == "__main__":
    main()
