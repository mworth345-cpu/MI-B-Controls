# AGENTS.md — Mine-imator MCP fork (Windows build)

You are an AI coding agent (Codex or similar) helping compile this fork of
Mine-imator on Windows. This file tells you exactly what it is, how to build
it, how to smoke-test it, and how to report problems. Follow it end to end.
Do not improvise a different build system.

## What this is

- Official Mine-imator source (github.com/stuffbydavid/Mine-imator, MIT
  licence, HEAD `eda12dd`, app reports version 2.0.2) plus a small,
  additive **MCP bridge**: a file-based command channel inside the app so
  AI tools (MCP clients) can drive the live editor — open/save projects,
  read the scene, set keyframes, create cameras/lights/folders, import
  models, take viewport screenshots.
- The bridge is **OFF by default**. Nothing changes for normal use until
  the user enables Settings → MI B-Controls → Bridge → "MCP bridge".
- Full change list: `CHANGES_MCP.md` in this folder. Human guide:
  `BUILD_GUIDE.md`.

## What was changed vs official Mine-imator

New GML scripts (in `GmProject/scripts/`):
- `app_update_mcp_bridge/` — watcher + command dispatch + handlers.
  Polls `<user directory>/mcp_bridge/` about once a second when enabled.
  Client writes `command_<id>.json`, app answers `result_<id>.json` and
  deletes the command. Protocol: request `{"id","type",...}`, response
  `{"id","ok","message","data"?}`. Transport-independent JSON (a future
  socket version reuses the same shapes).
- `action_setting_mcp_bridge/` — the settings toggle setter.
- `action_mcp_set_keyframe/` — undoable history action for keyframe edits.
- `action_mcp_create_object/` — undoable history action for object creation.

Edited GML (one or two lines each): `app_startup`, `app_event_step`
(bridge hook), `settings_startup`/`settings_save`/`settings_load`
(`setting_mcp_bridge`, default false, saved as `"mcp_bridge"` in the
`"program"` settings object), `tab_settings_mibcontrols` (Bridge group on the
MI B-Controls settings tab), `english.milanguage` (labels), `Mine-imator.yyp`
(script registrations).

Bridge commands: `ping`, `get_scene_info`, `screenshot`, `import_model`,
`open_project`, `reload_project`, `save_project`, `set_keyframe`
(numeric/bool values only, merged into existing keyframe, undoable),
`create_object` (camera/spotlight/pointlight/folder/background/audio/path/
character/special_block/bodypart/block/item/cube/cone/cylinder/sphere/
surface/text/particle_spawner/scenery/model, undoable; character takes
optional `"model"`, default `"human"` = Steve, result includes body-part
`parts` save_ids; scenery/model take `"path"`),
`get/set_environment`, `get/set_render`, `get/set_project`,
`get/set_preferences`, `get/set_export`, `new_project`,
`delete/duplicate/select_timeline`, `set_timeline_property`,
`get_timeline_properties`, `get/delete/move_keyframe`.
set_keyframe accepts number/bool/color("#RRGGBB")/string/texture(path)/
object(save_id) values.
Safety guards: open/reload refuse to discard unsaved changes unless
`"force": true`; save-as is not supported (save in place only); importing
a model whose filename is already in the project is refused (upstream
would pop a modal replace dialog and hang the client).

C++ changes (Linux build only, inert on Windows):
- `CppProject/CMakeLists.txt`: opt-in `MI_SYSTEM_QT` option (default OFF;
  upstream static-Qt path untouched) + versioned-clang fallback on Linux.
- `CppProject/QtZlibStubs.cpp`: empty translation unit unless Linux +
  MI_SYSTEM_QT. Ignore both on Windows; do not remove them.

No other files were changed. `CppProject/Generated/` is NOT in this zip —
CppGen regenerates it during the build. Never hand-edit Generated files;
edit GML in `GmProject/scripts/` instead.

## Verified vs untested — read this first

Verified on Linux (Ubuntu 24.04, system Qt 5.15.13, headless Xvfb +
llvmpipe, 2026-12-25):
- Vanilla official tree builds and runs; bridge build builds and runs.
- 21/21 end-to-end bridge tests passed against the running app: ping,
  open_project, get_scene_info (51-timeline project), import_model
  (new + duplicate-refused), create_object ×4, screenshot main + second
  view (real viewport PNGs), set_keyframe create/merge/clamp/rejects,
  open refused with unsaved changes, save_project (file contents verified
  on disk), reload_project, unknown command, malformed JSON.
- Bridge OFF by default verified (command files untouched when off).

Untested on Windows (your job to verify):
- The Windows compile itself (Visual Studio + Setup.ps1 Qt build). The
  GML is platform-independent and CppGen is the same, so it should build
  like upstream — but nobody has run it yet.
- Bridge folder location on Windows (expected: `<install folder>\Data\mcp_bridge\`),
  the Settings toggle UI, and screenshot/save behaviour in the real GUI.
- Anything involving HCl/Vexel features — this is the official base only,
  those closed extras are not included.

## Windows build steps (official route)

Prerequisites:
1. Visual Studio 2022 or 2026 with workload **"Desktop development with
   C++"** and individual component **"Git for Windows"**.
2. Strawberry Perl (https://strawberryperl.com/).
3. A short path for third-party libraries, e.g. `C:\Dev`. Qt builds can
   hit command-length issues with long paths — keep `DEV_DIR` and the
   repo path short. Put this unzipped folder at e.g. `C:\Dev\Mine-imator`.

Steps (PowerShell):
```powershell
# One-time: allow local scripts
powershell -Command "Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force"

# Set DEV_DIR (run as Administrator for /M, or set it per-session)
setx DEV_DIR "C:\Dev" /M
mkdir C:\Dev -ErrorAction SilentlyContinue
$env:DEV_DIR = "C:\Dev"

cd C:\Dev\Mine-imator

# 1) Set up external libraries and build Qt 5.15.19 (LONG: often 1-3 hours,
#    tens of GB. Let it finish; do not interrupt.)
.\Setup.ps1

# 2) Release build into install\
.\Setup.ps1 Release
```

Expected output: `install\Mine-imator\Mine-imator.exe` plus `Data\`,
`Particles\`, `Schematics\`, `Skins\` folders beside it. That whole
`install\Mine-imator\` folder is the runnable app — keep it together.

Optional debug route instead of step 2: `.\Setup.ps1 VisualStudio`
generates and opens the solution; build/run in Debug or RelWithDebInfo.
GML changes are auto-converted by CppGen during compilation.

Notes:
- `Setup.ps1` with no arguments builds Qt; that is the slow part and only
  needed once per DEV_DIR. Re-running `.\Setup.ps1 Release` after a GML
  change is comparatively quick.
- Do not pass `-DMI_SYSTEM_QT=ON` on Windows; that option is Linux-only.
- If Qt build fails, capture the first real error (not the cascade) and
  report it (format below) instead of randomly changing flags.

## Enable the MCP bridge

1. Run `install\Mine-imator\Mine-imator.exe`.
2. Settings → MI B-Controls → Bridge → turn on **"MCP bridge"**.
   The app creates the bridge folder on first poll:
   expected `install\Mine-imator\Data\mcp_bridge\`.
   If it is not there, check the app log / user directory — on Windows
   the user directory is the install `Data\` folder.
3. Security: anything that can write to that folder can open, save and
   edit projects. Leave it OFF when not using MCP tools. There is no
   token in this version; folder write access is the authority.

## Smoke test

A test client is included: `mcp-tools\bridge_client.py` (Python 3, stdlib
only). With the app running and bridge ON:

```powershell
cd C:\Dev\Mine-imator
python mcp-tools\bridge_client.py install\Mine-imator\Data\mcp_bridge "{\"type\":\"ping\"}"
# expect: {"ok": true, "message": "pong", "data": {"version": "2.0.2", ...}}

python mcp-tools\bridge_client.py install\Mine-imator\Data\mcp_bridge "{\"type\":\"get_scene_info\"}"
# expect ok:true and a timelines array

python mcp-tools\bridge_client.py install\Mine-imator\Data\mcp_bridge "{\"type\":\"create_object\",\"object_type\":\"camera\",\"name\":\"TestCam\"}"
# expect ok:true with a save_id; a camera appears in the timeline

python mcp-tools\bridge_client.py install\Mine-imator\Data\mcp_bridge "{\"type\":\"screenshot\",\"path\":\"C:/Dev/shot.png\",\"view\":\"main\"}"
# expect ok:true and C:\Dev\shot.png exists (viewport image)
```

(PowerShell quoting varies; writing the JSON to a file or using single
quotes around it also works. Paths inside JSON: forward slashes are safest.)

More commands to try: `open_project` with a real `.miproject` path,
`set_keyframe` with a `timeline_id` from `get_scene_info`
(e.g. `{"type":"set_keyframe","timeline_id":"<save_id>","frame":24,"values":{"POS_X":5}}`),
then `save_project`. Undo (Ctrl+Z) should undo MCP keyframe/object edits.

## Reporting back

Report, in this order:
1. Build result: success/failure, Visual Studio version, how long
   `Setup.ps1` (Qt) and `Setup.ps1 Release` took, exe size.
2. If failure: the exact first error lines + which step, and anything you
   changed to get past it (diff summary). Do not silently change build
   flags or delete code to make it compile — flag it instead.
3. Smoke test: which commands above returned ok:true, the actual bridge
   folder path on this machine, screenshot file size.
4. Any GUI oddities: missing Settings toggle, label text wrong, dialogs
   appearing during commands, crashes (with the app log tail).

## Alternative: GitHub Actions Windows build (no Windows PC needed)

`.github/workflows/build-windows.yml` builds the Windows `.exe` on a
GitHub-hosted `windows-2022` runner. To use it:

1. Create a GitHub repo whose **root is this folder's contents**
   (`Setup.ps1`, `CppProject/`, `GmProject/`, `.github/`, ... at top level —
   not a `Mine-imator-MCP/` folder inside the repo).
2. Push to `main`, or run the workflow manually: repo → Actions →
   "Build Windows" → Run workflow.
3. First run builds Qt 5.15.19 from source and can take a long time
   (job timeout is 350 minutes); the Qt result is cached, so later runs
   skip straight to compiling Mine-imator.
4. Download the `Mine-imator-MCP-Windows` artifact from the finished run;
   it contains `Mine-imator-MCP-Windows.zip` with the install folder
   (`Mine-imator.exe` + Data). Unzip anywhere and run the exe.
5. Enable the bridge in the app: Settings → MI B-Controls → Bridge → "MCP bridge"
   (off by default), then smoke-test as above.

Notes: a public repo gets free Actions minutes; a private repo has a
monthly minute limit and Windows minutes bill at 2x. The first run may
fail on a setup detail — read the failed step's log, fix, re-run; the Qt
cache survives if the Qt step itself succeeded. Do not remove the cache
steps or the cache-hit skip: `Setup.ps1` prompts interactively when the
Qt directory already exists, which hangs CI.
