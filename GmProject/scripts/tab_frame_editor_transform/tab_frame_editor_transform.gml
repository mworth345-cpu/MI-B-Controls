/// tab_frame_editor_transform()

function tab_frame_editor_transform()
{
	dy -= 8
	
	var taby;
	
	// Position
	taby = dy
	microani_set("tabposition", null, false, false, false)
	tab_frame_editor_position()
	microani_set("tabposition", null, false, false, false)
	microani_update(app_mouse_box(dx, taby, dw, dy - taby) && content_mouseon, false, false)
	
	// Rotation
	taby = dy
	microani_set("tabrotation", null, false, false, false)
	tab_frame_editor_rotation()
	microani_set("tabrotation", null, false, false, false)
	microani_update(app_mouse_box(dx, taby, dw, dy - taby) && content_mouseon, false, false)
	
	// Scale
	taby = dy
	microani_set("tabscale", null, false, false, false)
	tab_frame_editor_scale()
	microani_set("tabscale", null, false, false, false)
	microani_update(app_mouse_box(dx, taby, dw, dy - taby) && content_mouseon, false, false)
	
	// Bend
	taby = dy
	microani_set("tabbend", null, false, false, false)
	tab_frame_editor_bend()
	microani_set("tabbend", null, false, false, false)
	microani_update(app_mouse_box(dx, taby, dw, dy - taby) && content_mouseon, false, false)
	
	// Path point settings
	tab_frame_editor_path_point()
	
	// Copy Transform (v17)
	tab_frame_editor_copy_transform()
}

/// tab_frame_editor_copy_transform()
/// @desc v17 Copy Transform controls: channel checkboxes (paste-time
/// filters), Local/World mode, Mirror X/Y/Z, Copy/Paste buttons and
/// the buffer label. Logic in action_copy_transform.
function tab_frame_editor_copy_transform()
{
	draw_label(text_get("frameeditorcopytransform"), dx, dy + 12, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
	dy += 26

	// Buffer label, or the shortcut hint when nothing is copied
	var label = copy_transform_label;
	if (label = "")
		label = "Ctrl+Shift+C copy, Ctrl+Shift+V paste"
	tab_control_switch()
	draw_label(string_limit(label, dw), dx, dy + (ui_small_height / 2), fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_label)
	tab_next()

	// Channel checkboxes
	tab_control_switch()
	if (draw_checkbox("frameeditorcopytransformpos", dx, dy, copy_transform_use[0], null))
		copy_transform_use[0] = !copy_transform_use[0]
	if (draw_checkbox("frameeditorcopytransformrot", dx + (dw / 4), dy, copy_transform_use[1], null))
		copy_transform_use[1] = !copy_transform_use[1]
	if (draw_checkbox("frameeditorcopytransformsca", dx + (dw / 2), dy, copy_transform_use[2], null))
		copy_transform_use[2] = !copy_transform_use[2]
	if (draw_checkbox("frameeditorcopytransformbend", dx + (dw * 3 / 4), dy, copy_transform_use[3], null))
		copy_transform_use[3] = !copy_transform_use[3]
	tab_next()

	// Local / World mode
	tab_control(ui_px(32))
	if (draw_button_label("frameeditorcopytransformlocal", dx, dy, (dw / 2) - 4, null, copy_transform_world ? e_button.SECONDARY : e_button.PRIMARY))
		copy_transform_world = false
	if (draw_button_label("frameeditorcopytransformworld", dx + (dw / 2) + 4, dy, (dw / 2) - 4, null, copy_transform_world ? e_button.PRIMARY : e_button.SECONDARY))
		copy_transform_world = true
	tab_next()

	// Mirror toggles, off by default, applied on paste
	tab_control_switch()
	draw_label(text_get("frameeditorcopytransformmirror"), dx, dy + (ui_small_height / 2), fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
	if (draw_checkbox("frameeditorcopytransformmirrorx", dx + (dw / 4), dy, copy_transform_mirror[X], null))
		copy_transform_mirror[X] = !copy_transform_mirror[X]
	if (draw_checkbox("frameeditorcopytransformmirrory", dx + (dw / 2), dy, copy_transform_mirror[Y], null))
		copy_transform_mirror[Y] = !copy_transform_mirror[Y]
	if (draw_checkbox("frameeditorcopytransformmirrorz", dx + (dw * 3 / 4), dy, copy_transform_mirror[Z], null))
		copy_transform_mirror[Z] = !copy_transform_mirror[Z]
	tab_next()

	// Copy / Paste
	tab_control(ui_px(32))
	if (draw_button_label("frameeditorcopytransformcopy", dx, dy, (dw / 2) - 4, icons.COPY, e_button.SECONDARY))
		copy_transform_copy()
	if (draw_button_label("frameeditorcopytransformpaste", dx + (dw / 2) + 4, dy, (dw / 2) - 4, icons.PASTE, e_button.SECONDARY, null, e_anchor.LEFT, copy_transform_buffer = null))
		copy_transform_paste()
	tab_next()
}
