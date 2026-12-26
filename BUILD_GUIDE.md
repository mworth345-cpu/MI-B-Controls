# Mine-imator MCP fork — Windows build guide (for humans)

This is the official Mine-imator source (MIT licence) with a small MCP
bridge added, so AI tools can drive the live editor: open/save projects,
read the scene, set keyframes, create cameras/lights/folders, import
models, screenshot the viewport. The bridge is **off by default**
(Settings → Program → "MCP bridge").

If you use ChatGPT Codex or a similar agent, just point it at this folder
— `AGENTS.md` has the full instructions written for it. This page is the
same thing for a human.

## What you need

- Visual Studio 2022 or 2026, workload **"Desktop development with C++"**,
  plus the **"Git for Windows"** individual component.
- Strawberry Perl — https://strawberryperl.com/
- Disk space and patience: the first setup builds Qt from source
  (often 1–3 hours, tens of GB). After that, rebuilds are quick.
- Short paths: put this folder at e.g. `C:\Dev\Mine-imator` and use
  `C:\Dev` for libraries. Long paths can break the Qt build.

## Build

PowerShell:

```powershell
powershell -Command "Set-ExecutionPolicy RemoteSigned -Scope CurrentUser -Force"
setx DEV_DIR "C:\Dev" /M          # run as Administrator, or set per-session:
$env:DEV_DIR = "C:\Dev"
mkdir C:\Dev -ErrorAction SilentlyContinue

cd C:\Dev\Mine-imator
.\Setup.ps1                      # external libs + Qt (the long one, once)
.\Setup.ps1 Release              # builds install\Mine-imator\Mine-imator.exe
```

Run `install\Mine-imator\Mine-imator.exe` (keep the whole
`install\Mine-imator\` folder together — `Data\` etc. must stay beside it).

## Turn on the bridge + quick test

1. In the app: Settings → Program → **MCP bridge** ON.
2. The app creates `install\Mine-imator\Data\mcp_bridge\`.
3. With Python 3 installed:

```powershell
python mcp-tools\bridge_client.py install\Mine-imator\Data\mcp_bridge "{\"type\":\"ping\"}"
```

You should get `{"ok": true, "message": "pong", ...}`. More test commands
are in `AGENTS.md` under "Smoke test".

Safety: anything that can write to the bridge folder can open/save/edit
projects. Leave the bridge OFF when you're not using it.

## What was tested where

- Linux (Ubuntu, headless): built and ran; 21/21 bridge tests passed
  (ping, open/save/reload, scene info, import model, create
  camera/light/folder, screenshots, set keyframe + undoable history,
  error cases, bridge-off-by-default).
- Windows: **not yet compiled** — that's this build. The changes are
  almost entirely platform-independent GML; the only C++ changes are
  Linux-only and inert on Windows. This is the official base only —
  HCl/Vexel extras are not included.

If the build fails, send back: which step, the first real error lines,
your Visual Studio version, and anything you changed. Full change list:
`CHANGES_MCP.md`.
