#!/usr/bin/env python3
"""End-to-end bridge tests against a running app. Prints PASS/FAIL lines."""
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bridge_client import send

ROOT = os.path.expanduser("~/workspace/mineimator-mcp-build")
BRIDGE = os.path.join(ROOT, "test-home2/Mine-imator/mcp_bridge")
PROJ = os.path.join(ROOT, "test-project/Bouncing_Ball.miproject")
results = []


def check(name, cmd, expect_ok=True, timeout=30):
    try:
        r = send(BRIDGE, cmd, timeout)
    except Exception as e:
        results.append((name, False, f"exception {e}"))
        print(f"FAIL {name}: exception {e}")
        return None
    ok = bool(r.get("ok")) == expect_ok
    results.append((name, ok, r.get("message", "")))
    print(f"{'PASS' if ok else 'FAIL'} {name}: ok={r.get('ok')} {r.get('message','')}")
    return r


check("ping", {"type": "ping"})
check("open_project", {"type": "open_project", "path": PROJ})
r = check("get_scene_info", {"type": "get_scene_info", "keyframes": False})
ball = None
if r:
    tls = r["data"]["timelines"]
    print(f"     timelines={len(tls)} length={r['data']['timeline_length']}")
    ball = next(t["save_id"] for t in tls if t["name"] == "Ball")
check("import duplicate refused",
      {"type": "import_model", "path": os.path.join(ROOT, "test-project/Ball.mimodel")},
      expect_ok=False)
check("import_model new",
      {"type": "import_model", "path": os.path.join(ROOT, "test-project/Ball2.mimodel")})
cam = check("create camera",
            {"type": "create_object", "object_type": "camera", "name": "ShotCam"})
for t in ("spotlight", "pointlight", "folder"):
    check(f"create {t}", {"type": "create_object", "object_type": t, "name": f"MCP {t}"})
time.sleep(3)
check("screenshot main",
      {"type": "screenshot", "path": os.path.join(ROOT, "logs/shot-main.png"), "view": "main"})
check("screenshot second",
      {"type": "screenshot", "path": os.path.join(ROOT, "logs/shot-second.png"), "view": "second"})
if ball:
    check("set_keyframe create",
          {"type": "set_keyframe", "timeline_id": ball, "frame": 200,
           "values": {"POS_X": 5, "POS_Z": 2.5, "SCA_X": 0}})
    check("set_keyframe merge",
          {"type": "set_keyframe", "timeline_id": ball, "frame": 200,
           "values": {"ROT_Z": 45}})
    check("set_keyframe reject color",
          {"type": "set_keyframe", "timeline_id": ball, "frame": 201,
           "values": {"MIX_COLOR": 1}}, expect_ok=False)
    check("set_keyframe reject unknown timeline",
          {"type": "set_keyframe", "timeline_id": "NOPE", "frame": 1,
           "values": {"POS_X": 1}}, expect_ok=False)
check("open refused unsaved", {"type": "open_project", "path": PROJ}, expect_ok=False)
check("save_project", {"type": "save_project"})
check("reload_project", {"type": "reload_project", "path": PROJ})
check("unknown command", {"type": "bogus_command"}, expect_ok=False)

# Malformed command file: bad JSON, hostile id in filename
bad = os.path.join(BRIDGE, "command_badjson1.json")
with open(bad, "w") as f:
    f.write("{not json")
deadline = time.time() + 20
malformed_ok = False
while time.time() < deadline:
    rp = os.path.join(BRIDGE, "result_badjson1.json")
    if os.path.exists(rp):
        with open(rp) as f:
            r = json.load(f)
        malformed_ok = (r.get("ok") is False) and not os.path.exists(bad)
        os.unlink(rp)
        break
    time.sleep(0.3)
results.append(("malformed json", malformed_ok, ""))
print(f"{'PASS' if malformed_ok else 'FAIL'} malformed json")

# Verify saved project on disk
with open(PROJ) as f:
    d = json.load(f)
tls = d["timelines"]
names = [(t.get("type"), t.get("name")) for t in tls if "MCP" in (t.get("name") or "")]
ball_tl = next(t for t in tls if t.get("name") == "Ball" and t.get("type") == "model")
kf = ball_tl["keyframes"].get("200", {})
disk_ok = len(names) >= 3 and kf.get("POS_X") == 5 and kf.get("ROT_Z") == 45
results.append(("saved file contents", disk_ok, f"{names} kf200={kf}"))
print(f"{'PASS' if disk_ok else 'FAIL'} saved file contents: {names} kf200={kf}")

passed = sum(1 for _, ok, _ in results if ok)
print(f"\n{passed}/{len(results)} passed")
sys.exit(0 if passed == len(results) else 1)
