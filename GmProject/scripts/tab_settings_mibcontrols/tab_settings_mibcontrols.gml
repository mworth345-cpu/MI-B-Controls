/// tab_settings_mibcontrols()
/// @desc v91 (Brooks): every MI B-Controls extra setting in one
/// tab, grouped by what he is doing, most-touched first.
/// Settings moved here from Controls/Program/Interface keep
/// their saved keys, so existing values carry over.

function tab_settings_mibcontrols()
{
	// Blender Controls: modal toggle is the gate on top
	tab_control_switch()
	draw_button_collapse("mibblender", collapse_map[?"mibblender"], null, true, "settingsblendercontrols")
	tab_next()
	
	if (collapse_map[?"mibblender"])
	{
		tab_collapse_start()
		
		tab_control_switch()
		draw_switch("settingsblendermodalcontrols", dx, dy, setting_blender_modal_controls, action_setting_blender_modal_controls, "settingsblendermodalcontrolstip")
		tab_next()
		
		if (setting_blender_modal_controls)
		{
			tab_control_switch()
			draw_switch("settingsinvertfreerotation", dx, dy, setting_invert_free_rotation, action_setting_invert_free_rotation, "settingsinvertfreerotationtip")
			tab_next()
			
			// v91 (Brooks): renamed from "Box select selects parent
			// object" (graph box-select exists now) and given a
			// 1-100% slider instead of an on/off switch. 70% is
			// the old fixed rule and the default.
			tab_control_meter()
			draw_meter("settingsboxselectparent", dx, dy, dw, round(setting_box_select_parent * 100), 1, 100, 70, 1, tab.mibcontrols.tbx_box_select_parent, action_setting_box_select_parent, "settingsboxselectparenttip")
			tab_next()
			
			tab_control_switch()
			draw_switch("settingstrackballgizmo", dx, dy, setting_trackball_gizmo, action_setting_trackball_gizmo, "settingstrackballgizmotip")
			tab_next()
			
			// Rare: chaotic pivot tucked at the bottom of the group
			tab_control_switch()
			draw_switch("settingschaoticpivotrotation", dx, dy, setting_chaotic_pivot_rotation, action_setting_chaotic_pivot_rotation, "settingschaoticpivotrotationtip")
			tab_next()
		}
		
		tab_collapse_end()
	}
	
	// Gizmos and guides: collapsed, hidden while modal controls
	// are off (they only work while it is enabled; with it off
	// the default gizmos follow the transform modes).
	// v12: "Hide gizmos during modal" toggle stays hidden at
	// Brooks's request; feature/code remain, setting forced off.
	// v57 (Brooks): gizmo appearance + axis guides live in a
	// collapsible dropdown, hidden entirely while Blender modal
	// controls are disabled (they only work while it is enabled;
	// with it off the default gizmos follow the transform modes).
	if (setting_blender_modal_controls)
	{
		tab_control_switch()
		draw_button_collapse("gizmosguides", collapse_map[?"gizmosguides"], null, true, "settingsgizmosguides")
		tab_next()

		if (collapse_map[?"gizmosguides"])
		{
			tab_collapse_start()

			tab_control_togglebutton()
			togglebutton_add("settingsgizmotool", null, 0, setting_gizmo_move = 0, action_setting_gizmo_move)
			togglebutton_add("settingsgizmoalways", null, 1, setting_gizmo_move = 1, action_setting_gizmo_move)
			togglebutton_add("settingsgizmohidden", null, 2, setting_gizmo_move = 2, action_setting_gizmo_move)
			draw_togglebutton("settingsgizmomove", dx, dy, true, true)
			tab_next()

			tab_control_togglebutton()
			togglebutton_add("settingsgizmotool", null, 0, setting_gizmo_rotate = 0, action_setting_gizmo_rotate)
			togglebutton_add("settingsgizmoalways", null, 1, setting_gizmo_rotate = 1, action_setting_gizmo_rotate)
			togglebutton_add("settingsgizmohidden", null, 2, setting_gizmo_rotate = 2, action_setting_gizmo_rotate)
			draw_togglebutton("settingsgizmorotate", dx, dy, true, true)
			tab_next()

			tab_control_togglebutton()
			togglebutton_add("settingsgizmotool", null, 0, setting_gizmo_scale = 0, action_setting_gizmo_scale)
			togglebutton_add("settingsgizmoalways", null, 1, setting_gizmo_scale = 1, action_setting_gizmo_scale)
			togglebutton_add("settingsgizmohidden", null, 2, setting_gizmo_scale = 2, action_setting_gizmo_scale)
			draw_togglebutton("settingsgizmoscale", dx, dy, true, true)
			tab_next()

			tab_control_togglebutton()
			togglebutton_add("settingsgizmotool", null, 0, setting_gizmo_bend = 0, action_setting_gizmo_bend)
			togglebutton_add("settingsgizmoalways", null, 1, setting_gizmo_bend = 1, action_setting_gizmo_bend)
			togglebutton_add("settingsgizmohidden", null, 2, setting_gizmo_bend = 2, action_setting_gizmo_bend)
			draw_togglebutton("settingsgizmobend", dx, dy, true, true)
			tab_next()

			draw_tooltip_label("settingsgizmoappearancetip", icons.INFO, e_toast.INFO)

			tab_control_switch()
			draw_switch("settingsaxisguides", dx, dy, setting_axis_guides, action_setting_axis_guides, "settingsaxisguidestip")
			tab_next()

			tab_control_meter()
			draw_button_menu("settingsaxisguidesopacity", e_menu.LIST, dx, dy, dw, 24, setting_axis_guides_opacity, string(setting_axis_guides_opacity * 100) + "%", action_setting_axis_guides_opacity)
			tab_next()

			tab_control_meter()
			draw_button_menu("settingsaxisguideslength", e_menu.LIST, dx, dy, dw, 24, setting_axis_guides_length, string(setting_axis_guides_length), action_setting_axis_guides_length)
			tab_next()

			tab_control_switch()
			draw_switch("settingsaxisguidesmove", dx, dy, setting_axis_guides_move, action_setting_axis_guides_move)
			tab_next()

			tab_control_switch()
			draw_switch("settingsaxisguidesrotate", dx, dy, setting_axis_guides_rotate, action_setting_axis_guides_rotate)
			tab_next()

			tab_control_switch()
			draw_switch("settingsaxisguidesscale", dx, dy, setting_axis_guides_scale, action_setting_axis_guides_scale)
			tab_next()

			tab_control_switch()
			draw_switch("settingsaxisguidesplace", dx, dy, setting_axis_guides_place, action_setting_axis_guides_place)
			tab_next()

			tab_control_switch()
			draw_switch("settingsaxisguidesbend", dx, dy, setting_axis_guides_bend, action_setting_axis_guides_bend)
			tab_next()

			tab_collapse_end()
		}
	}

	
	// Graph Editor (moved from Program, v91)
	tab_control_switch()
	draw_button_collapse("graph", collapse_map[?"graph"], null, true, "settingsgraphpreferences")
	tab_next()
	
	if (collapse_map[?"graph"])
	{
		tab_collapse_start()
		
		// Live curve: question-mark help explains it
		tab_control_switch()
		draw_switch("settingsgraphlivecurve", dx, dy, setting_graph_live_curve, action_setting_graph_live_curve, "settingsgraphlivecurvetip")
		tab_next()
		
		tab_control_dragger()
		draw_dragger("settingsgraphcurveresolution", dx, dy, dragger_width, setting_graph_curve_resolution, 0.1, 4, 64, 20, 1, tab.mibcontrols.tbx_graph_curve_resolution, action_setting_graph_curve_resolution, null, true, false, "settingsgraphcurveresolutiontip")
		tab_next()
		
		tab_control_dragger()
		draw_dragger("settingsgraphcurvethickness", dx, dy, dragger_width, setting_graph_curve_thickness, 0.05, 1, 6, 2, 1, tab.mibcontrols.tbx_graph_curve_thickness, action_setting_graph_curve_thickness, null, true, false, "settingsgraphcurvethicknesstip")
		tab_next()
		
		tab_collapse_end()
	}
	
	// Motion Path (moved from Controls, v91)
	tab_control_switch()
	draw_button_collapse("mibmotionpath", collapse_map[?"mibmotionpath"], null, true, "settingsmotionpath")
	tab_next()
	
	if (collapse_map[?"mibmotionpath"])
	{
		tab_collapse_start()
		
		// v45: motion path freeze while dragging (v44 FPS fix as a toggle)
		tab_control_switch()
		draw_switch("settingsmotionpathfreezedrag", dx, dy, setting_motion_path_freeze_drag, action_setting_motion_path_freeze_drag, "settingsmotionpathfreezedragtip")
		tab_next()
		
		// v51 (Brooks): motion path frame-number display scale
		tab_control_dragger()
		draw_dragger("settingsmotionpathnumberscale", dx, dy, dragger_width, setting_motion_path_number_scale, 0.05, 0.5, 3, 1, 0, tab.mibcontrols.tbx_motion_path_number_scale, action_setting_motion_path_number_scale, null, true, false, "settingsmotionpathnumberscaletip")
		tab_next()
		
		tab_collapse_end()
	}
	
	// Performance: collapsed (moved from Interface, v91).
	// UI scale stays in Interface where it belongs.
	tab_control_switch()
	draw_button_collapse("mibperformance", collapse_map[?"mibperformance"], null, true, "settingsperformance")
	tab_next()
	
	if (collapse_map[?"mibperformance"])
	{
		tab_collapse_start()
		
		// Viewport resolution scale (v10 optimization, default 100% = off)
		tab_control_meter()
		draw_button_menu("settingsviewportresolutionscale", e_menu.LIST, dx, dy, dw, 24, setting_viewport_resolution_scale, text_get("settingsviewportresolutionscale") + ": " + string(setting_viewport_resolution_scale * 100) + "%", action_setting_viewport_resolution_scale)
		tab_next()
		
		// Idle frame cap (v10 optimization, default off)
		tab_control_switch()
		draw_switch("settingsidleframecap", dx, dy, setting_idle_frame_cap, action_setting_idle_frame_cap, "settingsidleframecaptip")
		tab_next()
		
		tab_collapse_end()
	}
	
	// Bridge: collapsed at the bottom, rare and dangerous
	tab_control_switch()
	draw_button_collapse("mibbridge", collapse_map[?"mibbridge"], null, true, "settingsbridge")
	tab_next()
	
	if (collapse_map[?"mibbridge"])
	{
		tab_collapse_start()
		
		// MCP bridge (moved from Program, v91)
		tab_control_switch()
		draw_switch("settingsmcpbridge", dx, dy, setting_mcp_bridge, action_setting_mcp_bridge, "settingsmcpbridgetip")
		tab_next()
		
		tab_collapse_end()
	}
	
	// Restore MI B-Controls defaults
	tab_control_button_label()
	draw_button_label("settingsmibcontrolsrestoredefaults", dx + dw/2, dy, null, icons.RESET, e_button.PRIMARY, action_restore_mibcontrols, fa_middle)
	tab_next()
}
