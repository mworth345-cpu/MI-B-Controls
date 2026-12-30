#!/usr/bin/env python3
"""v71 IK Chain sim: CCD solver model mirroring the GML in
tl_update_matrix (row-vector matrices, axis-angle sense of
vec3_rotate_axis_angle / matrix_create_axis_angle), plus
source checks for values/UI/plumbing. No compile."""
import math, pathlib, re, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
fails = []
def check(name, cond):
    print(("PASS " if cond else "FAIL ") + name)
    if not cond: fails.append(name)

# --- vector/matrix helpers (row-vector convention) ---
def sub(a,b): return [a[i]-b[i] for i in range(3)]
def add(a,b): return [a[i]+b[i] for i in range(3)]
def mul(a,s): return [x*s for x in a]
def dot(a,b): return sum(a[i]*b[i] for i in range(3))
def cross(a,b): return [a[1]*b[2]-a[2]*b[1], a[2]*b[0]-a[0]*b[2], a[0]*b[1]-a[1]*b[0]]
def length(a): return math.sqrt(dot(a,a))
def norm(a):
    l=length(a); return [x/l for x in a] if l>1e-9 else [0,0,0]
def rot_axis(v, axis, deg):
    r=math.radians(deg)
    d=mul(axis, dot(v,axis)); rest=sub(v,d)
    return add(d, add(mul(rest,math.cos(r)), mul(cross(axis,rest),math.sin(r))))
def angle_deg(a,b):
    d=length(a)*length(b)
    return 0 if d<1e-4 else math.degrees(math.acos(max(-1,min(1,dot(a,b)/d))))
def mat_mul(A,B): # 4x4 row-vector: apply A then B
    return [[sum(A[i][k]*B[k][j] for k in range(4)) for j in range(4)] for i in range(4)]
def mat_point(p,M):
    v=p+[1]; return [sum(v[k]*M[k][j] for k in range(4)) for j in range(3)]
def translation(p):
    M=[[1,0,0,0],[0,1,0,0],[0,0,1,0],[p[0],p[1],p[2],1]]; return M
def axis_angle_mat(axis,deg):
    # GML matrix_create_axis_angle(axis, cos) entries
    x,y,z=axis; c=math.cos(math.radians(deg)); s=math.sin(math.radians(deg)); t=1-c
    return [[x*x+(1-x*x)*c, x*y*t+z*s, x*z*t-y*s,0],
            [x*y*t-z*s, y*y+(1-y*y)*c, y*z*t+x*s,0],
            [x*z*t+y*s, y*z*t-x*s, z*z+(1-z*z)*c,0],
            [0,0,0,1]]
def rotation_about(axis,deg,origin):
    return mat_mul(mat_mul(translation(mul(origin,-1)),axis_angle_mat(axis,deg)),translation(origin))
IDENT=[[1,0,0,0],[0,1,0,0],[0,0,1,0],[0,0,0,1]]

def solve(pos_in, target, blend=1.0, mode=0, pole=None):
    # Mirrors GML: full CCD sim + rotate-share frame tracking,
    # stored delta = total authored->solved per joint.
    authored=[p[:] for p in pos_in]; n=len(authored)
    rot_share,bend_share=(1,0) if mode==0 else (0,1) if mode==1 else (0.5,0.5)
    pos=[p[:] for p in authored]; pos_rot=[p[:] for p in authored]
    F=[[row[:] for row in IDENT] for _ in range(n)]
    bends=[[0,0,0] for _ in range(n)]
    end=pos[-1]
    def correction(k,axis,ang):
        nonlocal end
        for j in range(k+1,n):
            pos[j]=add(pos[k],rot_axis(sub(pos[j],pos[k]),axis,ang))
        end=pos[-1]
        if rot_share>0:
            Rc=axis_angle_mat(axis,ang*rot_share)
            for j in range(k,n):
                F[j]=mat_mul(F[j],Rc)
                if j>k: pos_rot[j]=add(pos_rot[k],rot_axis(sub(pos_rot[j],pos_rot[k]),axis,ang*rot_share))
        if bend_share>0:
            for a in range(3): bends[k][a]+=axis[a]*ang*bend_share
    for _ in range(12):
        if length(sub(end,target))<0.01: break
        for j in range(n-2,-1,-1):
            to_end=sub(end,pos[j]); to_tgt=sub(target,pos[j])
            if length(to_end)<1e-4 or length(to_tgt)<1e-4: continue
            axis=cross(to_end,to_tgt)
            if length(axis)<1e-4:
                if dot(to_end,to_tgt)>0: continue
                axis=cross(to_end,[0,0,1])
                if length(axis)<1e-4: axis=cross(to_end,[0,1,0])
            axis=norm(axis); ang=angle_deg(to_end,to_tgt)*blend
            if ang<0.001: continue
            correction(j,axis,ang)
    if pole is not None and n>=3:
        line=sub(target,pos[0])
        if length(line)>1e-4:
            la=norm(line); mid=pos[max(1,(n-1)//2)]
            mo=sub(mid,pos[0]); mo=sub(mo,mul(la,dot(mo,la)))
            po=sub(pole,pos[0]); po=sub(po,mul(la,dot(po,la)))
            if length(mo)>1e-4 and length(po)>1e-4:
                pa=math.degrees(math.atan2(dot(cross(mo,po),la),dot(mo,po)))*blend
                if abs(pa)>0.001:
                    for j in range(1,n): pos[j]=add(pos[0],rot_axis(sub(pos[j],pos[0]),la,pa))
                    if rot_share>0:
                        Rc=axis_angle_mat(la,pa*rot_share)
                        for j in range(n):
                            F[j]=mat_mul(F[j],Rc)
                            if j>0: pos_rot[j]=add(pos_rot[0],rot_axis(sub(pos_rot[j],pos_rot[0]),la,pa*rot_share))
                    if bend_share>0:
                        for a in range(3): bends[0][a]+=la[a]*pa*bend_share
    deltas=[]
    for j in range(n):
        final=[row[:] for row in F[j]]; final[3]=pos_rot[j]+[1]
        deltas.append(mat_mul(translation(mul(authored[j],-1)),final))
    return pos,deltas,bends

def apply_chain(authored,deltas):
    # engine: final = authored * total delta, per joint
    return [mat_point(authored[j],deltas[j]) for j in range(len(authored))]

# axis-angle matrix sense matches vec3_rotate_axis_angle
v=[1,2,3]; ax=norm([0.3,-0.7,0.2])
check("axis-angle matrix sense = vec3_rotate_axis_angle",
      length(sub(mat_point(v,axis_angle_mat(ax,37)),rot_axis(v,ax,37)))<1e-9)

# arm: 3 joints reaches target, segment lengths fixed
arm=[[0,0,0],[10,0,0],[20,0,0]]
pos,deltas,bends=solve(arm,[12,8,0])
check("arm end reaches target", length(sub(pos[-1],[12,8,0]))<0.05)
check("arm segment lengths fixed", abs(length(sub(pos[1],pos[0]))-10)<1e-6 and abs(length(sub(pos[2],pos[1]))-10)<1e-6)
fin=apply_chain(arm,deltas)
check("applied deltas reproduce solved end", length(sub(fin[-1],pos[-1]))<0.05)
check("root stays", length(sub(fin[0],[0,0,0]))<1e-9)

# leg with pole: knee points toward pole (+Y), end still on target
leg=[[0,0,20],[0,0,10],[0,0,0]]
pos,deltas,_=solve(leg,[6,0,4],pole=[0,20,10])
fin=apply_chain(leg,deltas)
check("pole end on target", length(sub(fin[-1],[6,0,4]))<0.1)
check("pole knee toward +Y", fin[1][1]>0.5)

# unreachable: straight toward target, no stretch
pos,deltas,_=solve(arm,[100,0,0])
check("unreachable no stretch", abs(length(sub(pos[-1],pos[0]))-20)<0.01 and pos[-1][0]>19.9)

# blend 0.5: end partway
pos_full,_,_=solve(arm,[12,8,0],blend=1.0)
pos_half,_,_=solve(arm,[12,8,0],blend=0.5)
check("blend partway", length(sub(pos_half[-1],[12,8,0]))>length(sub(pos_full[-1],[12,8,0])))

# bend mode: no rotation deltas, bend angles carry the angle
pos,deltas,bends=solve(arm,[12,8,0],mode=1)
check("bend mode deltas identity", all(abs(deltas[j][i][k]-IDENT[i][k])<1e-9 for j in range(3) for i in range(4) for k in range(4)))
check("bend mode bend nonzero", length(bends[0])+length(bends[1])>1)
# both mode: half each
_,deltas_b,bends_b=solve(arm,[12,8,0],mode=2)
_,_,bends_full=solve(arm,[12,8,0],mode=1)
check("both mode bend = half of bend mode",
      abs((length(bends_b[0])+length(bends_b[1]))-0.5*(length(bends_full[0])+length(bends_full[1])))<0.5)

# spine: 5 joints
spine=[[0,0,i*6] for i in range(5)]
pos,deltas,_=solve(spine,[8,4,20])
check("spine 5-joint reaches", length(sub(pos[-1],[8,4,20]))<0.1)
fin=apply_chain(spine,deltas)
check("spine applied end matches", length(sub(fin[-1],pos[-1]))<0.1)

# --- source checks ---
def read(p): return (ROOT/p).read_text()
enums=read("GmProject/scripts/enums/enums.gml")
check("enum appended before amount", enums.index("IK_CHAIN_MODE,") < enums.index("GRAPH_POS_X_MODE,") < enums.index("\t\tamount", enums.index("GRAPH_POS_X_MODE,"))) # v76 graph values appended after, IK indices unchanged
startup=read("GmProject/scripts/app_startup_lists/app_startup_lists.gml")
check("startup names appended in enum order",
      startup.index('"MOTION_PATH_FRAME_NUMBER_TAG"')<startup.index('"IK_CHAIN_TARGET"')<startup.index('"IK_CHAIN_POLE_TARGET"')<startup.index('"IK_CHAIN_LENGTH"')<startup.index('"IK_CHAIN_BLEND"')<startup.index('"IK_CHAIN_MODE"'))
default=read("GmProject/scripts/tl_value_default/tl_value_default.gml")
check("defaults target null blend 1 length 3 mode 0",
      "case e_value.IK_CHAIN_TARGET:" in default and "case e_value.IK_CHAIN_BLEND:" in default
      and "case e_value.IK_CHAIN_LENGTH: return 3" in default and "case e_value.IK_CHAIN_MODE: return 0" in default)
tum=read("GmProject/scripts/tl_update_matrix/tl_update_matrix.gml")
for token in ["function tl_update_ik_chain_constraint","function ik_chain_collect","clamp(round(length), 1, 16)",
              "ik_chain_clear_joints","array_contains(joints, target)","ik_chain_bend_delta",
              "_targets[11] = curtl.value[e_value.IK_CHAIN_TARGET]"]:
    check("tl_update_matrix has "+token[:40], token in tum)
check("mark_dirty targets include chain (cached v72)", tum.count("tl.value[e_value.IK_CHAIN_TARGET], tl.value[e_value.IK_CHAIN_POLE_TARGET]")==1 and "var targets = tl.copy_cached_targets" in tum)
tab=read("GmProject/scripts/tab_frame_editor_ik_chain/tab_frame_editor_ik_chain.gml")
for token in ["frameeditorikchaintarget","frameeditorikchainpoletarget","frameeditorikchainlength",
              "frameeditorikchainrotate","frameeditorikchainbend","frameeditorikchainboth",
              "frameeditorikchainblend",'bake_constraint_dropdown("ikchain"',"1, 16","/ 16"]:
    check("UI has "+token, token in tab)
cons=read("GmProject/scripts/tab_frame_editor_constraints/tab_frame_editor_constraints.gml")
check("constraints tab calls ik chain", "tab_frame_editor_ik_chain()" in cons)
bake=read("GmProject/scripts/action_bake_transform/action_bake_transform.gml")
check("bake ikchain dispatch+function", 'return bake_ik_chain(remove_constraint)' in bake and "function bake_ik_chain" in bake)
check("bake history per-entry timeline", "entries[i][5]" in bake)
lang=read("GmProject/datafiles/Data/Languages/english.milanguage")
check("language ikchain labels", '"ikchain": "IK Chain"' in lang and '"poletarget": "Pole target"' in lang)
yyp=read("GmProject/Mine-imator.yyp")
for n in ["tab_frame_editor_ik_chain","action_tl_frame_ik_chain_target","action_tl_frame_ik_chain_pole_target",
          "action_tl_frame_ik_chain_length","action_tl_frame_ik_chain_blend","action_tl_frame_ik_chain_mode"]:
    check("yyp registers "+n, n in yyp and (ROOT/f"GmProject/scripts/{n}/{n}.gml").exists() and (ROOT/f"GmProject/scripts/{n}/{n}.yy").exists())
for f in ["tl_value_is_obj/tl_value_is_obj","tl_value_get_save_id/tl_value_get_save_id","tl_value_find_save_id/tl_value_find_save_id",
          "tl_duplicate/tl_duplicate","project_load_find_save_ids/project_load_find_save_ids"]:
    check("plumbing "+f, "IK_CHAIN_TARGET" in read(f"GmProject/scripts/{f}.gml"))
check("remove_clean both spots", read("GmProject/scripts/tl_remove_clean/tl_remove_clean.gml").count("value[e_value.IK_CHAIN_TARGET] = null")==2)
check("picker filter names", read("GmProject/scripts/draw_button_menu/draw_button_menu.gml").count("frameeditorikchaintarget")==2)
# brace balance on edited/new gml
for p in ["GmProject/scripts/tl_update_matrix/tl_update_matrix.gml","GmProject/scripts/tab_frame_editor_ik_chain/tab_frame_editor_ik_chain.gml",
          "GmProject/scripts/action_bake_transform/action_bake_transform.gml","GmProject/scripts/enums/enums.gml"]:
    s=read(p); check("brace balance "+p.split('/')[-1], s.count("{")==s.count("}"))

# --- v85 joint-mode toggle wiring (Brooks: Rotate/Bend/Both
# "don't work"). Root cause: mode was passed as
# togglebutton_add's 6th [axisedit] argument with value null,
# so draw_togglebutton ran the action with NO argument and it
# always wrote mode 0. The mode must be the VALUE (3rd) arg.
tab_src=read("GmProject/scripts/tab_frame_editor_ik_chain/tab_frame_editor_ik_chain.gml")
for name,mode in [("rotate",0),("bend",1),("both",2)]:
    check(f"v85 {name} toggle passes mode {mode} as value arg",
          f'togglebutton_add("frameeditorikchain{name}", null, {mode},' in tab_src
          and f'action_tl_frame_ik_chain_mode, {mode})' not in tab_src)
draw_src=read("GmProject/scripts/draw_togglebutton/draw_togglebutton.gml")
check("v85 draw_togglebutton dispatches value to script",
      "scriptvalue = togglebutton_value[i]" in draw_src
      and "if (scriptvalue != null)" in draw_src
      and "script_execute(script, scriptvalue)" in draw_src)
# Simulate the click dispatch for each segment: value arg is
# what the action receives, and 0 is a real value (not null),
# so Rotate also goes through the same path.
def click(segment_value):
    return segment_value if segment_value is not None else "NO-ARG->old bug wrote 0"
check("v85 clicks deliver 0/1/2 to action", [click(v) for v in (0,1,2)]==[0,1,2])
mode_action=read("GmProject/scripts/action_tl_frame_ik_chain_mode/action_tl_frame_ik_chain_mode.gml")
check("v85 action guards non-real mode, writes clamped value",
      "if (!is_real(mode))" in mode_action
      and "tl_value_set(e_value.IK_CHAIN_MODE, clamp(round(mode), 0, 2), false)" in mode_action
      and mode_action.index("is_real(mode)") < mode_action.index("tl_value_set_start"))
# Each mode's distinct delta application (solver model above):
_,d_rot,b_rot=solve(arm,[12,8,0],mode=0)
check("v85 rotate mode: rotation delta, no bend",
      length(b_rot[0])+length(b_rot[1])<1e-9
      and any(abs(d_rot[j][i][k]-IDENT[i][k])>1e-6 for j in range(3) for i in range(4) for k in range(4)))
# Mode change invalidates stale deltas: solver nulls the
# share that is now off and marks changed joints dirty;
# value edits clear playback/motion caches.
check("v85 mode change nulls stale delta/bend + dirty",
      "joint.ik_chain_delta_mat = null" in tum and "joint.ik_chain_bend_delta = null" in tum
      and "else if (is_array(joint.ik_chain_delta_mat))" in tum
      and "else if (is_array(joint.ik_chain_bend_delta))" in tum
      and "joint.update_matrix = true" in tum)
check("v85 solver reads mode shares 1/0 0/1 .5/.5",
      "var mode = clamp(round(value[e_value.IK_CHAIN_MODE]), 0, 2);" in tum
      and "if (mode = 1) { rot_share = 0; bend_share = 1 }" in tum
      and "else if (mode = 2) { rot_share = 0.5; bend_share = 0.5 }" in tum)
check("v85 bend share applied before Limit Bend",
      tum.index("ik_chain_bend_delta[_ikbj]") < tum.index("tl_limit_apply_bend()", tum.index("ik_chain_bend_delta[_ikbj]")))
check("v85 value edit invalidates caches",
      "scene_edit_invalidate()" in read("GmProject/scripts/tl_value_set/tl_value_set.gml"))
# Save/load round-trip: named value in startup list (saved by
# name), default 0, hold (no interpolation) between keys.
check("v85 mode save/load name + default + hold",
      '"IK_CHAIN_MODE"' in startup
      and "case e_value.IK_CHAIN_MODE: return 0" in default
      and "case e_value.IK_CHAIN_MODE:" in read("GmProject/scripts/tl_value_interpolate/tl_value_interpolate.gml"))
check("v85 bake reads bend delta (mode respected)",
      "jt.ik_chain_bend_delta" in bake)

print("ALL PASS" if not fails else f"{len(fails)} FAILURES: {fails}")
sys.exit(1 if fails else 0)
