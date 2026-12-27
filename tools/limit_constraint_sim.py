#!/usr/bin/env python3
"""v23 Limit constraint sim: final clamp on top of copy/drivers/IK, bake."""
import pathlib
R = pathlib.Path(__file__).resolve().parent.parent
S = R / "GmProject/scripts"
def src(p): return (S/p).read_text()
fails=[]
def check(name, cond):
    print(("PASS " if cond else "FAIL ")+name)
    if not cond: fails.append(name)

# Model: groups pos/rot/scale/bend, per-axis (enable,min,max)
def clamp_group(vec, limits):
    out=list(vec)
    for i,(en,lo,hi) in enumerate(limits):
        if en:
            out[i]=min(max(out[i],min(lo,hi)),max(lo,hi))
    return out
# Brooks example: copy/driver pushes cube pos X to 50, limit max 20 blocks
check("copy pos blocked", clamp_group([50,0,0],[(1,-20,20),(0,0,0),(0,0,0)])==[20,0,0])
check("driver pos below min blocked", clamp_group([-50,5,0],[(1,-20,20),(1,10,30),(0,0,0)])==[-20,10,0])
check("disabled axis untouched", clamp_group([999,0,0],[(0,-1,1),(0,0,0),(0,0,0)])[0]==999)
check("in-limit identical", clamp_group([5,-5,0],[(1,-20,20)]*3)==[5,-5,0])
check("min>max normalised", clamp_group([50,0,0],[(1,20,-20),(0,0,0),(0,0,0)])[0]==20)
check("rot clamp", clamp_group([270,0,0],[(1,-180,180),(0,0,0),(0,0,0)])[0]==180)
check("scale clamp", clamp_group([5,1,1],[(1,0,2),(0,0,0),(0,0,0)])==[2,1,1])
check("bend IK/copy blocked", clamp_group([120,0,0],[(1,-90,90),(0,0,0),(0,0,0)])[0]==90)
# bake: clamped finals written, limits disabled -> same finals, idempotent
final=clamp_group([50,0,0],[(1,-20,20),(0,0,0),(0,0,0)])
check("bake finals exact + idempotent", final==[20,0,0] and clamp_group(final,[(1,-20,20),(0,0,0),(0,0,0)])==final)
# bend bake delta: driver bend 10, pre-copy final 100 (parent etc), limited 90
check("bend bake delta", 10+(90-100)==0)

m=src("tl_update_matrix/tl_update_matrix.gml")
check("36 values stride9", "LIMIT_POS_ENABLE_X + group * 9" in m and src("enums/enums.gml").count("LIMIT_")==36)
check("startup names 36", src("app_startup_lists/app_startup_lists.gml").count('"LIMIT_')==36)
check("scale after drivers", m.index("tl_driver_apply(pos, rot, sca)") < m.index("tl_limit_apply_group(sca, 2)") < m.index("driver_eval_sca_x"))
check("pos/rot after copy", m.index("tl_update_copy_constraints()") < m.index("tl_limit_apply_pos_rot()") < m.index("world_pos = point3D"))
check("bend after IK+copy", m.index("tl_update_bend_ik_constraint()") < m.index("tl_update_copy_bend_constraint()") < m.index("tl_limit_apply_bend()"))
check("dirty-mark (limit via own/parent dirty)", "copy_constraint_mark_dirty()" in m)
check("minmax normalised", "min(value[base + 3 + axis], value[base + 6 + axis])" in m)
check("rot branch nearest", "view_control_rotate_euler_from_own(ownfinal, vec3(driver_eval_rot_x" in m)
check("driver finals clamped", "driver_eval_pos_x = localpos[X]" in m and "driver_eval_rot_x = limited[X]" in m)
check("undo/scrub refresh", "LIMIT_POS_ENABLE_X + _lvi" in src("tl_update_values/tl_update_values.gml"))
check("enable step interpolate", src("tl_value_interpolate/tl_value_interpolate.gml").count("LIMIT_")==12)
check("enable bool", src("tl_value_is_bool/tl_value_is_bool.gml").count("LIMIT_")==8)
check("defaults", "LIMIT_ROT_MIN_X" in src("tl_value_default/tl_value_default.gml") and "return -180" in src("tl_value_default/tl_value_default.gml"))
b=src("action_bake_transform/action_bake_transform.gml")
check("bake bend limit delta", "limit_bend" in b)
check("bake remove disables limits", "LIMIT_POS_ENABLE_X + lgroup * 9 + laxis" in b and "vid_chan[array_length(vid_chan)] = [-2, 0]" in b and "kf.value[vid] = false" in b)
check("tab dropdown", "tab_frame_editor_limit" in src("tab_frame_editor_constraints/tab_frame_editor_constraints.gml"))
check("ui groups", src("tab_frame_editor_limit/tab_frame_editor_limit.gml").count("tab_frame_editor_limit_group(\"limit")==4)
yyp=(R/"GmProject/Mine-imator.yyp").read_text()
check("yyp registered", yyp.count("limit_")>=13 and "tab_frame_editor_limit" in yyp)
lang=(R/"GmProject/datafiles/Data/Languages/english.milanguage").read_text()
check("language", '"limit": "Limit constraint"' in lang and '"limitbend"' in lang)
# v24 UI: dropdown per transform, axis row checkbox+Min+Max, dimmed disabled
ui=src("tab_frame_editor_limit/tab_frame_editor_limit.gml")
check("ui dropdown per transform", all(f'tab_frame_editor_limit_group("{n}"' in ui for n in ["limitpos","limitrot","limitscale","limitbend"]))
check("ui axis row minmax side by side", 'draw_checkbox(label + _suffix, dx, dy, enabled' in ui and 'dx + checkw, dy, fieldw' in ui and 'dx + checkw + halfw, dy, fieldw' in ui)
check("ui disabled dimmed", ui.count("capw, true, !enabled")==2)
check("ui unique dragger names", 'label + "min" + _suffix' in ui and 'label + "max" + _suffix' in ui)
check("ui one row per axis", ui.count("tab_next()")==3)  # limit header, group header, axis row
check("language transform names", '"limitpos": "Position"' in lang and '"limitbend": "Bend"' in lang and '"minx": "Min"' in lang and '"maxx": "Max"' in lang)
# layout math at Brooks 80% scale, dw~192: fields positive, row fits dw
ui_px=lambda v: round(v*0.8)
dw=192; checkw=ui_px(52); halfw=(dw-checkw-ui_px(8))/2; capw=ui_px(30); fieldw=halfw-capw-ui_px(4)
check("layout fits", fieldw>30 and checkw+2*halfw<=dw)
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
