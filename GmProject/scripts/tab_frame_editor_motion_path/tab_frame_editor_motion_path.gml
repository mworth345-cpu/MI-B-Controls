/// tab_frame_editor_motion_path()
/// @desc v30 (Brooks): motion path per object in object properties
/// (Appearance section). v93: "Show motion path" toggle sits on
/// the section header line (stock collapse-with-switch pattern);
/// controls below hidden while off or collapsed. Order: path
/// colour (no group label), Frame numbers dropdown (Show unkeyed
/// frames + tag filter inside, hidden while numbers off), Frames
/// in range (name + slider only, no group label), Custom origin
/// dropdown last.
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
	draw_button_collapse("motionpath", collapse_map[?"motionpath"], action_tl_frame_motion_path_on, tl_edit.value[e_value.MOTION_PATH], "v28motionpathon", "v28motionpathstip")
	tab_next()
	if (!collapse_map[?"motionpath"])
		return 0
	tab_collapse_start()
	if (!tl_edit.value[e_value.MOTION_PATH])
	{
		tab_collapse_end()
		return 0
	}
	// Dropdown settings (only when on)
	tab_control_color()
	draw_button_color("v28motionpathcolor", dx, dy, dw, tl_edit.value[e_value.MOTION_PATH_COLOR], make_color_rgb(230, 110, 40), false, action_tl_frame_motion_path_color)
	tab_next()
	tab_control_switch()
	draw_switch("v28motionpathframenumbers", dx, dy, tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS], action_tl_frame_motion_path_frame_numbers)
	tab_next()
	if (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS])
	{
		// v93 (Brooks): "Show unkeyed frames" replaces "Only show
		// keyed frames", off by default so only keyed numbers show.
		// Stored value stays MOTION_PATH_KEYED_ONLY (inverted here
		// and in the action) so existing projects keep their exact
		// behaviour; see tl_value_default/project_load_timeline.
		tab_control_switch()
		draw_switch("v28motionpathshowunkeyed", dx, dy, !tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY], action_tl_frame_motion_path_keyed_only)
		tab_next()
		// v40 (Brooks): filter frame numbers by keyframe colour
		// tag. All + the same 5 tag swatches as Keyframe settings
		// (red/yellow/green/blue/purple); picking a tag shows only
		// numbers at keyframes with that tag. Stored value is the
		// KEYFRAME_TAG value to match (0 = all).
		draw_label(text_get("v28motionpathframenumbertag"), dx, dy + 12, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
		dy += 26
		tab_control(20)
		var tag_accents = [0, 2, 3, 6, 7];
		var curfilter = tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBER_TAG];
		for (var ti = -1; ti < 5; ti++)
		{
			var px = dx + (24 * (ti + 1));
			var tagval = (ti < 0 ? 0 : tag_accents[ti] + 1);
			if (ti < 0)
			{
				draw_outline(px + 1, dy + 1, 18, 18, 1, c_border, a_border)
				draw_label(text_get("v28motionpathframenumbertagallshort"), px + 10, dy + 10, fa_center, fa_middle, c_text_secondary, a_text_secondary, font_caption)
			}
			else
				draw_box(px, dy, 20, 20, false, setting_theme.accent_list[tag_accents[ti]], 1)
			if (curfilter = tagval)
				draw_outline(px, dy, 20, 20, 2, c_white, 1)
			if (content_mouseon && app_mouse_box(px, dy, 20, 20))
			{
				mouse_cursor = cr_handpoint
				tip_set(text_get(ti < 0 ? "v28motionpathframenumbertagall" : "contextmenucolor" + string(tag_accents[ti])), px, dy, 20, 20)
				if (mouse_left_pressed)
					action_tl_frame_motion_path_frame_number_tag(tagval)
			}
		}
		tab_next()
	}
	tab_control_switch()
	draw_switch("v28motionpathrange", dx, dy, tl_edit.value[e_value.MOTION_PATH_RANGE], action_tl_frame_motion_path_range)
	tab_next()
	if (tl_edit.value[e_value.MOTION_PATH_RANGE])
	{
		tab_control_dragger()
		draw_dragger("v28motionpathrangeframes", dx, dy, dragger_width, tl_edit.value[e_value.MOTION_PATH_RANGE_FRAMES], 1, 1, 10000, 24, 1, tab.appearance.tbx_motion_path_range, action_tl_frame_motion_path_range_frames, null, true, false)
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
