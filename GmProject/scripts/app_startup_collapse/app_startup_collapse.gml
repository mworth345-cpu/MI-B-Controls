/// app_startup_collapse()

function app_startup_collapse()
{
	globalvar collapse_map, collapse_ani, collapse_groups;
	collapse_ani = 1
	collapse_groups = 0
	
	collapse_map = ds_map_create()
	
	collapse_register("backup")
	collapse_register("watermark")
	collapse_register("graph") // v76 Graph preferences dropdown
	
	collapse_register("file")
	collapse_register("edit")
	collapse_register("tools")
	collapse_register("viewport")
	collapse_register("timeline")
	collapse_register("camera")
	collapse_register("gizmosguides") // v57: gizmo/guide settings dropdown
	collapse_register("mibblender") // v91 MI B-Controls tab groups
	collapse_map[?"mibblender"] = true
	collapse_register("mibmotionpath")
	collapse_map[?"mibmotionpath"] = true
	collapse_register("mibperformance")
	collapse_register("mibbridge")
	collapse_map[?"graph"] = true // v91 Graph Editor group open by default
	// v91: gizmos/guides collapsed by default on the MI B-Controls tab
	
	collapse_register("texfilter")
	
	collapse_register("ssao")
	collapse_register("shadows")
	collapse_register("subsurface")
	collapse_register("indirect")
	collapse_register("reflections")
	collapse_register("glow")
	collapse_register("glow_falloff")
	collapse_register("aa")
	collapse_register("light_management")
	collapse_register("models_scenery")
	collapse_register("glint")
	
	collapse_register("sunlight")
	collapse_register("sky")
	collapse_register("clouds")
	collapse_register("ground")
	collapse_register("fog")
	collapse_register("wind")
	
	collapse_register("follow_path")
	collapse_register("rotatepoint")
	collapse_register("ik")
	collapse_register("copytransformconstraint") // v19
	collapse_register("bendik") // v23 Bend IK dropdown
	collapse_register("lookat")
	collapse_register("ikchain") // v71 IK Chain dropdown
	collapse_register("motionpath") // v24 Look-at dropdown
	collapse_register("drivers") // v23 Drivers dropdown
	collapse_register("driver1")
	collapse_register("driver2")
	collapse_register("driver3")
	collapse_register("driver4")
	collapse_register("limit") // v23 Limit constraint dropdown
	collapse_register("limitpos")
	collapse_register("limitrot")
	collapse_register("limitscale")
	collapse_register("limitbend")
	collapse_register("baketransform") // v22 bake dropdown
	collapse_register("bakecopypos") // v25 bake dropdown per constraint
	collapse_register("bakecopyrot")
	collapse_register("bakecopyscale")
	collapse_register("bakecopybend")
	collapse_register("bakebendik")
	collapse_register("bakedrivers")
	collapse_register("bakelimit")
	collapse_register("bakelookat")
	collapse_register("bakeik")
	collapse_register("bakepath")
	collapse_register("path_shape")
	collapse_register("path_shape_tube")
	
	collapse_register("light_management_cam")
	collapse_register("aperture")
	collapse_register("camshake")
	collapse_register("dof")
	collapse_register("dof_fringe")
	collapse_register("bloom")
	collapse_register("lensdirt")
	collapse_register("clrcor")
	collapse_register("grain")
	collapse_register("vignette")
	collapse_register("ca")
	collapse_register("distort")
	
	collapse_register("itemslot")
	
	collapse_register("material_color")
	collapse_register("material_surface")
	collapse_register("material_subsurface")
	
	collapse_register("textoutline")
	
	collapse_register("tl_glint")
}
