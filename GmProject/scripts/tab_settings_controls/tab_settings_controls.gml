/// tab_settings_controls()

function tab_settings_controls()
{
	tab_control(20)
	draw_label(text_get("settingscontrolskeybinds") + ":", dx, dy + 10, fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_label)
	tab_next()

	// File
	tab_control_switch()
	draw_button_collapse("file", collapse_map[?"file"], null, true, "settingscontrolsfile")
	tab_next()

	if (collapse_map[?"file"])
	{
		tab_collapse_start()

		draw_keybind(e_keybind.PROJECT_NEW, dx, dy)
		draw_keybind(e_keybind.PROJECT_OPEN, dx, dy)
		draw_keybind(e_keybind.PROJECT_SAVE, dx, dy)
		draw_keybind(e_keybind.PROJECT_SAVE_AS, dx, dy)
		draw_keybind(e_keybind.IMPORT_ASSET, dx, dy)
		dy += 8

		tab_collapse_end()
	}

	// Edit
	tab_control_switch()
	draw_button_collapse("edit", collapse_map[?"edit"], null, true, "settingscontrolsedit")
	tab_next()

	if (collapse_map[?"edit"])
	{
		tab_collapse_start()

		draw_keybind(e_keybind.UNDO, dx, dy)
		draw_keybind(e_keybind.REDO, dx, dy)
		draw_keybind(e_keybind.TIMELINE_DELETE, dx, dy)
		draw_keybind(e_keybind.TIMELINE_DUPLICATE, dx, dy)
		draw_keybind(e_keybind.TIMELINE_SELECT, dx, dy)
		draw_keybind(e_keybind.TIMELINE_HIDE, dx, dy)
		draw_keybind(e_keybind.TIMELINE_SHOW_HIDDEN, dx, dy)
		draw_keybind(e_keybind.CREATE_FOLDER, dx, dy)
		draw_keybind(e_keybind.KEYFRAMES_CREATE, dx, dy)
		draw_keybind(e_keybind.KEYFRAMES_COPY, dx, dy)
		draw_keybind(e_keybind.KEYFRAMES_CUT, dx, dy)
		draw_keybind(e_keybind.KEYFRAMES_PASTE, dx, dy)
		draw_keybind(e_keybind.KEYFRAMES_DELETE, dx, dy)
		dy += 8

		tab_collapse_end()
	}

	// Tools
	tab_control_switch()
	draw_button_collapse("tools", collapse_map[?"tools"], null, true, "settingscontrolstools")
	tab_next()

	if (collapse_map[?"tools"])
	{
		tab_collapse_start()

		draw_keybind(e_keybind.TOOL_SELECT, dx, dy)
		draw_keybind(e_keybind.TOOL_MOVE, dx, dy)
		draw_keybind(e_keybind.TOOL_ROTATE, dx, dy)
		draw_keybind(e_keybind.TOOL_SCALE, dx, dy)
		draw_keybind(e_keybind.TOOL_BEND, dx, dy)
		draw_keybind(e_keybind.TOOL_TRANSFORM, dx, dy)
		draw_keybind(e_keybind.SNAP, dx, dy)
		dy += 8

		tab_collapse_end()
	}

	// Viewport
	tab_control_switch()
	draw_button_collapse("viewport", collapse_map[?"viewport"], null, true, "settingscontrolsviewport")
	tab_next()

	if (collapse_map[?"viewport"])
	{
		tab_collapse_start()

		draw_keybind(e_keybind.RENDER_MODE, dx, dy)
		draw_keybind(e_keybind.PARTICLES_SPAWN, dx, dy)
		draw_keybind(e_keybind.PARTICLES_CLEAR, dx, dy)
		draw_keybind(e_keybind.SECONDARY_VIEW, dx, dy)
		dy += 8

		tab_collapse_end()
	}

	// Timeline
	tab_control_switch()
	draw_button_collapse("timeline", collapse_map[?"timeline"], null, true, "settingscontrolstimeline")
	tab_next()

	if (collapse_map[?"timeline"])
	{
		tab_collapse_start()

		draw_keybind(e_keybind.PLAY, dx, dy)
		draw_keybind(e_keybind.PLAY_BEGINNING, dx, dy)
		draw_keybind(e_keybind.MARKER_LEFT, dx, dy)
		draw_keybind(e_keybind.MARKER_RIGHT, dx, dy)
		dy += 8

		tab_collapse_end()
	}

	// Camera
	tab_control_switch()
	draw_button_collapse("camera", collapse_map[?"camera"], null, true, "settingscontrolscamera")
	tab_next()

	if (collapse_map[?"camera"])
	{
		tab_collapse_start()

		draw_keybind(e_keybind.CAM_FORWARD, dx, dy)
		draw_keybind(e_keybind.CAM_BACK, dx, dy)
		draw_keybind(e_keybind.CAM_LEFT, dx, dy)
		draw_keybind(e_keybind.CAM_RIGHT, dx, dy)
		draw_keybind(e_keybind.CAM_ASCEND, dx, dy)
		draw_keybind(e_keybind.CAM_DESCEND, dx, dy)
		draw_keybind(e_keybind.CAM_ROLL_FORWARD, dx, dy)
		draw_keybind(e_keybind.CAM_ROLL_BACK, dx, dy)
		draw_keybind(e_keybind.CAM_RESET, dx, dy)
		draw_keybind(e_keybind.CAM_ROLL_RESET, dx, dy)
		draw_keybind(e_keybind.CAM_FAST, dx, dy)
		draw_keybind(e_keybind.CAM_SLOW, dx, dy)
		draw_keybind(e_keybind.CAM_VIEW_TIMELINE, dx, dy)
		dy += 8

		tab_collapse_end()
	}

	tab_control_dragger()
	draw_dragger("settingsmovespeed", dx, dy, dragger_width, setting_move_speed, 0.01, 0, no_limit, 1, 0, tab.controls.tbx_move_speed, action_setting_move_speed)
	tab_next()

	tab_control_dragger()
	draw_dragger("settingslooksensitivity", dx, dy, dragger_width, setting_look_sensitivity, 0.01, 0, no_limit, 1, 0, tab.controls.tbx_look_sensitivity, action_setting_look_sensitivity)
	tab_next()

	tab_control_dragger()
	draw_dragger("settingsfastmodifier", dx, dy, dragger_width, setting_fast_modifier, 0.01, 0, no_limit, 3, 0, tab.controls.tbx_fast_modifier, action_setting_fast_modifier)
	tab_next()

	tab_control_dragger()
	draw_dragger("settingsslowmodifier", dx, dy, dragger_width, setting_slow_modifier, 0.01, 0, no_limit, 0.25, 0, tab.controls.tbx_slow_modifier, action_setting_slow_modifier)
	tab_next()

	// v23: Transform orientation + Pivot buttons removed from
	// Settings (Brooks) -- viewport header Global/Individual is
	// the only place, so the two cannot get mixed up.

	tab_control_switch()
	draw_switch("settingsinvertfreerotation", dx, dy, setting_invert_free_rotation, action_setting_invert_free_rotation, "settingsinvertfreerotationtip")
	tab_next()

	tab_control_switch()
	draw_switch("settingsboxselectparent", dx, dy, setting_box_select_parent, action_setting_box_select_parent, "settingsboxselectparenttip")
	tab_next()

	tab_control_switch()
	draw_switch("settingschaoticpivotrotation", dx, dy, setting_chaotic_pivot_rotation, action_setting_chaotic_pivot_rotation, "settingschaoticpivotrotationtip")
	tab_next()

	tab_control_switch()
	draw_switch("settingstrackballgizmo", dx, dy, setting_trackball_gizmo, action_setting_trackball_gizmo, "settingstrackballgizmotip")
	tab_next()

	// v45: motion path freeze while dragging (v44 FPS fix as a toggle)
	tab_control_switch()
	draw_switch("settingsmotionpathfreezedrag", dx, dy, setting_motion_path_freeze_drag, action_setting_motion_path_freeze_drag, "settingsmotionpathfreezedragtip")
	tab_next()

	// v51 (Brooks): motion path frame-number display scale
	tab_control_dragger()
	draw_dragger("settingsmotionpathnumberscale", dx, dy, dragger_width, setting_motion_path_number_scale, 0.05, 0.5, 3, 1, 0, tab.controls.tbx_motion_path_number_scale, action_setting_motion_path_number_scale, null, true, false, "settingsmotionpathnumberscaletip")
	tab_next()

	// v11: gizmo appearance (Tool = follow tool mode, Always = even when
	// the tool/separate mode hides it, Hidden = never; modal keys still
	// work, viewport overlays toggle still hides everything)
	// v12: "Hide gizmos during modal" toggle hidden at Brooks's request
	// (unnecessary instability). Feature/code/dependencies remain,
	// setting forced off on load; just not visible/toggleable.

	// v62 (Brooks): Blender-style modal controls toggle sits
	// directly above the gizmos/guides dropdown it enables.
	tab_control_switch()
	draw_switch("settingsblendermodalcontrols", dx, dy, setting_blender_modal_controls, action_setting_blender_modal_controls, "settingsblendermodalcontrolstip")
	tab_next()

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


	// Restore controls
	tab_control_button_label()
	draw_button_label("settingscontrolsrestoredefaults", dx + dw/2, dy, null, icons.RESET, e_button.PRIMARY, action_restore_controls, fa_middle)
	tab_next()
}
