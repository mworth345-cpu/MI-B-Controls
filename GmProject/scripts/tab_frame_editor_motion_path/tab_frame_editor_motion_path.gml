/// tab_frame_editor_motion_path()
/// @desc v29 (Brooks): motion path per object in properties.
/// Toggle on top; dropdown (colour, frame numbers, within-range,
/// custom origin cursor) hidden when toggle off.
function tab_frame_editor_motion_path()
{
	if (!tl_edit.value_type[e_value_type.TRANSFORM_POS])
		return 0
	tab_control_switch()
	draw_button_collapse("motionpath", collapse_map[?"motionpath"], null, true, "v28motionpaths", "v28motionpathstip")
	tab_next()
	if (!collapse_map[?"motionpath"])
		return 0
	tab_collapse_start()
	motion_path_edit_vid = e_value.MOTION_PATH
	tab_control_switch()
	draw_switch("motionpathon", dx, dy, tl_edit.value[e_value.MOTION_PATH], action_tl_frame_motion_path)
	tab_next()
	if (!tl_edit.value[e_value.MOTION_PATH])
	{
		tab_collapse_end()
		return 0
	}
	// Dropdown settings (only when on)
	motion_path_edit_vid = e_value.MOTION_PATH_COLOR
	tab_control_color()
	draw_button_color("motionpathcolor", dx, dy, dw, tl_edit.value[e_value.MOTION_PATH_COLOR], make_color_rgb(45, 212, 191), false, action_tl_frame_motion_path)
	tab_next()
	motion_path_edit_vid = e_value.MOTION_PATH_FRAME_NUMBERS
	tab_control_switch()
	draw_switch("motionpathframenumbers", dx, dy, tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS], action_tl_frame_motion_path, "v28motionpathframenumbers")
	tab_next()
	motion_path_edit_vid = e_value.MOTION_PATH_RANGE
	tab_control_switch()
	draw_switch("motionpathrange", dx, dy, tl_edit.value[e_value.MOTION_PATH_RANGE], action_tl_frame_motion_path, "v28motionpathrange")
	tab_next()
	if (tl_edit.value[e_value.MOTION_PATH_RANGE])
	{
		if (tab.constraints.motion_path_tbx_init != true)
		{
			tab.constraints.tbx_motion_path_range = new_textbox_integer()
			tab.constraints.motion_path_tbx_init = true
		}
		motion_path_edit_vid = e_value.MOTION_PATH_RANGE_FRAMES
		tab_control_dragger()
		draw_dragger("motionpathrangeframes", dx, dy, dragger_width, tl_edit.value[e_value.MOTION_PATH_RANGE_FRAMES], 1, 1, 10000, 24, 1, tab.constraints.tbx_motion_path_range, action_tl_frame_motion_path, null, true, false)
		tab_next()
	}
	motion_path_edit_vid = e_value.MOTION_PATH_CUSTOM_ORIGIN
	tab_control_switch()
	draw_switch("motionpathcustomorigin", dx, dy, tl_edit.value[e_value.MOTION_PATH_CUSTOM_ORIGIN], action_tl_frame_motion_path, "v28motionpathcustomorigin")
	tab_next()
	if (tl_edit.value[e_value.MOTION_PATH_CUSTOM_ORIGIN])
	{
		motion_path_edit_vid = e_value.MOTION_PATH_ORIGIN_BENT_HALF
		tab_control_switch()
		draw_switch("motionpathoriginbenthalf", dx, dy, tl_edit.value[e_value.MOTION_PATH_ORIGIN_BENT_HALF], action_tl_frame_motion_path, "v28motionpathoriginbenthalf")
		tab_next()
		if (tab.constraints.motion_path_origin_tbx_init != true)
		{
			for (var i = 0; i < 3; i++)
				tab.constraints.tbx_motion_path_origin[i] = new_textbox_ndecimals()
			tab.constraints.motion_path_origin_tbx_init = true
		}
		for (var j = X; j <= Z; j++)
		{
			axis_edit = j
			motion_path_edit_vid = e_value.MOTION_PATH_ORIGIN_X + j
			tab_control_dragger()
			draw_dragger("motionpathorigin" + string(j), dx, dy, dragger_width, tl_edit.value[e_value.MOTION_PATH_ORIGIN_X + j], 0.1, -no_limit, no_limit, 0, snap_min, tab.constraints.tbx_motion_path_origin[j], action_tl_frame_motion_path, null, true, false)
			tab_next()
		}
	}
	tab_collapse_end()
}
