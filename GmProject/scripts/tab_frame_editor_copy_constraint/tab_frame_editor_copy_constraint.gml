/// tab_frame_editor_copy_constraint()
/// @desc v19: live Copy Position/Rotation/Scale constraints (MICB-style).
/// v22: each channel is its own collapsible dropdown (MICB-style),
/// Copy Scale gains Offset X/Y/Z, and a Copy Bend channel is added.
/// Each channel: target timeline, X/Y/Z toggles, offset, blend %.
/// Values are keyframable, so target/axes/blend can switch
/// mid-animation. Evaluation: tl_update_copy_constraints() and
/// tl_update_copy_bend_constraint() in tl_update_matrix.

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

	tab_frame_editor_copy_tbx_init()

	// --- Copy position ---
	if (tab_frame_editor_copy_dropdown("copypos", "frameeditorcopypos", e_value.POS_TARGET))
	{
		tab_frame_editor_copy_channel("frameeditorcopypos", e_value.POS_TARGET, e_value.COPY_POS_X, action_tl_frame_copy_pos_target, action_tl_frame_copy_pos)
		tab_control_checkbox()
		draw_checkbox("frameeditorcopyposchild", dx, dy, tl_edit.value[e_value.COPY_POS_CHILD], action_tl_frame_copy_pos_child)
		draw_checkbox("frameeditorcopyposbend", dx + dw/2, dy, tl_edit.value[e_value.COPY_POS_BEND], action_tl_frame_copy_pos_bend)
		tab_next()
		tab_frame_editor_copy_offsets("frameeditorcopyposoffset", e_value.COPY_POS_OFFSET_X, action_tl_frame_copy_pos_offset, tab.constraints.tbx_copy_pos_offset, false)
		tab_control_meter()
		draw_meter("frameeditorcopyposblend", dx, dy, dw, round(tl_edit.value[e_value.COPY_POS_BLEND] * 100), 0, 100, 100, 1, tab.constraints.tbx_copy_blend[0], action_tl_frame_copy_pos_blend)
		tab_next()
		bake_constraint_dropdown("copypos", tl_edit.value[e_value.POS_TARGET] != null, false)
		tab_collapse_end()
	}

	// --- Copy rotation ---
	if (tab_frame_editor_copy_dropdown("copyrot", "frameeditorcopyrot", e_value.ROT_TARGET))
	{
		tab_frame_editor_copy_channel("frameeditorcopyrot", e_value.ROT_TARGET, e_value.COPY_ROT_X, action_tl_frame_copy_rot_target, action_tl_frame_copy_rot)
		tab_control_checkbox()
		draw_checkbox("frameeditorcopyrotbend", dx, dy, tl_edit.value[e_value.COPY_ROT_BEND], action_tl_frame_copy_rot_bend)
		tab_next()
		tab_frame_editor_copy_offsets("frameeditorcopyrotoffset", e_value.COPY_ROT_OFFSET_X, action_tl_frame_copy_rot_offset, tab.constraints.tbx_copy_rot_offset, true)
		tab_control_meter()
		draw_meter("frameeditorcopyrotblend", dx, dy, dw, round(tl_edit.value[e_value.COPY_ROT_BLEND] * 100), 0, 100, 100, 1, tab.constraints.tbx_copy_blend[1], action_tl_frame_copy_rot_blend)
		tab_next()
		bake_constraint_dropdown("copyrot", tl_edit.value[e_value.ROT_TARGET] != null, false)
		tab_collapse_end()
	}

	// --- Copy scale ---
	if (tab_frame_editor_copy_dropdown("copyscale", "frameeditorcopyscale", e_value.SCALE_TARGET))
	{
		tab_frame_editor_copy_channel("frameeditorcopyscale", e_value.SCALE_TARGET, e_value.COPY_SCALE_X, action_tl_frame_copy_scale_target, action_tl_frame_copy_scale)
		tab_frame_editor_copy_offsets("frameeditorcopyscaleoffset", e_value.COPY_SCALE_OFFSET_X, action_tl_frame_copy_scale_offset, tab.constraints.tbx_copy_scale_offset, false)
		tab_control_meter()
		draw_meter("frameeditorcopyscaleblend", dx, dy, dw, round(tl_edit.value[e_value.COPY_SCALE_BLEND] * 100), 0, 100, 100, 1, tab.constraints.tbx_copy_blend[2], action_tl_frame_copy_scale_blend)
		tab_next()
		bake_constraint_dropdown("copyscale", tl_edit.value[e_value.SCALE_TARGET] != null, false)
		tab_collapse_end()
	}

	// --- Copy bend (v22) ---
	if (tab_frame_editor_copy_dropdown("copybend", "frameeditorcopybend", e_value.BEND_TARGET))
	{
		tab_frame_editor_copy_channel("frameeditorcopybend", e_value.BEND_TARGET, e_value.COPY_BEND_X, action_tl_frame_copy_bend_target, action_tl_frame_copy_bend)
		tab_frame_editor_copy_offsets("frameeditorcopybendoffset", e_value.COPY_BEND_OFFSET_X, action_tl_frame_copy_bend_offset, tab.constraints.tbx_copy_bend_offset, true)
		tab_control_meter()
		draw_meter("frameeditorcopybendblend", dx, dy, dw, round(tl_edit.value[e_value.COPY_BEND_BLEND] * 100), 0, 100, 100, 1, tab.constraints.tbx_copy_blend[3], action_tl_frame_copy_bend_blend)
		tab_next()
		bake_constraint_dropdown("copybend", tl_edit.value[e_value.BEND_TARGET] != null, false)
	tab_collapse_end()
	}

	// --- Bake transform to keyframes (v20, v22 collapsible) ---
	// v22: collapsible dropdown with a ? help circle (tip explains
	// Bake and Step). Short caption so caption + ? fit the panel.
	// Checkboxes 2 per row and full-width stacked buttons: the old
	// 4-across checkboxes and half-width "Bake & Remove Constraint"
	// button overflowed the panel width.
	// v28 (Brooks): general Bake hides when nothing is selected --
	// no Copy position/rotation/scale/bend target, no Bake section
	// (same rule as the per-constraint Bake dropdowns since v25).
	var bake_any_copy = (tl_edit.value[e_value.POS_TARGET] != null || tl_edit.value[e_value.ROT_TARGET] != null || tl_edit.value[e_value.SCALE_TARGET] != null || tl_edit.value[e_value.BEND_TARGET] != null);
	if (!bake_any_copy)
	{
		tab_collapse_end()
		return 0
	}
	tab_control_switch()
	draw_button_collapse("baketransform", collapse_map[?"baketransform"], null, true, "v22baketransform", "v22bakehelptip")
	tab_next()

	if (collapse_map[?"baketransform"])
	{
		tab_collapse_start()
		
		tab_control_switch()
		if (draw_checkbox("frameeditorbaketransformpos", dx, dy, bake_use[0], null))
			bake_use[0] = !bake_use[0]
		if (draw_checkbox("frameeditorbaketransformrot", dx + (dw / 2), dy, bake_use[1], null))
			bake_use[1] = !bake_use[1]
		tab_next()
		tab_control_switch()
		if (draw_checkbox("frameeditorbaketransformsca", dx, dy, bake_use[2], null))
			bake_use[2] = !bake_use[2]
		if (draw_checkbox("frameeditorbaketransformbend", dx + (dw / 2), dy, bake_use[3], null))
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
		if (draw_button_label("v22bakebutton", dx, dy, dw, null, e_button.SECONDARY))
			bake_transform(false)
		tab_next()
		tab_control(ui_px(32))
		if (draw_button_label("v22bakeremovebutton", dx, dy, dw, null, e_button.PRIMARY))
			bake_transform(true)
		tab_next()
		
		tab_collapse_end()
	}

	tab_collapse_end()
}

function tab_frame_editor_copy_channel(label, targetvid, axisbase, targetscript, axisscript)
{
	// Header is the dropdown drawn by tab_frame_editor_copy_dropdown
	var text;
	if (tl_edit.value[targetvid] != null && instance_exists(tl_edit.value[targetvid]))
		text = tl_edit.value[targetvid].display_name
	else
		text = text_get("listnone")
	tab_control_menu()
	draw_button_menu(label + "target", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[targetvid], text, targetscript)
	tab_next()
	// v24 HCl-style segmented Axis X/Y/Z toggle buttons
	// (multi-toggle: each segment flips its own axis value).
	tab_control_togglebutton()
	for (var i = X; i <= Z; i++)
	{
		var _suffix = "x"
		if (i = Y) _suffix = "y"
		if (i = Z) _suffix = "z"
		togglebutton_add(label + _suffix, null, null, tl_edit.value[axisbase + i], axisscript, i)
	}
	draw_togglebutton(label + "axis", dx, dy, true, true)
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

// v22: one collapsible dropdown per copy constraint (MICB-style).
// Returns true (and opens the collapse indent) when expanded;
// caller must tab_collapse_end() after the channel controls.
// Keys are registered lazily here so no app_startup_collapse edit
// is needed; first open defaults to expanded only when a target
// is already set, so unused channels start folded. NOTE: for the
// open/closed state to survive a restart, app_startup_collapse
// should collapse_register("copypos"/"copyrot"/"copyscale"/
// "copybend") (coordinator merge; that also makes the first-run
// default folded for every channel).
function tab_frame_editor_copy_dropdown(name, label, targetvid)
{
	if (!ds_map_exists(collapse_map, name))
		collapse_map[?name] = (tl_edit.value[targetvid] != null)
	tab_control_switch()
	draw_button_collapse(name, collapse_map[?name], null, true, label)
	tab_next()
	if (!collapse_map[?name])
		return false
	tab_collapse_start()
	return true
}

// v22: textboxes for the new scale/bend offset draggers and the
// bend blend meter, created lazily on the constraints tab (the
// pos/rot ones live in app_startup_interface_tabs; creating the
// new ones here avoids touching that file). Unset instance vars
// read as 0 in this GML, so the sentinel check is safe.
function tab_frame_editor_copy_tbx_init()
{
	if (tab.constraints.copy_constraint_tbx_init = true)
		return 0
	tab.constraints.tbx_copy_scale_offset[0] = new_textbox_ndecimals()
	tab.constraints.tbx_copy_scale_offset[1] = new_textbox_ndecimals()
	tab.constraints.tbx_copy_scale_offset[2] = new_textbox_ndecimals()
	tab.constraints.tbx_copy_bend_offset[0] = new_textbox_ndecimals()
	tab.constraints.tbx_copy_bend_offset[1] = new_textbox_ndecimals()
	tab.constraints.tbx_copy_bend_offset[2] = new_textbox_ndecimals()
	tab.constraints.tbx_copy_bend_offset[0].suffix = "°"
	tab.constraints.tbx_copy_bend_offset[1].suffix = "°"
	tab.constraints.tbx_copy_bend_offset[2].suffix = "°"
	tab.constraints.tbx_copy_blend[3] = new_textbox_integer()
	tab.constraints.tbx_copy_blend[3].suffix = "%"
	tab.constraints.copy_constraint_tbx_init = true
}
