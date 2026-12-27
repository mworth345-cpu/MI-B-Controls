/// tab_frame_editor_look_at()
/// @desc v24 Look-at constraint dropdown (Brooks): target +
/// blend + offset XYZ, Bake & Remove button. Evaluation:
/// tl_update_look_at_constraint() in tl_update_matrix.

function tab_frame_editor_look_at()
{
	if (!tl_edit.value_type[e_value_type.TRANSFORM_ROT] || tl_edit.type = e_tl_type.PATH_POINT)
		return 0
	
	tab_control_switch()
	draw_button_collapse("lookat", collapse_map[?"lookat"], null, true, "frameeditorlookat", "frameeditorlookattip")
	tab_next()
	
	if (!collapse_map[?"lookat"])
		return 0
	tab_collapse_start()
	
	if (tab.constraints.look_at_tbx_init != true)
	{
		tab.constraints.tbx_look_at_blend = new_textbox_integer()
		tab.constraints.tbx_look_at_blend.suffix = "%"
		for (var i = 0; i < 3; i++)
		{
			tab.constraints.tbx_look_at_offset[i] = new_textbox_ndecimals()
			tab.constraints.tbx_look_at_offset[i].suffix = "°"
		}
		tab.constraints.look_at_tbx_init = true
	}
	
	var text;
	if (tl_edit.value[e_value.LOOK_AT_TARGET] != null && instance_exists(tl_edit.value[e_value.LOOK_AT_TARGET]))
		text = tl_edit.value[e_value.LOOK_AT_TARGET].display_name
	else
		text = text_get("listnone")
	tab_control_menu()
	draw_button_menu("frameeditorlookattarget", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[e_value.LOOK_AT_TARGET], text, action_tl_frame_look_at_target)
	tab_next()
	
	tab_control_meter()
	draw_meter("frameeditorlookatblend", dx, dy, dw, round(tl_edit.value[e_value.LOOK_AT_BLEND] * 100), 0, 100, 100, 1, tab.constraints.tbx_look_at_blend, action_tl_frame_look_at_blend)
	tab_next()
	
	for (var j = X; j <= Z; j++)
	{
		axis_edit = j
		tab_control_dragger()
		var _suffix = "x"
		if (j = Y) _suffix = "y"
		if (j = Z) _suffix = "z"
		draw_dragger("frameeditorlookatoffset" + _suffix, dx, dy, dragger_width, tl_edit.value[e_value.LOOK_AT_OFFSET_X + j], 0.1, -no_limit, no_limit, 0, snap_min, tab.constraints.tbx_look_at_offset[j], action_tl_frame_look_at_offset, null, true, tl_edit.value[e_value.LOOK_AT_TARGET] = null)
		tab_next()
	}
	
	bake_constraint_dropdown("lookat", tl_edit.value[e_value.LOOK_AT_TARGET] != null)
	tab_collapse_end()
}
