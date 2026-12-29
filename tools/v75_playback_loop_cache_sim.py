#!/usr/bin/env python3
"""v75: constraints cached for playback, loop cache (Brooks
approved both optimisations 2026-12-29). First loop evaluates
live and stores final pose per snapped frame; later loops
restore and skip tl_update_matrix. Any edit clears. Only
playing+snap+editor+constrained scenes; export excluded."""
import pathlib
ROOT=pathlib.Path(__file__).resolve().parent.parent; G=ROOT/"GmProject"/"scripts"
fails=[]
def chk(n,c):
 print(("PASS " if c else "FAIL ")+n)
 if not c: fails.append(n)
class Cache:
 def __init__(self,amount=10):
  self.map={};self.order=[];self.amount=amount;self.hits=0;self.misses=0;self.evict=0
  self.cap=max(60,min(1200,60000//amount))
 def play(self,frame,pose,eligible=True):
  if not eligible: return ("live",pose)
  if frame in self.map: self.hits+=1; return ("hit",self.map[frame])
  self.misses+=1
  while len(self.order)>=self.cap:
   del self.map[self.order.pop(0)]; self.evict+=1
  self.order.append(frame); self.map[frame]=pose
  return ("live",pose)
 def edit(self): self.map={};self.order=[]
c=Cache()
poses={f:f"pose{f}" for f in range(24)}
for loop in range(3):
 for f in range(24):
  kind,pose=c.play(f,poses[f]); assert pose==poses[f]
chk("loop1 live, loops2-3 all hit",c.misses==24 and c.hits==48)
c.edit(); kind,_=c.play(0,poses[0]); chk("edit clears, next play live",kind=="live" and c.misses==25)
kind,_=c.play(0,"x",eligible=False); chk("ineligible never hits/stores",kind=="live")
big=Cache(amount=2000)  # cap floor 60
for f in range(200): big.play(f,f)
chk("memory cap evicts oldest",len(big.map)==60 and big.evict==140 and 199 in big.map and 0 not in big.map)
chk("cap formula 200tl=300, 10tl=1200",Cache(200).cap==300 and Cache(10).cap==1200)
anim=(G/"app_update_animate/app_update_animate.gml").read_text()
chk("eligible gates",all(x in anim for x in ["timeline_playing","setting_timeline_frame_snap","export_movie","copy_constrained_list","cam_goalzoom"]))
chk("restore skips matrix","!playback_cache_hit" in anim and "playback_cache_restore(timeline_marker)" in anim)
chk("store after live eval","playback_cache_store(timeline_marker)" in anim)
chk("bend shape refreshed","tl_update_model_shape_bend()" in anim)
chk("arrays copied not shared",anim.count("playback_cache_copy_array")>=20)
mat=(G/"tl_update_matrix/tl_update_matrix.gml").read_text()
chk("edit clears cache","ds_map_destroy(app.playback_cache_map)" in mat)
chk("brace balance animate",anim.count("{")==anim.count("}"))
print("ALL PASS" if not fails else f"FAILURES {fails}")
raise SystemExit(1 if fails else 0)
