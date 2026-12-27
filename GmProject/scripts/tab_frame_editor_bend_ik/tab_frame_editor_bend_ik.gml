/// tab_frame_editor_bend_ik()
/// @desc v23 Bend inverse kinematics dropdown (MICB-style):
/// target timeline + influence + offset XYZ. Only body parts
/// with a bend part. Evaluation: tl_update_bend_ik_constraint()
/// in tl_update_matrix. Values keyframable (target/influence/
/// offset can switch mid-animation; Ctrl+Z refresh via
/// tl_update_values like copy constraints).

function tab_frame_editor_bend_ik()
{
	if (tl_edit.type != e_tl_type.BODYPART || !tl_edit.value_type[e_value_type.TRANSFORM_BEND] || tl_edit.model_part = null || tl_edit.model_part.bend_part = null)
		return 0
	
	tab_control_switch()
	draw_button_collapse("bendik", collapse_map[?"bendik"], null, true, "frameeditorbendik", "frameeditorbendiktip")
	tab_next()
	
	if (!collapse_map[?"bendik"])
		return 0
	tab_collapse_start()
	
	// Lazy textboxes (same pattern as copy-constraint tbx init)
	if (tab.constraints.bend_ik_tbx_init != true)
	{
		tab.constraints.tbx_bend_ik_influence = new_textbox_integer()
		tab.constraints.tbx_bend_ik_influence.suffix = "%"
		for (var i = 0; i < 3; i++)
		{
			tab.constraints.tbx_bend_ik_offset[i] = new_textbox_ndecimals()
			tab.constraints.tbx_bend_ik_offset[i].suffix = "°"
		}
		tab.constraints.bend_ik_tbx_init = true
	}
	
	// Target
	var text;
	if (tl_edit.value[e_value.BEND_IK_TARGET] != null && instance_exists(tl_edit.value[e_value.BEND_IK_TARGET]))
		text = tl_edit.value[e_value.BEND_IK_TARGET].display_name
	else
		text = text_get("listnone")
	tab_control_menu()
	draw_button_menu("frameeditorbendiktarget", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[e_value.BEND_IK_TARGET], text, action_tl_frame_bend_ik_target)
	tab_next()
	
	// Influence
	tab_control_meter()
	draw_meter("frameeditorbendikinfluence", dx, dy, dw, round(tl_edit.value[e_value.BEND_IK_INFLUENCE] * 100), 0, 100, 100, 1, tab.constraints.tbx_bend_ik_influence, action_tl_frame_bend_ik_influence)
	tab_next()
	
	// Offset X/Y/Z
	for (var j = X; j <= Z; j++)
	{
		axis_edit = j
		tab_control_dragger()
		var _suffix = "x"
		if (j = Y) _suffix = "y"
		if (j = Z) _suffix = "z"
		draw_dragger("frameeditorbendikoffset" + _suffix, dx, dy, dragger_width, tl_edit.value[e_value.BEND_IK_OFFSET_X + j], 0.1, -no_limit, no_limit, 0, snap_min, tab.constraints.tbx_bend_ik_offset[j], action_tl_frame_bend_ik_offset, null, true, tl_edit.value[e_value.BEND_IK_TARGET] = null)
		tab_next()
	}
	
	bake_constraint_dropdown("bendik", tl_edit.value[e_value.BEND_IK_TARGET] != null)
	tab_collapse_end()
}
