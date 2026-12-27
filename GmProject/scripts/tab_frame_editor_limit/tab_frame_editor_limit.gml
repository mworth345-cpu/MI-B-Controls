/// tab_frame_editor_limit()
/// @desc v23 Limit constraint (Brooks): dropdown per transform
/// (Position/Rotation/Scale/Bend, approved preview 2026-12-27);
/// inside, one row per axis: enable checkbox X/Y/Z + Min and
/// Max draggers side by side, dimmed/disabled while unchecked. Evaluated LAST in tl_update_matrix, on top of Copy
/// Transform, Drivers and Bend IK, so those cannot push the
/// object past the limit. Keyframable; Bake & Remove disables
/// every limit axis for stock-compatible export.

function tab_frame_editor_limit()
{
	if (!tl_edit.value_type[e_value_type.TRANSFORM_POS] || tl_edit.type = e_tl_type.PATH_POINT)
		return 0
	tab_control_switch()
	draw_button_collapse("limit", collapse_map[?"limit"], null, true, "frameeditorlimit", "frameeditorlimittip")
	tab_next()
	if (!collapse_map[?"limit"])
		return 0
	tab_collapse_start()
	if (tab.constraints.limit_tbx_init != true)
	{
		for (var i = 0; i < 12; i++)
		{
			tab.constraints.tbx_limit_min[i] = new_textbox_ndecimals()
			tab.constraints.tbx_limit_max[i] = new_textbox_ndecimals()
		}
		tab.constraints.tbx_limit_min[3].suffix = "°"
		tab.constraints.tbx_limit_min[4].suffix = "°"
		tab.constraints.tbx_limit_min[5].suffix = "°"
		tab.constraints.tbx_limit_max[3].suffix = "°"
		tab.constraints.tbx_limit_max[4].suffix = "°"
		tab.constraints.tbx_limit_max[5].suffix = "°"
		tab.constraints.tbx_limit_min[9].suffix = "°"
		tab.constraints.tbx_limit_min[10].suffix = "°"
		tab.constraints.tbx_limit_min[11].suffix = "°"
		tab.constraints.tbx_limit_max[9].suffix = "°"
		tab.constraints.tbx_limit_max[10].suffix = "°"
		tab.constraints.tbx_limit_max[11].suffix = "°"
		tab.constraints.limit_tbx_init = true
	}
	tab_frame_editor_limit_group("limitpos", "frameeditorlimitpos", 0, action_tl_frame_limit_pos_enable, action_tl_frame_limit_pos_min, action_tl_frame_limit_pos_max, -1000, 1000)
	tab_frame_editor_limit_group("limitrot", "frameeditorlimitrot", 1, action_tl_frame_limit_rot_enable, action_tl_frame_limit_rot_min, action_tl_frame_limit_rot_max, -180, 180)
	tab_frame_editor_limit_group("limitscale", "frameeditorlimitscale", 2, action_tl_frame_limit_scale_enable, action_tl_frame_limit_scale_min, action_tl_frame_limit_scale_max, -1000, 1000)
	tab_frame_editor_limit_group("limitbend", "frameeditorlimitbend", 3, action_tl_frame_limit_bend_enable, action_tl_frame_limit_bend_min, action_tl_frame_limit_bend_max, -180, 180)
	var _lim_active = false;
	for (var lg = 0; lg < 4; lg++)
	{
		var _lbase = e_value.LIMIT_POS_ENABLE_X + lg * 9;
		if (tl_edit.value[_lbase] || tl_edit.value[_lbase + 1] || tl_edit.value[_lbase + 2])
			_lim_active = true
	}
	bake_constraint_dropdown("limit", _lim_active)
	tab_collapse_end()
}

function tab_frame_editor_limit_group(name, label, group, enablescript, minscript, maxscript, mindefault, maxdefault)
{
	var base = e_value.LIMIT_POS_ENABLE_X + group * 9;
	if (!ds_map_exists(collapse_map, name))
		collapse_map[?name] = (tl_edit.value[base] || tl_edit.value[base + 1] || tl_edit.value[base + 2])
	tab_control_switch()
	draw_button_collapse(name, collapse_map[?name], null, true, label)
	tab_next()
	if (!collapse_map[?name])
		return 0
	tab_collapse_start()
	// One row per axis (approved preview): [checkbox X] [Min ..] [Max ..]
	var checkw = ui_px(52);
	var halfw = (dw - checkw - ui_px(8)) / 2;
	var capw = ui_px(30);
	var fieldw = halfw - capw - ui_px(4);
	for (var i = X; i <= Z; i++)
	{
		var _suffix = "x"
		if (i = Y) _suffix = "y"
		if (i = Z) _suffix = "z"
		var enabled = tl_edit.value[base + i];
		tab_control_dragger()
		axis_edit = i
		draw_checkbox(label + _suffix, dx, dy, enabled, enablescript)
		axis_edit = i
		draw_dragger(label + "min" + _suffix, dx + checkw, dy, fieldw, tl_edit.value[base + 3 + i], 0.1, -no_limit, no_limit, mindefault, snap_min, tab.constraints.tbx_limit_min[group * 3 + i], minscript, capw, true, !enabled)
		axis_edit = i
		draw_dragger(label + "max" + _suffix, dx + checkw + halfw, dy, fieldw, tl_edit.value[base + 6 + i], 0.1, -no_limit, no_limit, maxdefault, snap_min, tab.constraints.tbx_limit_max[group * 3 + i], maxscript, capw, true, !enabled)
		tab_next()
	}
	tab_collapse_end()
	return 0
}
