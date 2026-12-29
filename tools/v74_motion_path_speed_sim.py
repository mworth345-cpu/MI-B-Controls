#!/usr/bin/env python3
"""v74: motion path speed stages 1-2 (Brooks approved both
motion path optimisation and constraints cache 2026-12-29).
Stage 1 counters; stage 2 signature relevant-collection+hash
and tag/keyed scan only rerun after an edit revision bump,
selection/length/settings change. Scrub/play reuse cache.
Simulates the key logic + source checks."""
import pathlib, random
ROOT=pathlib.Path(__file__).resolve().parent.parent; G=ROOT/"GmProject"/"scripts"
fails=[]
def chk(n,c):
 print(("PASS " if c else "FAIL ")+n)
 if not c: fails.append(n)
class MP:
 def __init__(self): self.rev=0;self.key="";self.sig="";self.tag_rev=-1;self.rebuilds=0;self.checks=0;self.resamples=0;self.tag_scans=0
 def edit(self): self.rev+=1
 def frame(self,tl,length,settings,newsig):
  self.checks+=1; key=f"{tl}|{length}|{settings}|{self.rev}"
  if key==self.key and self.sig!="": sig=self.sig
  else:
   self.rebuilds+=1; sig=newsig; self.key=key
  if sig!=self.sig: self.resamples+=1; self.sig=sig
  if self.tag_rev!=self.rev: self.tag_scans+=1; self.tag_rev=self.rev
m=MP()
for i in range(120): m.frame("arm",240,"s","sig1")  # scrub/play, no edits
chk("120 scrub frames: 1 sig rebuild",m.rebuilds==1)
chk("120 scrub frames: 1 resample",m.resamples==1)
chk("120 scrub frames: 1 tag scan",m.tag_scans==1)
m.edit(); m.frame("arm",240,"s","sig2")
chk("edit rebuilds+resamples once",m.rebuilds==2 and m.resamples==2 and m.tag_scans==2)
for i in range(60): m.frame("arm",240,"s","sig2")
chk("post-edit scrub reuses",m.rebuilds==2 and m.resamples==2)
m.frame("leg",240,"s","sig3"); chk("selection change rebuilds",m.rebuilds==3)
m.frame("leg",300,"s","sig4"); chk("length change rebuilds",m.rebuilds==4)
m.frame("leg",300,"s2","sig5"); chk("settings change rebuilds",m.rebuilds==5)
# random edit/scrub: rebuilds == distinct keys seen in order, never stale sig
random.seed(74); m2=MP(); rev=0; last=None; expect=0
for i in range(2000):
 if random.random()<0.05: m2.edit(); rev+=1
 tl=random.choice(["a","b"]); key=(tl,rev)
 if key!=last: expect+=1; last=key
 m2.frame(tl,100,"s",f"sig-{tl}-{rev}")
 assert m2.sig==f"sig-{tl}-{rev}", "stale signature served"
chk("random: never stale, rebuilds only on key change",m2.rebuilds==expect)
view=(G/"view_update_surface/view_update_surface.gml").read_text()
chk("counters present",all(x in view for x in ["motion_path_perf_sig_checks","motion_path_perf_sig_rebuilds","motion_path_perf_resamples","motion_path_perf_sample_ms"]))
chk("sig key includes revision","scene_edit_revision" in view and "motion_path_sig_key" in view)
chk("tag scan gated by revision","motion_path_tag_revision != scene_edit_revision" in view)
for f in ["history_set/history_set.gml","tl_value_set/tl_value_set.gml","tl_update_list/tl_update_list.gml","project_reset/project_reset.gml","tl_keyframes_remove/tl_keyframes_remove.gml"]:
 chk(f"invalidate in {f.split('/')[0]}","scene_edit_invalidate()" in (G/f).read_text())
chk("brace balance view",view.count("{")==view.count("}"))
print("ALL PASS" if not fails else f"FAILURES {fails}")
raise SystemExit(1 if fails else 0)
