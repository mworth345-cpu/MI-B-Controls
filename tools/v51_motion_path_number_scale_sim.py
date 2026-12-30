import pathlib,json
R=pathlib.Path(__file__).resolve().parent.parent
def read(p): return (R/p).read_text()
fails=[]
def check(n,c):
    print(("PASS " if c else "FAIL ")+n)
    if not c: fails.append(n)
# model clamp/action semantics
def act(cur,val,add): return max(0.5,min(3,cur*add+val))
check("default 1",act(1,0,1)==1)
check("drag adds",act(1,0.05,True)==1.05)
check("textbox absolute",act(2,0.75,False)==0.75)
check("clamp low/high",act(0.5,-1,True)==0.5 and act(3,1,True)==3)
check("startup default","setting_motion_path_number_scale = 1" in read("GmProject/scripts/settings_startup/settings_startup.gml"))
check("save",'"motion_path_number_scale", setting_motion_path_number_scale' in read("GmProject/scripts/settings_save/settings_save.gml"))
check("load clamp default",'clamp(value_get_real(interfacemap[?"motion_path_number_scale"], setting_motion_path_number_scale), 0.5, 3)' in read("GmProject/scripts/settings_load/settings_load.gml"))
tab=read("GmProject/scripts/tab_settings_mibcontrols/tab_settings_mibcontrols.gml")
check("settings dragger after freeze",tab.index("settingsmotionpathfreezedrag")<tab.index("settingsmotionpathnumberscale") and "0.05, 0.5, 3, 1" in tab and "null, true, false" in tab)
check("textbox","tbx_motion_path_number_scale = new_textbox_decimals()" in read("GmProject/scripts/app_startup_interface_tabs/app_startup_interface_tabs.gml"))
actg=read("GmProject/scripts/action_setting_motion_path_number_scale/action_setting_motion_path_number_scale.gml")
check("action clamp","clamp(setting_motion_path_number_scale * add + val, 0.5, 3)" in actg)
check("registered","action_setting_motion_path_number_scale" in read("GmProject/Mine-imator.yyp") and (R/"GmProject/scripts/action_setting_motion_path_number_scale/action_setting_motion_path_number_scale.yy").exists())
lang=read("GmProject/datafiles/Data/Languages/english.milanguage")
check("labels",'"motionpathnumberscale": "Motion path number size"' in lang and '"motionpathnumberscaletip"' in lang)
view=read("GmProject/scripts/view_update_surface/view_update_surface.gml")
check("draw scaled","draw_text_transformed(_px, _py - 4" in view and "_numdrawscale, _numdrawscale, 0" in view) # v89 centred, downscaled
check("old draw gone","draw_label(string(motion_path_cache_frames[_i])" not in view)
for p in ["GmProject/scripts/view_update_surface/view_update_surface.gml","GmProject/scripts/tab_settings_mibcontrols/tab_settings_mibcontrols.gml"]:
    s=read(p); check("braces "+p,s.count("{")==s.count("}"))
print("ALL PASS" if not fails else f"{len(fails)} FAILURES")
raise SystemExit(1 if fails else 0)
