/// tab_frame_editor_limit()
/// @desc v23 Limit constraint dropdown (Brooks): per-axis
/// enable + minimum/maximum for Position, Rotation, Scale and
/// Bend. Evaluated LAST in tl_update_matrix, on top of Copy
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
	tab_control_checkbox()
	for (var i = X; i <= Z; i++)
	{
		axis_edit = i
		var _suffix = "x"
		if (i = Y) _suffix = "y"
		if (i = Z) _suffix = "z"
		draw_checkbox(label + _suffix, dx + i * dw/3, dy, tl_edit.value[base + i], enablescript)
	}
	tab_next()
	for (var j = X; j <= Z; j++)
	{
		axis_edit = j
		var _suffix2 = "x"
		if (j = Y) _suffix2 = "y"
		if (j = Z) _suffix2 = "z"
		tab_control_dragger()
		draw_dragger(label + "min" + _suffix2, dx, dy, dragger_width, tl_edit.value[base + 3 + j], 0.1, -no_limit, no_limit, mindefault, snap_min, tab.constraints.tbx_limit_min[group * 3 + j], minscript)
		tab_next()
	}
	for (var k = X; k <= Z; k++)
	{
		axis_edit = k
		var _suffix3 = "x"
		if (k = Y) _suffix3 = "y"
		if (k = Z) _suffix3 = "z"
		tab_control_dragger()
		draw_dragger(label + "max" + _suffix3, dx, dy, dragger_width, tl_edit.value[base + 6 + k], 0.1, -no_limit, no_limit, maxdefault, snap_min, tab.constraints.tbx_limit_max[group * 3 + k], maxscript)
		tab_next()
	}
	tab_collapse_end()
	return 0
}
