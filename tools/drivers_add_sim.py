#!/usr/bin/env python3
"""v24 Drivers add/remove sim: max 5, empty first, + adds, tabs only added."""
import pathlib
R = pathlib.Path(__file__).resolve().parent.parent
def read(s): return (R/s).read_text()
fails=[]
def check(name, cond):
    print(("PASS " if cond else "FAIL ")+name)
    if not cond: fails.append(name)

# Model: mask bits = added slots; + lowest free (max 5); remove clears bit
def shown(mask, targets):
    for i,t in enumerate(targets):
        if t is not None: mask |= 1<<i
    return mask & 31
def add(mask, targets):
    m=shown(mask,targets)
    for i in range(5):
        if not m>>i & 1: return m|(1<<i), i
    return m, -1
def remove(mask, targets, slot):
    targets=list(targets); targets[slot]=None
    return shown(mask,targets) & ~(1<<slot), targets
check("empty initially", shown(0,[None]*5)==0)
m,s=add(0,[None]*5); check("plus adds slot1", (m,s)==(1,0))
m,s=add(m,[None]*5); check("plus adds slot2", (m,s)==(3,1))
m,t=remove(m,["a","b",None,None,None],0); check("remove middle tab gone, other kept", m==2 and t[1]=="b")
m,s=add(m,t); check("plus reuses lowest free", (m,s)==(3,0))
check("max 5", add(31,["a"]*5)==(31,-1))
check("legacy targets derive mask", shown(0,[None,None,"x",None,None])==4)
check("tabs renumber added only", [n+1 for n,i in enumerate(i for i in range(5) if 0b10101>>i&1)]==[1,2,3])

tab=read("GmProject/scripts/tab_frame_editor_drivers/tab_frame_editor_drivers.gml")
check("plus top-right", "icons.PLUS" in tab and "_hdr_dx + _hdr_dw - 24" in tab and "action_tl_frame_driver_add()" in tab)
check("plus disabled at 5", "_shown0 >= 5" in tab)
check("empty label", "frameeditordriversnone" in tab and "mask = 0" in tab)
check("tabs only added", "if (!(mask & (1 << i)))" in tab and "_tabn++" in tab)
check("slot5 scripts in tab", "action_tl_frame_driver5_target" in tab)
addg=read("GmProject/scripts/action_tl_frame_driver_add/action_tl_frame_driver_add.gml")
check("add one undo mask", addg.count("tl_value_set_start")==1 and "DRIVER_MASK" in addg and "slot < 5" in addg)
rem=read("GmProject/scripts/action_tl_frame_driver_remove/action_tl_frame_driver_remove.gml")
check("remove clears bit one undo", "~(1 << slot)" in rem and rem.count("tl_value_set_start")==1)
mat=read("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
check("eval 5 slots", "for (var slot = 0; slot < 5; slot++)" in mat and "function driver_shown_mask" in mat)
enums=read("GmProject/scripts/enums/enums.gml"); lists=read("GmProject/scripts/app_startup_lists/app_startup_lists.gml")
for f in ["TARGET","SOURCE","DEST","RATIO","OFFSET","MAP","MAP_IN_MIN","MAP_IN_MAX","MAP_OUT_MIN","MAP_OUT_MAX"]:
    check(f"enum+list DRIVER5_{f}", f"DRIVER5_{f}," in enums and f'"DRIVER5_{f}"' in lists)
check("enum+list DRIVER_MASK", "DRIVER_MASK," in enums and '"DRIVER_MASK"' in lists)
yyp=read("GmProject/Mine-imator.yyp")
for n in ["action_tl_frame_driver_add"]+[f"action_tl_frame_driver5_{k}" for k in ["target","source","dest","ratio","offset"]]:
    check(f"registered {n}", n in yyp and (R/f"GmProject/scripts/{n}/{n}.gml").exists() and (R/f"GmProject/scripts/{n}/{n}.yy").exists())
lang=read("GmProject/datafiles/Data/Languages/english.milanguage")
check("labels none/add/tab5", "No drivers. Press + to add one (max 5)." in lang and '"addtip"' in lang and '"tab5active": "5*"' in lang)
bake=read("GmProject/scripts/action_bake_transform/action_bake_transform.gml")
check("bake remove 5+mask", "dslot < 5" in bake and "DRIVER_MASK" in bake)
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
