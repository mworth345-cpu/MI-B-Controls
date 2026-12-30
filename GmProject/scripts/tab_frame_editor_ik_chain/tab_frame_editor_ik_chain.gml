/// tab_frame_editor_ik_chain()
/// @desc v71 IK Chain dropdown (Brooks): target + pole
/// target + chain length (limit display: clamped 1..16,
/// effective joint count shown in the length label) +
/// joint mode Rotate/Bend/Both + blend, Bake & Remove
/// button. Works on parented objects and body parts alike
/// (the chain walks the parent chain). Evaluation:
/// tl_update_ik_chain_constraint() in tl_update_matrix.

function tab_frame_editor_ik_chain()
{
	if (!tl_edit.value_type[e_value_type.TRANSFORM_ROT] || tl_edit.type = e_tl_type.PATH_POINT)
		return 0
	
	tab_control_switch()
	draw_button_collapse("ikchain", collapse_map[?"ikchain"], null, true, "frameeditorikchain", "frameeditorikchaintip")
	tab_next()
	
	if (!collapse_map[?"ikchain"])
		return 0
	tab_collapse_start()
	
	if (tab.constraints.ik_chain_tbx_init != true)
	{
		tab.constraints.tbx_ik_chain_length = new_textbox_integer()
		tab.constraints.tbx_ik_chain_blend = new_textbox_integer()
		tab.constraints.tbx_ik_chain_blend.suffix = "%"
		tab.constraints.ik_chain_tbx_init = true
	}
	
	// Target
	var text;
	if (tl_edit.value[e_value.IK_CHAIN_TARGET] != null && instance_exists(tl_edit.value[e_value.IK_CHAIN_TARGET]))
		text = tl_edit.value[e_value.IK_CHAIN_TARGET].display_name
	else
		text = text_get("listnone")
	tab_control_menu()
	draw_button_menu("frameeditorikchaintarget", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[e_value.IK_CHAIN_TARGET], text, action_tl_frame_ik_chain_target)
	tab_next()
	
	// Pole target
	if (tl_edit.value[e_value.IK_CHAIN_POLE_TARGET] != null && instance_exists(tl_edit.value[e_value.IK_CHAIN_POLE_TARGET]))
		text = tl_edit.value[e_value.IK_CHAIN_POLE_TARGET].display_name
	else
		text = text_get("listnone")
	tab_control_menu()
	draw_button_menu("frameeditorikchainpoletarget", e_menu.TIMELINE, dx, dy, dw, 24, tl_edit.value[e_value.IK_CHAIN_POLE_TARGET], text, action_tl_frame_ik_chain_pole_target)
	tab_next()
	
	// Chain length, limit display: dragger clamped to the
	// 1..16 solver limit, and the label shows how many
	// joints the parent chain actually gives (length 5 on a
	// 3-deep parent chain uses 3).
	var _ikc_joints = array_length(ik_chain_collect(tl_edit, tl_edit.value[e_value.IK_CHAIN_LENGTH]));
	tab_control_dragger()
	draw_dragger("frameeditorikchainlength", dx, dy, dragger_width, clamp(round(tl_edit.value[e_value.IK_CHAIN_LENGTH]), 1, 16), 1, 1, 16, 0, 1, tab.constraints.tbx_ik_chain_length, action_tl_frame_ik_chain_length)
	tab_next()
	tab_control_switch()
	draw_label(text_get("frameeditorikchainjoints") + ": " + string(_ikc_joints) + " / 16", dx, dy + tab_control_h/2, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
	tab_next()
	
	// Joint mode: Rotate | Bend | Both (single-select
	// segmented control). v85 fix: the mode goes in
	// togglebutton_add's VALUE argument (3rd), which
	// draw_togglebutton passes to the action. It was in
	// the 6th [axisedit] slot copied from the Copy axis
	// toggles (whose scripts read axis_edit), with value
	// null, so the action ran with no argument and always
	// wrote mode 0 Rotate: Bend/Both clicks did nothing.
	tab_control_togglebutton()
	togglebutton_add("frameeditorikchainrotate", null, 0, round(tl_edit.value[e_value.IK_CHAIN_MODE]) = 0, action_tl_frame_ik_chain_mode)
	togglebutton_add("frameeditorikchainbend", null, 1, round(tl_edit.value[e_value.IK_CHAIN_MODE]) = 1, action_tl_frame_ik_chain_mode)
	togglebutton_add("frameeditorikchainboth", null, 2, round(tl_edit.value[e_value.IK_CHAIN_MODE]) = 2, action_tl_frame_ik_chain_mode)
	draw_togglebutton("frameeditorikchainmode", dx, dy, true, true)
	tab_next()
	
	// Blend
	tab_control_meter()
	draw_meter("frameeditorikchainblend", dx, dy, dw, round(tl_edit.value[e_value.IK_CHAIN_BLEND] * 100), 0, 100, 100, 1, tab.constraints.tbx_ik_chain_blend, action_tl_frame_ik_chain_blend)
	tab_next()
	
	bake_constraint_dropdown("ikchain", tl_edit.value[e_value.IK_CHAIN_TARGET] != null)
	tab_collapse_end()
}
