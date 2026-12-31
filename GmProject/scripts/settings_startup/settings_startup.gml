/// settings_startup()

function settings_startup()
{
	trial_startup()
	
	setting_advanced_mode = true // v22: Advanced only, Simple mode removed
	
	setting_minecraft_assets_version = minecraft_version
	setting_minecraft_assets_new_version = ""
	setting_minecraft_assets_new_format = 0
	setting_minecraft_assets_new_changes = ""
	setting_minecraft_assets_new_image = ""
	
	setting_project_folder = projects_directory_get()
	directory_create_lib(setting_project_folder)
	
	closed_toast_list = ds_list_create()
	
	backup_text_ani = 0
	backup_next = 0
	setting_backup = true
	setting_backup_time = 3
	setting_backup_amount = 5
	setting_spawn_cameras = true
	setting_mcp_bridge = false
	setting_unlimited_values = false
	
	// Graph editor preferences (Program settings dropdown)
	setting_graph_live_curve = true // object follows graph drags in real time
	setting_graph_curve_resolution = 20 // most samples between two keys, 4-64
	setting_graph_curve_thickness = 2 // curve line width in pixels, 1-6
	
	setting_watermark_custom = false
	setting_watermark_fn = ""
	setting_watermark_image = null
	setting_watermark_halign = "right"
	setting_watermark_valign = "bottom"
	setting_watermark_padding = 0
	setting_watermark_scale = .33
	setting_watermark_opacity = 1
	
	setting_theme = theme_dark // v14: dark theme by default (fresh settings; saved theme respected)
	setting_accent = 3
	setting_accent_custom = hex_to_color("03A9F4")
	
	setting_language_filename = language_file
	
	setting_timeline_autoscroll = true
	setting_timeline_compact = false
	setting_timeline_show_markers = true
	setting_timeline_select_jump = true
	setting_timeline_hide_ghosts = false
	setting_timeline_frame_snap = false
	setting_z_is_up = true // v11: Z-up default ON (fresh install; saved setting respected)
	setting_separate_tool_modes = true // v11: separate tool modes default ON (fresh install; saved setting respected)
	setting_show_shortcuts_bar = false // v22: shortcut bar removed, forced off (code kept)
	setting_gizmos_face_camera = true
	setting_fade_gizmos = true
	setting_camera_lock_mouse = (platform_get() != e_platform.MAC_OS)
	setting_place_new = true
	setting_interface_scale_auto = false // v12: toggle hidden, forced off (code kept)
	setting_interface_scale = interface_scale_default_get()
	setting_blender_modal_controls = true // Modal controls (Blender-style)
	setting_transform_orientation = 0 // 0 Global, 1 Local, 3 View (v22: Parent removed, saved 2 -> Global)
	setting_transform_pivot = 0 // 0 Individual Origins, 1 Median Point, 2 Active Element
	setting_invert_free_rotation = true // v11: invert free rotation default ON (fresh install; saved setting respected)
	setting_box_select_parent = 0.7 // v91: viewport box-select parent threshold fraction, 0.01-1 (slider 1-100%, default 70% = old fixed rule)
	setting_chaotic_pivot_rotation = false // v9: OFF = Blender median/active; ON = deliberate double own-ROT
	setting_viewport_resolution_scale = 1 // v11: 1 / 0.9 / 0.85 / 0.8 / 0.75 / 0.5 internal viewport render scale; 1 = off (default, zero-risk)
	setting_hide_gizmos_modal = false // v11: OFF = gizmos show during modal G/R/S as before; ON hides them
	setting_axis_guides = true // v12 axis guides
	setting_axis_guides_opacity = 0.5 // v12 axis guides
	setting_axis_guides_length = 256 // v12 axis guides
	setting_axis_guides_move = true // v12 axis guides
	setting_axis_guides_rotate = true // v12 axis guides
	setting_axis_guides_scale = true // v12 axis guides
	setting_axis_guides_place = true // v12 axis guides
	setting_gizmo_move = 0 // v11: 0 = follow tool mode (default), 1 = always on, 2 = hidden
	setting_gizmo_rotate = 0 // v11: 0 = follow tool mode (default), 1 = always on, 2 = hidden
	setting_gizmo_scale = 0 // v11: 0 = follow tool mode (default), 1 = always on, 2 = hidden
	setting_gizmo_bend = 0 // v14: bend gizmo Tool/Always/Hidden
	setting_trackball_gizmo = false // v23: outer trackball rotation ring OFF by default (Brooks; toggle on MI B-Controls tab)
	setting_trackball_gizmo_default_off = true // v23: one-time migration marker (fresh install already off; see settings_load)
	setting_axis_guides_bend = true // v22: axis guides during modal bend (B)
	setting_motion_paths = false // v28: Blender-like motion path for selected object (off default, sampling cost)
	setting_motion_path_freeze_drag = true // v45: ON = path frozen while dragging (v44 FPS fix, default); OFF = live resample while dragging (laggy)
	setting_motion_path_number_scale = 1 // v51 (Brooks): motion path frame-number display scale, 1 = current size
	// v22 modal bend / item-10 state (initialised here; the modal
	// begin/update paths own them from the first gesture on)
	view_control_bend_snapshot = []
	view_control_bend_kf_snapshot = []
	view_control_bend_kf_stale = true
	view_control_bend_axis_world = vec3(0, 0, 1)
	view_control_bend_segment_axis = -2
	view_control_bend_orient = 0
	view_control_bend_free_q = [1,0,0,0, 0,1,0,0, 0,0,1,0, 0,0,0,1]
	view_control_bend_free_last_x = -99999
	view_control_bend_free_last_y = -99999
	view_control_trackball_dragging = false
	view_control_modal_transform_show = true
	view_control_modal_tab_restore = false
	setting_idle_frame_cap = false // v10: OFF default; ON caps redraw to ~10fps after 2s with no activity
	setting_interface_compact = false
	
	setting_panel_left_bottom_size = 300
	setting_panel_right_bottom_size = 300
	setting_panel_bottom_size = 300
	setting_panel_top_size = 205
	setting_panel_left_top_size = 300
	setting_panel_right_top_size = 300
	
	setting_properties_location = "right"
	setting_ground_editor_location = "right_secondary"
	setting_template_editor_location = "right_secondary"
	setting_timeline_editor_location = "right"
	setting_frame_editor_location = "right_secondary"
	setting_settings_location = "right_secondary"
	
	setting_view_split = 0.5
	
	setting_view_main_overlays = true
	setting_view_main_aspect_ratio = false
	setting_view_main_grid = false
	setting_view_main_gizmos = true
	setting_view_main_fog = true
	setting_view_main_effects = true
	setting_view_main_particles = true
	setting_view_main_location = "full"
	
	setting_view_second_show = false
	setting_view_second_overlays = true
	setting_view_second_aspect_ratio = true
	setting_view_second_grid = false
	setting_view_second_gizmos = false
	setting_view_second_fog = true
	setting_view_second_effects = true
	setting_view_second_particles = true
	setting_view_second_location = "right_bottom"
	setting_view_second_width = 440
	setting_view_second_height = 280
	
	setting_video_player_show = false
	setting_video_player_location = "left"
	setting_video_player_volume = 1
	setting_video_player_muted = false
	setting_video_player_loop = false
	
	setting_image_preview_show = false
	setting_image_preview_location = "left"
	
	setting_modelbench_popup_hidden = false
	
	setting_move_speed = 1
	setting_look_sensitivity = 1
	setting_fast_modifier = 3
	setting_slow_modifier = 0.25
	
	setting_scenery_remove_edges = true
	
	setting_export_movie_format = "mp4"
	setting_export_movie_frame_rate = 30
	setting_export_movie_framespersecond = 30
	setting_export_movie_bit_rate = 2500000
	setting_export_movie_include_audio = true
	setting_export_movie_remove_background = false
	setting_export_movie_include_hidden = false
	setting_export_movie_high_quality = true
	setting_export_movie_watermark = trial_version
	
	setting_export_image_remove_background = false
	setting_export_image_include_hidden = false
	setting_export_image_high_quality = true
	setting_export_image_watermark = trial_version
	
	project_render_pass = e_render_pass.COMBINED
	
	// World import
	setting_world_import_filter_enabled = false
	setting_world_import_filter_mode = 0
	setting_world_import_filter_list = ds_list_create()
	setting_world_import_unload_regions = true
	
	// Viewport
	setting_snap = false
	setting_snap_absolute = true
	setting_snap_size_position = 1
	setting_snap_size_rotation = 15
	setting_snap_size_scale = 1
	
	// v11: separate tool modes default ON, so start in Select tool.
	// If saved settings have separate modes OFF, settings_load below
	// restores the combined move/rotate/bend tools.
	setting_tool_select = true
	setting_tool_move = false
	setting_tool_rotate = false
	setting_tool_scale = false
	setting_tool_bend = false
	setting_tool_transform = false
	
	setting_main_window_rect = null
	setting_main_window_maximized = true
	
	// New UI settings
	setting_reduced_motion = false
	setting_wind_enable = true
	
	settings_load()
	// v9: if no settings file existed, settings_load returned early;
	// still apply the (clamped) default scale so label/metrics agree.
	setting_interface_scale = clamp(setting_interface_scale, 0.7, 1.25)
	if (ui_scale != setting_interface_scale)
	{
		ui_metrics_apply(setting_interface_scale)
		interface_scale_set(setting_interface_scale)
	}
	languages_load()
	interface_update_instant()
}
