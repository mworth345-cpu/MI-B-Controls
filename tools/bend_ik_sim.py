"""v23 Bend IK sim: MICB semantics re-engineered clean.
desired = bend_invert_sign * euler(target_world_rot o inverse(own_world))
          + BEND_IK_OFFSET
final   = authored + wrap(desired - authored) * clamp(influence)
MICB multiplied desired by influence (0 -> bend 0) and decomposed
with no reference (Y/Z mirror past X 90). Ours blends from authored
and picks Euler branch nearest authored bend.
"""
import math, os
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..")
fails=[]
def check(n,c):
    print(("PASS " if c else "FAIL ")+n)
    if not c: fails.append(n)
def approx(a,b,eps=1e-9): return all(abs(x-y)<eps for x,y in zip(a,b))
def adf(a1,a2): return (((a1-a2)%360)+540)%360-180
def clamp(v,lo,hi): return max(lo,min(hi,v))

def bend_ik(authored, rel_euler, invert, offset, influence, target=True):
    if not target: return list(authored)
    inf=clamp(influence,0,1)
    if inf==0: return list(authored)
    out=[]
    for i in range(3):
        desired=rel_euler[i]*(-1 if invert[i] else 1)+offset[i]
        out.append(authored[i]+adf(desired,authored[i])*inf)
    return out
def capture(authored, rel_euler, invert):
    return [adf(authored[i], rel_euler[i]*(-1 if invert[i] else 1)) for i in range(3)]

# rotation matrices (generic convention) for relative-rotation sanity
def Rx(a):
    a=math.radians(a); return [[1,0,0],[0,math.cos(a),-math.sin(a)],[0,math.sin(a),math.cos(a)]]
def mul(A,B): return [[sum(A[i][k]*B[k][j] for k in range(3)) for j in range(3)] for i in range(3)]
def inv(A): return [[A[j][i] for j in range(3)] for i in range(3)]  # rotation transpose
check("relative rotation identity when target parallel to own",
      approx([x for r in mul(Rx(40),inv(Rx(40))) for x in r],[1,0,0,0,1,0,0,0,1],1e-9))
check("relative rotation = delta when own identity",
      approx([x for r in mul(Rx(40),inv(Rx(0))) for x in r],[x for r in Rx(40) for x in r],1e-9))

check("influence 1: bend = relative rotation (rotation converted to bend)",
      bend_ik([0,0,0],[45,10,-20],[0,0,0],[0,0,0],1)==[45,10,-20])
check("influence 0: authored kept (MICB forced 0)",
      bend_ik([30,-10,5],[90,90,90],[0,0,0],[0,0,0],0)==[30,-10,5])
check("influence 50%: halfway authored->desired",
      bend_ik([0,20,0],[80,-40,20],[0,0,0],[0,0,0],0.5)==[40,-10,10])
check("bend_invert signs applied per axis",
      bend_ik([0,0,0],[45,10,-20],[1,0,1],[0,0,0],1)==[-45,10,20])
check("offset adds to desired",
      bend_ik([0,0,0],[45,0,0],[0,0,0],[15,-5,0],1)==[60,-5,0])
check("wrap-aware: authored 170 desired -170 blends through 180",
      bend_ik([170,0,0],[-170,0,0],[0,0,0],[0,0,0],0.5)==[180,0,0])
check("no/self/deleted target keeps authored",
      bend_ik([10,20,30],[90,0,0],[0,0,0],[0,0,0],1,target=False)==[10,20,30])
check("influence clamped >1",
      bend_ik([0,0,0],[45,0,0],[0,0,0],[0,0,0],2)==[45,0,0])
# offset auto-capture: picking target does not snap, then follows delta
off=capture([30,-10,5],[80,40,-60],[0,1,0])
check("capture offset: no snap on target pick (influence 1)",
      approx(bend_ik([30,-10,5],[80,40,-60],[0,1,0],off,1),[30,-10,5]))
check("capture offset: follows target movement from there",
      approx(bend_ik([30,-10,5],[90,40,-60],[0,1,0],off,1),[40,-10,5]))
# bake delta: authored + wrap(final - pre_constraint)
def bake(authored, pre, final): return [authored[i]+adf(final[i],pre[i]) for i in range(3)]
check("bake: bend IK result baked into authored bend",
      bake([10,0,0],[10,0,0],[55,0,0])==[55,0,0])
check("bake: parent-inherited bend not double-counted",
      bake([10,0,0],[25,0,0],[70,0,0])==[55,0,0])

# --- source wiring ---
def read(p):
    with open(os.path.join(ROOT,p)) as f: return f.read()
enum=read("GmProject/scripts/enums/enums.gml"); lists=read("GmProject/scripts/app_startup_lists/app_startup_lists.gml")
for name in ["BEND_IK_TARGET","BEND_IK_INFLUENCE","BEND_IK_OFFSET_X","BEND_IK_OFFSET_Y","BEND_IK_OFFSET_Z"]:
    check(f"{name} in enum+lists", name in enum and f'"{name}"' in lists)
check("enum appended after COPY_BEND_OFFSET_Z (indices stable)",
      enum.index("COPY_BEND_OFFSET_Z") < enum.index("BEND_IK_TARGET") < enum.index("\n\t\tamount", enum.index("BEND_IK_TARGET")))
mat=read("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
check("evaluation fn + called before copy bend",
      "function tl_update_bend_ik_constraint()" in mat and
      mat.index("tl_update_bend_ik_constraint()\n") < mat.index("tl_update_copy_bend_constraint()\n"))
check("target re-marked + updated first (no lag/stale)",
      "value[e_value.BEND_IK_TARGET] != null" in mat and "update_matrix = true" in mat and "_targets[4]" in mat)
check("guards: self/deleted/bodypart/bend_part/influence0",
      "iktarget = id" in mat and "model_part.bend_part = null" in mat and "influence = 0" in mat)
check("Euler branch nearest authored (reference passed)",
      "view_control_rotate_euler_from_own(relmat, ref)" in mat)
check("capture branch for BEND_IK_TARGET", "target_value = e_value.BEND_IK_TARGET" in mat)
for p,needle in [
 ("GmProject/scripts/tl_value_default/tl_value_default.gml","case e_value.BEND_IK_INFLUENCE:"),
 ("GmProject/scripts/tl_value_interpolate/tl_value_interpolate.gml","case e_value.BEND_IK_TARGET:"),
 ("GmProject/scripts/tl_value_is_obj/tl_value_is_obj.gml","e_value.BEND_IK_TARGET"),
 ("GmProject/scripts/project_load_find_save_ids/project_load_find_save_ids.gml","value[e_value.BEND_IK_TARGET]"),
 ("GmProject/scripts/tl_update_values/tl_update_values.gml","tl_update_values_ease(e_value.BEND_IK_TARGET)"),
 ("GmProject/scripts/menu_add_timeline/menu_add_timeline.gml","deps[7] = node.value[e_value.BEND_IK_TARGET]"),
 ("GmProject/scripts/tl_remove_clean/tl_remove_clean.gml","value[e_value.BEND_IK_TARGET] = null"),
 ("GmProject/scripts/tab_frame_editor_constraints/tab_frame_editor_constraints.gml","tab_frame_editor_bend_ik()"),
 ("GmProject/datafiles/Data/Languages/english.milanguage",'"bendik": "Bend inverse kinematics"'),
]:
    check(f"wiring {os.path.basename(p)}", needle in read(p))
check("picker cycle flag both paths",
      read("GmProject/scripts/draw_button_menu/draw_button_menu.gml").count("frameeditorbendiktarget")>=2)
bake_src=read("GmProject/scripts/action_bake_transform/action_bake_transform.gml")
check("bake: delta either constraint + remove clears BEND_IK_TARGET",
      "bend_ik_target" in bake_src and "tl.value[e_value.BEND_IK_TARGET] = null" in bake_src and
      bake_src.count("e_value.BEND_IK_TARGET")>=4)
for name in ["action_tl_frame_bend_ik_target","action_tl_frame_bend_ik_influence","action_tl_frame_bend_ik_offset","tab_frame_editor_bend_ik"]:
    check(f"script {name} exists+registered",
          os.path.exists(os.path.join(ROOT,f"GmProject/scripts/{name}/{name}.gml")) and
          name in read("GmProject/Mine-imator.yyp"))
ui=read("GmProject/scripts/tab_frame_editor_bend_ik/tab_frame_editor_bend_ik.gml")
check("dropdown UI: collapse+target+influence+offset",
      'draw_button_collapse("bendik"' in ui and "frameeditorbendiktarget" in ui and
      "frameeditorbendikinfluence" in ui and "frameeditorbendikoffset" in ui)
act=read("GmProject/scripts/action_tl_frame_bend_ik_target/action_tl_frame_bend_ik_target.gml")
check("target action: cycle guard+capture+one undo",
      "copy_constraint_target_creates_cycle" in act and "copy_constraint_capture_offset" in act and
      act.count("tl_value_set_start")==1)
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
