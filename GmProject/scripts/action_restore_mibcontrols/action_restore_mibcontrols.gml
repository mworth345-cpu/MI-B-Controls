/// action_restore_mibcontrols()
/// @desc v91: restore every MI B-Controls extra setting to its
/// default (the settings on the MI B-Controls tab). Keybinds and
/// stock settings are untouched; that is Restore controls.

function action_restore_mibcontrols()
{
	if (!question(text_get("questionrestoremibcontrols")))
		return 0
	
	setting_blender_modal_controls = true
	setting_invert_free_rotation = true
	setting_box_select_parent = 0.7
	setting_trackball_gizmo = false
	setting_chaotic_pivot_rotation = false
	setting_gizmo_move = 0
	setting_gizmo_rotate = 0
	setting_gizmo_scale = 0
	setting_gizmo_bend = 0
	setting_axis_guides = true
	setting_axis_guides_opacity = 0.5
	setting_axis_guides_length = 256
	setting_axis_guides_move = true
	setting_axis_guides_rotate = true
	setting_axis_guides_scale = true
	setting_axis_guides_place = true
	setting_axis_guides_bend = true
	setting_graph_live_curve = true
	setting_graph_curve_resolution = 20
	setting_graph_curve_thickness = 2
	setting_motion_path_freeze_drag = true
	setting_motion_path_number_scale = 1
	setting_viewport_resolution_scale = 1
	setting_idle_frame_cap = false
	setting_mcp_bridge = false
}
