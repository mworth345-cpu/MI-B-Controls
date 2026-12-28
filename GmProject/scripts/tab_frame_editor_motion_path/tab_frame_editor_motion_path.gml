/// tab_frame_editor_motion_path()
/// @desc v30 (Brooks): motion path per object in object properties
/// (Appearance section). Toggle on top; dropdown (colour, frame
/// numbers, within-range, custom origin cursor) hidden when off.
/// Label keys need the "v28" prefix (language file nests them under
/// "v28/", flattened to v28<name>); unprefixed names showed
/// "<No text found ...>". Each control has its own action script:
/// the colour picker is asynchronous, so the v29 shared global
/// value-id was overwritten before the pick landed.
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
	tab_control_switch()
	draw_switch("v28motionpathon", dx, dy, tl_edit.value[e_value.MOTION_PATH], action_tl_frame_motion_path_on)
	tab_next()
	if (!tl_edit.value[e_value.MOTION_PATH])
	{
		tab_collapse_end()
		return 0
	}
	// Dropdown settings (only when on)
	tab_control_color()
	draw_button_color("v28motionpathcolor", dx, dy, dw, tl_edit.value[e_value.MOTION_PATH_COLOR], make_color_rgb(45, 212, 191), false, action_tl_frame_motion_path_color)
	tab_next()
	tab_control_switch()
	draw_switch("v28motionpathframenumbers", dx, dy, tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS], action_tl_frame_motion_path_frame_numbers)
	tab_next()
	tab_control_switch()
	draw_switch("v28motionpathrange", dx, dy, tl_edit.value[e_value.MOTION_PATH_RANGE], action_tl_frame_motion_path_range)
	tab_next()
	if (tl_edit.value[e_value.MOTION_PATH_RANGE])
	{
		tab_control_dragger()
		draw_dragger("v28motionpathrangeframes", dx, dy, dragger_width, tl_edit.value[e_value.MOTION_PATH_RANGE_FRAMES], 1, 1, 10000, 24, 1, tab.appearance.tbx_motion_path_range, action_tl_frame_motion_path_range_frames, null, true, false)
		tab_next()
		// v39 (Brooks): within-range sub-option -- only the
		// object's keyed frames get path points.
		tab_control_switch()
		draw_switch("v28motionpathkeyedonly", dx, dy, tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY], action_tl_frame_motion_path_keyed_only)
		tab_next()
	}
	tab_control_switch()
	draw_switch("v28motionpathcustomorigin", dx, dy, tl_edit.value[e_value.MOTION_PATH_CUSTOM_ORIGIN], action_tl_frame_motion_path_custom_origin)
	tab_next()
	if (tl_edit.value[e_value.MOTION_PATH_CUSTOM_ORIGIN])
	{
		tab_control_switch()
		draw_switch("v28motionpathoriginbenthalf", dx, dy, tl_edit.value[e_value.MOTION_PATH_ORIGIN_BENT_HALF], action_tl_frame_motion_path_origin_bent_half)
		tab_next()
		axis_edit = X
		tab_control_dragger()
		draw_dragger("v28motionpathorigin0", dx, dy, dragger_width, tl_edit.value[e_value.MOTION_PATH_ORIGIN_X], 0.1, -no_limit, no_limit, 0, snap_min, tab.appearance.tbx_motion_path_origin[0], action_tl_frame_motion_path_origin_x, null, true, false)
		tab_next()
		axis_edit = Y
		tab_control_dragger()
		draw_dragger("v28motionpathorigin1", dx, dy, dragger_width, tl_edit.value[e_value.MOTION_PATH_ORIGIN_Y], 0.1, -no_limit, no_limit, 0, snap_min, tab.appearance.tbx_motion_path_origin[1], action_tl_frame_motion_path_origin_y, null, true, false)
		tab_next()
		axis_edit = Z
		tab_control_dragger()
		draw_dragger("v28motionpathorigin2", dx, dy, dragger_width, tl_edit.value[e_value.MOTION_PATH_ORIGIN_Z], 0.1, -no_limit, no_limit, 0, snap_min, tab.appearance.tbx_motion_path_origin[2], action_tl_frame_motion_path_origin_z, null, true, false)
		tab_next()
	}
	tab_collapse_end()
}
