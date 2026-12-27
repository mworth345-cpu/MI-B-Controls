/// tab_frame_editor_copy_constraint()
/// @desc v19: live Copy Position/Rotation/Scale constraints (MICB-style).
/// Each channel: target timeline, X/Y/Z toggles, offset (pos/rot),
/// blend %. Values are keyframable, so target/axes/blend can switch
/// mid-animation. Evaluation: tl_update_copy_constraints().

function tab_frame_editor_copy_constraint()
{
	if (!tl_edit.value_type[e_value_type.TRANSFORM_POS] || tl_edit.type = e_tl_type.PATH_POINT)
		return 0

	tab_control_switch()
	draw_button_collapse("copytransformconstraint", collapse_map[?"copytransformconstraint"], null, true, "frameeditorcopytransformconstraint", "frameeditorcopytransformconstrainttip")
	tab_next()

	if (!collapse_map[?"copytransformconstraint"])
		return 0
	tab_collapse_start()

	// --- Copy position ---
	tab_frame_editor_copy_channel("frameeditorcopypos", e_value.POS_TARGET, e_value.COPY_POS_X, action_tl_frame_copy_pos_target, action_tl_frame_copy_pos)
	tab_control_checkbox()
	draw_checkbox("frameeditorcopyposchild", dx, dy, tl_edit.value[e_value.COPY_POS_CHILD], action_tl_frame_copy_pos_child)
	draw_checkbox("frameeditorcopyposbend", dx + dw/2, dy, tl_edit.value[e_value.COPY_POS_BEND], action_tl_frame_copy_pos_bend)
	tab_next()
	tab_frame_editor_copy_offsets("frameeditorcopyposoffset", e_value.COPY_POS_OFFSET_X, action_tl_frame_copy_pos_offset, tab.constraints.tbx_copy_pos_offset, false)
	tab_control_meter()
	draw_meter("frameeditorcopyposblend", dx, dy, dw, round(tl_edit.value[e_value.COPY_POS_BLEND] * 100), 0, 100, 100, 1, tab.constraints.tbx_copy_blend[0], action_tl_frame_copy_pos_blend)
	tab_next()

	// --- Copy rotation ---
	tab_frame_editor_copy_channel("frameeditorcopyrot", e_value.ROT_TARGET, e_value.COPY_ROT_X, action_tl_frame_copy_rot_target, action_tl_frame_copy_rot)
	tab_control_checkbox()
	draw_checkbox("frameeditorcopyrotbend", dx, dy, tl_edit.value[e_value.COPY_ROT_BEND], action_tl_frame_copy_rot_bend)
	tab_next()
	tab_frame_editor_copy_offsets("frameeditorcopyrotoffset", e_value.COPY_ROT_OFFSET_X, action_tl_frame_copy_rot_offset, tab.constraints.tbx_copy_rot_offset, true)
	tab_control_meter()
	draw_meter("frameeditorcopyrotblend", dx, dy, dw, round(tl_edit.value[e_value.COPY_ROT_BLEND] * 100), 0, 100, 100, 1, tab.constraints.tbx_copy_blend[1], action_tl_frame_copy_rot_blend)
	tab_next()

	// --- Copy scale ---
	tab_frame_editor_copy_channel("frameeditorcopyscale", e_value.SCALE_TARGET, e_value.COPY_SCALE_X, action_tl_frame_copy_scale_target, action_tl_frame_copy_scale)
	tab_control_meter()
	draw_meter("frameeditorcopyscaleblend", dx, dy, dw, round(tl_edit.value[e_value.COPY_SCALE_BLEND] * 100), 0, 100, 100, 1, tab.constraints.tbx_copy_blend[2], action_tl_frame_copy_scale_blend)
	tab_next()


	// --- Bake transform to keyframes (v20) ---
	draw_label(text_get("frameeditorbaketransform"), dx, dy + 12, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
	dy += 26
	tab_control_switch()
	if (draw_checkbox("frameeditorbaketransformpos", dx, dy, bake_use[0], null))
		bake_use[0] = !bake_use[0]
	if (draw_checkbox("frameeditorbaketransformrot", dx + (dw / 4), dy, bake_use[1], null))
		bake_use[1] = !bake_use[1]
	if (draw_checkbox("frameeditorbaketransformsca", dx + (dw / 2), dy, bake_use[2], null))
		bake_use[2] = !bake_use[2]
	if (draw_checkbox("frameeditorbaketransformbend", dx + (dw * 3 / 4), dy, bake_use[3], null))
		bake_use[3] = !bake_use[3]
	tab_next()
	var bake_labels = ["frameeditorbaketransformstart", "frameeditorbaketransformend", "frameeditorbaketransformstep"];
	var bake_values = [bake_start, bake_end, bake_step];
	for (var bi = 0; bi < 3; bi++)
	{
		axis_edit = bi
		tab_control_dragger()
		draw_dragger(bake_labels[bi], dx, dy, dragger_width, bake_values[bi], 1, -1, no_limit, 0, 1, tab.constraints.tbx_bake_range[bi], action_bake_range)
		tab_next()
	}
	tab_control(ui_px(32))
	if (draw_button_label("frameeditorbaketransformbake", dx, dy, (dw / 2) - 4, null, e_button.SECONDARY))
		bake_transform(false)
	if (draw_button_label("frameeditorbaketransformbakeremove", dx + (dw / 2) + 4, dy, (dw / 2) - 4, null, e_button.PRIMARY))
		bake_transform(true)
	tab_next()

	tab_collapse_end()
}

function tab_frame_editor_copy_channel(label, targetvid, axisbase, targetscript, axisscript)
{
	draw_label(text_get(label), dx, dy + 12, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
	dy += 26
	var text;
	if (tl_edit.value[targetvid] != null && instance_exists(tl_edit.value[targetvid]))
		text = tl_edit.value[targetvid].display_name
	else
		text = text_get("listnone")
	tab_control_menu()
	draw_button_menu(label + "target", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[targetvid], text, targetscript)
	tab_next()
	tab_control_checkbox()
	for (var i = X; i <= Z; i++)
	{
		axis_edit = i
		var _suffix = "x"
		if (i = Y) _suffix = "y"
		if (i = Z) _suffix = "z"
		draw_checkbox(label + _suffix, dx + i * dw/3, dy, tl_edit.value[axisbase + i], axisscript)
	}
	tab_next()
}

function tab_frame_editor_copy_offsets(label, basevid, script, tbxarr, degrees)
{
	for (var i = X; i <= Z; i++)
	{
		axis_edit = i
		tab_control_dragger()
		var _suffix2 = "x"
		if (i = Y) _suffix2 = "y"
		if (i = Z) _suffix2 = "z"
		draw_dragger(label + _suffix2, dx, dy, dragger_width, tl_edit.value[basevid + i], 0.1, -no_limit, no_limit, 0, snap_min, tbxarr[i], script)
		tab_next()
	}
}
