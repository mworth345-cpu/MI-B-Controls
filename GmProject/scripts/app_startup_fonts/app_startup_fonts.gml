/// app_startup_fonts()
/// v9 UI metrics scaling: the window surface/mouse/layout are always
/// physical pixels (one coordinate space, see AppHandler). The UI
/// scale factor multiplies the UI metrics themselves instead: panel
/// widths, row heights, font sizes, padding, header/timeline heights.
/// Fonts are re-rasterised at the scaled point size (fractional pt,
/// see Font.cpp), so text stays crisp native text at every scale -
/// no bitmap surface is ever resampled.

function app_startup_fonts()
{
	ui_scale = 1
	ui_scale_applied = 0 // forces first font load in ui_metrics_apply
	ui_label_height = 9
	ui_button_padding = 24
	ui_button_icon_padding = 52
	ui_dragger_width = 74
	ui_shadow_size = 5
	font_subheading = -1
	font_label = -1
	font_value = -1
	font_digits = -1
	font_caption = -1
	font_button = -1
	font_upgrade = -1
	font_heading = -1
	font_body_big = -1
	font_heading_big = -1
	font_motion_path_number = -1 // v89: dedicated motion-path frame-number font
	ui_metrics_apply(1)
}

/// ui_px(value)
/// @arg value  A 100%-scale metric in pixels.
/// Returns the metric at the current UI scale, rounded to whole
/// physical pixels (never below 1 for a positive metric).
function ui_px(value)
{
	if (value <= 0)
		return 0
	return max(1, round(value * ui_scale))
}

/// ui_metrics_apply(scale)
/// @arg scale  UI scale factor, clamped to the honest 70-125% range.
/// Sets every central metric from the factor and reloads the UI fonts
/// at scaled sizes when the factor actually changed. Panel sizes stay
/// saved in 100% units; panel_area_draw scales them per frame, so
/// returning to 100% restores the exact previous layout.
function ui_metrics_apply(scale)
{
	ui_scale = clamp(scale, 0.7, 1.25)
	ui_label_height = max(6, round(9 * ui_scale))
	ui_button_padding = ui_px(24)
	ui_button_icon_padding = ui_px(52)
	ui_dragger_width = ui_px(74)
	ui_shadow_size = max(2, round(5 * ui_scale))
	toolbar_size = ui_px(28)

	if (ui_scale != ui_scale_applied)
	{
		ui_scale_applied = ui_scale
		ui_fonts_load()
	}
}

/// ui_fonts_load()
/// (Re)creates the UI fonts at ui_scale point sizes. Old fonts are
/// deleted only after their replacements exist.
function ui_fonts_load()
{
	var old_subheading, old_label, old_value, old_digits, old_caption, old_button;
	var old_upgrade, old_heading, old_body_big, old_heading_big, old_motion_path_number;
	old_subheading = font_subheading
	old_label = font_label
	old_value = font_value
	old_digits = font_digits
	old_caption = font_caption
	old_button = font_button
	old_upgrade = font_upgrade
	old_heading = font_heading
	old_body_big = font_body_big
	old_heading_big = font_heading_big
	old_motion_path_number = font_motion_path_number

	font_subheading = font_add(fonts_directory + "rubik_medium.ttf", 8.5 * ui_scale, false, false, 32, 1024)
	font_label = font_add(fonts_directory + "noto_bold.ttf", 9 * ui_scale, false, false, 32, 1024)
	font_value = font_add(fonts_directory + "noto_regular.ttf", 9 * ui_scale, false, false, 32, 1024)
	font_digits = font_add(fonts_directory + "notomono_regular.ttf", 9 * ui_scale, false, false, 32, 1024)
	font_caption = font_add(fonts_directory + "noto_regular.ttf", 8 * ui_scale, false, false, 32, 1024)
	font_button = font_add(fonts_directory + "rubik_medium.ttf", 9.5 * ui_scale, false, false, 32, 1024)

	// Special-case fonts
	font_upgrade = font_add(fonts_directory + "noto_regular.ttf", 18 * ui_scale, false, false, 32, 1024)
	font_heading = font_add(fonts_directory + "rubik_medium.ttf", 10 * ui_scale, false, false, 32, 1024)
	font_body_big = font_add(fonts_directory + "noto_regular.ttf", 12 * ui_scale, false, false, 32, 1024)
	font_heading_big = font_add(fonts_directory + "rubik_medium.ttf", 13 * ui_scale, false, false, 32, 1024)
	// v89 (Brooks): motion-path numbers at the biggest size the
	// 0.5-3x setting can ask for (caption 8pt x 3), always scaled
	// down when drawn, so they stay crisp instead of stretching
	// the tiny caption font up.
	font_motion_path_number = font_add(fonts_directory + "noto_regular.ttf", 24 * ui_scale, false, false, 32, 1024)

	if (font_exists(old_subheading)) font_delete(old_subheading)
	if (font_exists(old_label)) font_delete(old_label)
	if (font_exists(old_value)) font_delete(old_value)
	if (font_exists(old_digits)) font_delete(old_digits)
	if (font_exists(old_caption)) font_delete(old_caption)
	if (font_exists(old_button)) font_delete(old_button)
	if (font_exists(old_upgrade)) font_delete(old_upgrade)
	if (font_exists(old_heading)) font_delete(old_heading)
	if (font_exists(old_body_big)) font_delete(old_body_big)
	if (font_exists(old_heading_big)) font_delete(old_heading_big)
	if (font_exists(old_motion_path_number)) font_delete(old_motion_path_number)
}
