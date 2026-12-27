/// tab_frame_editor_drivers()
/// @desc v23 Drivers dropdown (Brooks, Blender/HCl-style): four
/// slots, driven channel = source channel * ratio + offset
/// (e.g. Scale X -> Position Y). Source object picker allows
/// self/children, prunes true cycles. Offset auto-captured on
/// target/source/dest pick so nothing jumps. Bakeable via Bake
/// transform to keyframes (Bake & Remove clears driver targets).

function tab_frame_editor_drivers()
{
	if (!tl_edit.value_type[e_value_type.TRANSFORM_POS] || tl_edit.type = e_tl_type.PATH_POINT)
		return 0
	tab_control_switch()
	draw_button_collapse("drivers", collapse_map[?"drivers"], null, true, "frameeditordrivers", "frameeditordriverstip")
	tab_next()
	if (!collapse_map[?"drivers"])
		return 0
	tab_collapse_start()
	if (tab.constraints.driver_tbx_init != true)
	{
		for (var i = 0; i < 4; i++)
		{
			tab.constraints.tbx_driver_ratio[i] = new_textbox_ndecimals()
			tab.constraints.tbx_driver_offset[i] = new_textbox_ndecimals()
		}
		tab.constraints.driver_tbx_init = true
	}

	// Driver 1
	if (!ds_map_exists(collapse_map, "driver1"))
		collapse_map[?"driver1"] = (tl_edit.value[e_value.DRIVER1_TARGET] != null)
	tab_control_switch()
	draw_button_collapse("driver1", collapse_map[?"driver1"], null, true, "frameeditordriver1")
	tab_next()
	if (collapse_map[?"driver1"])
	{
		tab_collapse_start()
		var text1;
		if (tl_edit.value[e_value.DRIVER1_TARGET] != null && instance_exists(tl_edit.value[e_value.DRIVER1_TARGET]))
			text1 = tl_edit.value[e_value.DRIVER1_TARGET].display_name
		else
			text1 = text_get("listnone")
		tab_control_menu()
		draw_button_menu("frameeditordriver1target", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER1_TARGET], text1, action_tl_frame_driver1_target)
		tab_next()
		tab_control_menu()
		draw_button_menu("frameeditordriver1source", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER1_SOURCE], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[e_value.DRIVER1_SOURCE]), 0, 11))), action_tl_frame_driver1_source)
		tab_next()
		tab_control_menu()
		draw_button_menu("frameeditordriver1dest", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER1_DEST], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[e_value.DRIVER1_DEST]), 0, 11))), action_tl_frame_driver1_dest)
		tab_next()
		tab_control_dragger()
		draw_dragger("frameeditordriver1ratio", dx, dy, dragger_width, tl_edit.value[e_value.DRIVER1_RATIO], 0.01, -no_limit, no_limit, 1, snap_min, tab.constraints.tbx_driver_ratio[0], action_tl_frame_driver1_ratio, null, true, tl_edit.value[e_value.DRIVER1_TARGET] = null)
		tab_next()
		tab_control_dragger()
		draw_dragger("frameeditordriver1offset", dx, dy, dragger_width, tl_edit.value[e_value.DRIVER1_OFFSET], 0.1, -no_limit, no_limit, 0, snap_min, tab.constraints.tbx_driver_offset[0], action_tl_frame_driver1_offset, null, true, tl_edit.value[e_value.DRIVER1_TARGET] = null)
		tab_next()
		tab_collapse_end()
	}

	// Driver 2
	if (!ds_map_exists(collapse_map, "driver2"))
		collapse_map[?"driver2"] = (tl_edit.value[e_value.DRIVER2_TARGET] != null)
	tab_control_switch()
	draw_button_collapse("driver2", collapse_map[?"driver2"], null, true, "frameeditordriver2")
	tab_next()
	if (collapse_map[?"driver2"])
	{
		tab_collapse_start()
		var text2;
		if (tl_edit.value[e_value.DRIVER2_TARGET] != null && instance_exists(tl_edit.value[e_value.DRIVER2_TARGET]))
			text2 = tl_edit.value[e_value.DRIVER2_TARGET].display_name
		else
			text2 = text_get("listnone")
		tab_control_menu()
		draw_button_menu("frameeditordriver2target", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER2_TARGET], text2, action_tl_frame_driver2_target)
		tab_next()
		tab_control_menu()
		draw_button_menu("frameeditordriver2source", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER2_SOURCE], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[e_value.DRIVER2_SOURCE]), 0, 11))), action_tl_frame_driver2_source)
		tab_next()
		tab_control_menu()
		draw_button_menu("frameeditordriver2dest", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER2_DEST], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[e_value.DRIVER2_DEST]), 0, 11))), action_tl_frame_driver2_dest)
		tab_next()
		tab_control_dragger()
		draw_dragger("frameeditordriver2ratio", dx, dy, dragger_width, tl_edit.value[e_value.DRIVER2_RATIO], 0.01, -no_limit, no_limit, 1, snap_min, tab.constraints.tbx_driver_ratio[1], action_tl_frame_driver2_ratio, null, true, tl_edit.value[e_value.DRIVER2_TARGET] = null)
		tab_next()
		tab_control_dragger()
		draw_dragger("frameeditordriver2offset", dx, dy, dragger_width, tl_edit.value[e_value.DRIVER2_OFFSET], 0.1, -no_limit, no_limit, 0, snap_min, tab.constraints.tbx_driver_offset[1], action_tl_frame_driver2_offset, null, true, tl_edit.value[e_value.DRIVER2_TARGET] = null)
		tab_next()
		tab_collapse_end()
	}

	// Driver 3
	if (!ds_map_exists(collapse_map, "driver3"))
		collapse_map[?"driver3"] = (tl_edit.value[e_value.DRIVER3_TARGET] != null)
	tab_control_switch()
	draw_button_collapse("driver3", collapse_map[?"driver3"], null, true, "frameeditordriver3")
	tab_next()
	if (collapse_map[?"driver3"])
	{
		tab_collapse_start()
		var text3;
		if (tl_edit.value[e_value.DRIVER3_TARGET] != null && instance_exists(tl_edit.value[e_value.DRIVER3_TARGET]))
			text3 = tl_edit.value[e_value.DRIVER3_TARGET].display_name
		else
			text3 = text_get("listnone")
		tab_control_menu()
		draw_button_menu("frameeditordriver3target", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER3_TARGET], text3, action_tl_frame_driver3_target)
		tab_next()
		tab_control_menu()
		draw_button_menu("frameeditordriver3source", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER3_SOURCE], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[e_value.DRIVER3_SOURCE]), 0, 11))), action_tl_frame_driver3_source)
		tab_next()
		tab_control_menu()
		draw_button_menu("frameeditordriver3dest", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER3_DEST], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[e_value.DRIVER3_DEST]), 0, 11))), action_tl_frame_driver3_dest)
		tab_next()
		tab_control_dragger()
		draw_dragger("frameeditordriver3ratio", dx, dy, dragger_width, tl_edit.value[e_value.DRIVER3_RATIO], 0.01, -no_limit, no_limit, 1, snap_min, tab.constraints.tbx_driver_ratio[2], action_tl_frame_driver3_ratio, null, true, tl_edit.value[e_value.DRIVER3_TARGET] = null)
		tab_next()
		tab_control_dragger()
		draw_dragger("frameeditordriver3offset", dx, dy, dragger_width, tl_edit.value[e_value.DRIVER3_OFFSET], 0.1, -no_limit, no_limit, 0, snap_min, tab.constraints.tbx_driver_offset[2], action_tl_frame_driver3_offset, null, true, tl_edit.value[e_value.DRIVER3_TARGET] = null)
		tab_next()
		tab_collapse_end()
	}

	// Driver 4
	if (!ds_map_exists(collapse_map, "driver4"))
		collapse_map[?"driver4"] = (tl_edit.value[e_value.DRIVER4_TARGET] != null)
	tab_control_switch()
	draw_button_collapse("driver4", collapse_map[?"driver4"], null, true, "frameeditordriver4")
	tab_next()
	if (collapse_map[?"driver4"])
	{
		tab_collapse_start()
		var text4;
		if (tl_edit.value[e_value.DRIVER4_TARGET] != null && instance_exists(tl_edit.value[e_value.DRIVER4_TARGET]))
			text4 = tl_edit.value[e_value.DRIVER4_TARGET].display_name
		else
			text4 = text_get("listnone")
		tab_control_menu()
		draw_button_menu("frameeditordriver4target", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER4_TARGET], text4, action_tl_frame_driver4_target)
		tab_next()
		tab_control_menu()
		draw_button_menu("frameeditordriver4source", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER4_SOURCE], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[e_value.DRIVER4_SOURCE]), 0, 11))), action_tl_frame_driver4_source)
		tab_next()
		tab_control_menu()
		draw_button_menu("frameeditordriver4dest", e_menu.LIST, dx, dy, dw, 24, tl_edit.value[e_value.DRIVER4_DEST], text_get("frameeditordriverschannel" + string(clamp(round(tl_edit.value[e_value.DRIVER4_DEST]), 0, 11))), action_tl_frame_driver4_dest)
		tab_next()
		tab_control_dragger()
		draw_dragger("frameeditordriver4ratio", dx, dy, dragger_width, tl_edit.value[e_value.DRIVER4_RATIO], 0.01, -no_limit, no_limit, 1, snap_min, tab.constraints.tbx_driver_ratio[3], action_tl_frame_driver4_ratio, null, true, tl_edit.value[e_value.DRIVER4_TARGET] = null)
		tab_next()
		tab_control_dragger()
		draw_dragger("frameeditordriver4offset", dx, dy, dragger_width, tl_edit.value[e_value.DRIVER4_OFFSET], 0.1, -no_limit, no_limit, 0, snap_min, tab.constraints.tbx_driver_offset[3], action_tl_frame_driver4_offset, null, true, tl_edit.value[e_value.DRIVER4_TARGET] = null)
		tab_next()
		tab_collapse_end()
	}
	tab_collapse_end()
}
