/// tab_frame_editor_rotation()

function tab_frame_editor_rotation()
{
	if (!tl_edit.value_type[e_value_type.TRANSFORM_ROT])
		return 0
	
	context_menu_group_temp = e_context_group.ROTATION
	tab_frame_editor_buttons()
	draw_label(text_get("frameeditorrotation"), dx, dy + 12, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
	
	// v22 Mirror-values button, top-right just left of the hover
	// copy/paste/reset cluster (which occupies the last 80px).
	draw_set_font(font_label)
	var mirrorlabel = text_get("v22rotationmirror");
	var mirrorx = dx + dw - 108;
	if (mirrorx - 4 - string_width(mirrorlabel) > dx + string_width(text_get("frameeditorrotation")) + 8)
		draw_label(mirrorlabel, mirrorx - 4, dy + 12, fa_right, fa_middle, c_text_secondary, a_text_secondary, font_label)
	if (draw_button_icon("frameeditorrotationmirror", mirrorx, dy, 24, 24, false, icons.MIRROR_HORIZONTALLY, null, false, "v22rotationmirrortip"))
		action_tl_frame_rot_mirror()
	dy += 26
	
	var snapval = (dragger_snap ? setting_snap_size_rotation : snap_min);
	var def;
	
	if (tl_edit.type = e_tl_type.CAMERA)
		def = point3D(0, 0, 0)
	else
		def = point3D(tl_edit.value_default[e_value.ROT_X], tl_edit.value_default[e_value.ROT_Y], tl_edit.value_default[e_value.ROT_Z])
	
	// Wheels
	if (!app.panel_compact)
	{
		tab_control_wheel()
		axis_edit = X
		draw_wheel("frameeditorrotationxwheel", floor(dx + dw/6), dy + 24, c_axisred, tl_edit.value[e_value.ROT_X], -no_limit, no_limit, def[X], snapval, tab.transform.tbx_rot_x, action_tl_frame_rot)
	
		axis_edit = (setting_z_is_up ? Y : Z)
		draw_wheel("frameeditorrotationywheel", floor(dx + dw/2), dy + 24, c_axisgreen, tl_edit.value[e_value.ROT_X + axis_edit], -no_limit, no_limit, def[X + axis_edit], snapval, tab.transform.tbx_rot_y, action_tl_frame_rot)
	
		axis_edit = (setting_z_is_up ? Z : Y)
		draw_wheel("frameeditorrotationzwheel", floor(dx + dw - dw/6), dy + 24, c_axisblue, tl_edit.value[e_value.ROT_X + axis_edit], -no_limit, no_limit, def[X + axis_edit], snapval, tab.transform.tbx_rot_z, action_tl_frame_rot)
		tab_next()
	}
	
	// Textboxes
	axis_edit = X
	textfield_group_add("frameeditorrotationx", tl_edit.value[e_value.ROT_X], def[X], action_tl_frame_rot, axis_edit, tab.transform.tbx_rot_x)
	
	axis_edit = (setting_z_is_up ? Y : Z)
	textfield_group_add("frameeditorrotationy", tl_edit.value[e_value.ROT_X + axis_edit], def[X + axis_edit], action_tl_frame_rot, axis_edit, tab.transform.tbx_rot_y)
	
	axis_edit = (setting_z_is_up ? Z : Y)
	textfield_group_add("frameeditorrotationz", tl_edit.value[e_value.ROT_X + axis_edit], def[X + axis_edit], action_tl_frame_rot, axis_edit, tab.transform.tbx_rot_z)
	
	tab_control_textfield_group(false)
	draw_textfield_group("frameeditorrotation", dx, dy, dw, 0.1, -no_limit, no_limit, snapval, false, true, 1)
	tab_next()
	
	context_menu_group_temp = null
}

/// action_tl_frame_rot_mirror()
/// @desc v22: mirror rotation values across the YZ plane (left-right
/// mirror): ROT_X is kept, ROT_Y and ROT_Z are negated. This is the
/// same rule the v17 mirror-X paste used for ROT (component i negates
/// when exactly one of the other two axes is mirrored), applied to the
/// stored values regardless of the Z-up display swap. Applies to the
/// selected timelines / selected keyframes exactly like editing the
/// rotation fields, as ONE undo entry (combine off, own par_script so
/// a following rotation drag cannot merge into it).
function action_tl_frame_rot_mirror()
{
	tl_value_set_start(action_tl_frame_rot_mirror, false)
	tl_value_set(e_value.ROT_Y, -1, false, true)
	tl_value_set(e_value.ROT_Z, -1, false, true)
	tl_value_set_done()
}
