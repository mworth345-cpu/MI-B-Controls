trans=["linear","instant","bezier"]+[f"ease{d}{k}" for k in ["quad","cubic","quart","quint","sine","expo","circ","elastic","back","bounce"] for d in ["in","out","inout"]]
def filt(f):
 if f=="other": return [t for t in trans if "ease" not in t]
 if f=="easein": return [t for t in trans if "easein" in t and "easeinout" not in t]
 if f=="easeout": return [t for t in trans if "easeout" in t]
 return [t for t in trans if "easeinout" in t]
assert filt("other")==["linear","instant","bezier"]
assert len(filt("easein"))==len(filt("easeout"))==len(filt("easeinout"))==10
for f in ["tab_timeline/tab_timeline","menu_transitions/menu_transitions"]:
 s=open(f"GmProject/scripts/{f}.gml").read(); assert s.count("{")==s.count("}"),f
assert 'interp_menu_filter = (gi = 2' in open("GmProject/scripts/tab_timeline/tab_timeline.gml").read()
print("ALL PASS")
