#!/usr/bin/env python3
"""Sim: Ctrl+Z undoes copy-constraint target selection (Brooks 2026-12-27).

Root cause: tl_update_values never refreshed copy-constraint values
from keyframes. Undo (tl_value_set history branch) restored the
keyframe's POS_TARGET etc, then called tl_update_values, which left
live value[] untouched -- target stayed set on screen. Same gap meant
scrubbing never switched target/axes/blend mid-animation.

Fix: tl_update_values_ease for every copy-constraint value under
TRANSFORM_POS (panel gate), like IK_TARGET under TRANSFORM_BEND.
"""
import pathlib, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond: fails.append(name)

# --- model: keyframe vs live value, with/without refresh ---
class TL:
    def __init__(self, refresh):
        self.kf = {"POS_TARGET": None, "COPY_POS_OFFSET_X": 0.0}
        self.live = dict(self.kf); self.refresh = refresh
    def set_target(self, target, off):  # tl_value_set writes kf + live
        self.kf.update(POS_TARGET=target, COPY_POS_OFFSET_X=off)
        self.live.update(POS_TARGET=target, COPY_POS_OFFSET_X=off)
    def undo(self):  # history restores kf, then tl_update_values
        self.kf.update(POS_TARGET=None, COPY_POS_OFFSET_X=0.0)
        if self.refresh: self.live = dict(self.kf)
    def redo(self):
        self.kf.update(POS_TARGET="Steve", COPY_POS_OFFSET_X=5.0)
        if self.refresh: self.live = dict(self.kf)

old = TL(refresh=False); old.set_target("Steve", 5.0); old.undo()
check("old: undo restores kf but live target stays (bug repro)",
      old.kf["POS_TARGET"] is None and old.live["POS_TARGET"] == "Steve")
new = TL(refresh=True); new.set_target("Steve", 5.0); new.undo()
check("new: one undo restores target+offset live",
      new.live == {"POS_TARGET": None, "COPY_POS_OFFSET_X": 0.0})
new.redo()
check("new: redo re-applies target+offset live",
      new.live == {"POS_TARGET": "Steve", "COPY_POS_OFFSET_X": 5.0})

# --- source checks ---
src = (ROOT/"GmProject/scripts/tl_update_values/tl_update_values.gml").read_text()
vals = ["POS_TARGET","COPY_POS_X","COPY_POS_Y","COPY_POS_Z","COPY_POS_CHILD","COPY_POS_ROTATE",
 "COPY_POS_BEND","COPY_POS_OFFSET_X","COPY_POS_OFFSET_Y","COPY_POS_OFFSET_Z",
 "COPY_POS_BLEND","ROT_TARGET","COPY_ROT_X","COPY_ROT_Y","COPY_ROT_Z",
 "COPY_ROT_BEND","COPY_ROT_OFFSET_X","COPY_ROT_OFFSET_Y","COPY_ROT_OFFSET_Z",
 "COPY_ROT_BLEND","SCALE_TARGET","COPY_SCALE_X","COPY_SCALE_Y","COPY_SCALE_Z",
 "COPY_SCALE_OFFSET_X","COPY_SCALE_OFFSET_Y","COPY_SCALE_OFFSET_Z",
 "COPY_SCALE_BLEND","BEND_TARGET","COPY_BEND_X","COPY_BEND_Y","COPY_BEND_Z",
 "COPY_BEND_OFFSET_X","COPY_BEND_OFFSET_Y","COPY_BEND_OFFSET_Z","COPY_BEND_BLEND"]
for v in vals:
    check(f"tl_update_values eases {v}", f"tl_update_values_ease(e_value.{v})" in src)
interp = (ROOT/"GmProject/scripts/tl_value_interpolate/tl_value_interpolate.gml").read_text()
for v in ["POS_TARGET","ROT_TARGET","SCALE_TARGET","BEND_TARGET"]:
    check(f"interpolate steps {v} (no numeric lerp of instance)", f"case e_value.{v}:" in interp)
# one undo entry: target+offsets inside single start/done in each action
for ch in ["pos","rot","scale","bend"]:
    a = (ROOT/f"GmProject/scripts/action_tl_frame_copy_{ch}_target/action_tl_frame_copy_{ch}_target.gml").read_text()
    check(f"{ch} target action single start/done",
          a.count("tl_value_set_start") == 1 and a.count("tl_value_set_done") == 1)
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
sys.exit(1 if fails else 0)
