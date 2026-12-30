/// app_startup_interface_timeline()

function app_startup_interface_timeline()
{
	timeline_playing = false
	timeline_playing_start_time = 0
	timeline_playing_start_marker = 0
	timeline_playing_last_marker = 0
	timeline_playing_start_hor_scroll = 0
	
	timeline_repeat = false
	timeline_seamless_repeat = false
	timeline_intervals_show = false
	timeline_interval_size = 24
	timeline_interval_offset = 0
	timeline_list_first = 0
	timeline_list_visible = 0
	timeline_mouse_pos = null
	timeline_marker = 0
	timeline_marker_move = 0
	timeline_marker_previous = 0
	timeline_region_start = null
	timeline_region_end = null
	timeline_region_pos = 0
	timeline_length = 0
	timeline_zoom = 16
	timeline_zoom_goal = 16
	timeline_camera = null
	timeline_insert_pos = 0
	timeline_show_frames = false
	timeline_marker_length = 0
	
	timeline_move_obj = null
	timeline_move_highlight_tl = null
	timeline_move_highlight_pos = null
	timeline_move_off_x = 0
	timeline_move_off_y = 0
	timeline_move_kf = null
	timeline_move_kf_mouse_pos = null
	timeline_sound_resize_mouse_pos = null
	timeline_sound_end_mousex = 0
	timeline_sound_end_value = 0
	
	timeline_settings = false
	timeline_settings_import_loop_tl = null
	timeline_settings_walk_fn = ""
	timeline_settings_run_fn = ""
	timeline_settings_keyframes = false
	timeline_settings_keyframes_export = false
	
	copy_kf_amount = 0
	copy_kf_pos[0] = 0
	copy_kf_value[0, 0] = 0
	copy_kf_tl_save_id[0] = ""
	copy_kf_tl_part_of_save_id[0] = ""
	copy_kf_tl_model_part_name[0] = null
	
	tree_list = ds_list_create()
	tree_list_filter = ds_list_create()
	tree_visible_list = ds_list_create()
	tree_update_parent_filter = app
	tree_update_extend = false
	tree_update_color = null
	
	project_model_list = ds_list_create()
	project_timeline_list = ds_list_create()
	
	timeline_settings_w = 0
	timeline_settings_right_w = 0
	
	timeline_marker_list = ds_list_create()
	timeline_marker_current = null
	timeline_marker_edit = null
	timeline_marker_edit_offset = 0
	

	// Graph editor state (v76 port from graph build)
	timeline_graph_show = false
	timeline_graph_normalize = false // shared value axis; toggle for independent per-channel ranges
	timeline_graph_fullscreen = false // Pop: hide channel panel, plot takes full width
	timeline_graph_pan_v = 0
	timeline_graph_scale_v = 1 // Alt+wheel: Y-axis scale (1 = fit range, smaller = taller graph)
	timeline_graph_ver_scroll = new_obj(obj_scrollbar) // right-side graph value scrollbar
	timeline_graph_ver_scroll.value_ease = false // pan_v is the source of truth, thumb follows it exactly
	timeline_graph_chan_scroll = 0
	timeline_graph_chan_scroll_goal = 0
	timeline_graph_panning = false
	timeline_graph_pan_channels = false
	timeline_graph_group_open = ds_map_create()
	timeline_graph_group_visible = ds_map_create()
	timeline_graph_channel_visible = ds_map_create()
	timeline_graph_channel_selected = ds_map_create() // click X/Y/Z row to select channel
	timeline_graph_channel_pinned = ds_map_create()
	timeline_graph_channel_locked = ds_map_create() // v92 channel locks, session only, never saved in project
	timeline_graph_auto_pending = false
	timeline_graph_drag_kf = null
	timeline_graph_drag_kf2 = null
	timeline_graph_drag_chan = -1
	timeline_graph_drag_tl = null
	timeline_graph_drag_vid = null
	timeline_graph_drag_handle = -1
	timeline_graph_drag_x0 = 0
	timeline_graph_drag_x1 = 1
	timeline_graph_drag_v0 = 0
	timeline_graph_drag_v1 = 1
	timeline_graph_drag_lo = 0
	timeline_graph_drag_hi = 1
	timeline_graph_drag_old = []
	timeline_graph_drag_dx = 0
	timeline_graph_drag_dy = 0
	timeline_graph_drag_min_pos = 0 // point drag X bounds: neighbouring keyframes
	timeline_graph_drag_max_pos = 0
	timeline_graph_drag_detach = false // point drag detached onto a carrier keyframe (other channels keyed on same frame)
	timeline_graph_drag_orig_kf = null
	timeline_graph_drag_orig_pos = 0
	timeline_graph_drag_orig_val = 0
	timeline_graph_drag_snapshot = -1 // ds_list snapshot handle, -1 = none
	timeline_graph_drag_seeded = false // ghost handle seeds only once the mouse moves
	timeline_graph_drag_mx = 0
	timeline_graph_drag_my = 0
	timeline_graph_bake_open = false // Bake dropdown under the graph toolbar
	timeline_graph_bake_start = 0 // Bake range start frame
	timeline_graph_bake_end = -1 // Bake range end frame, -1 = timeline length when opened
	timeline_graph_bake_step = 1 // Bake step in frames
timeline_graph_bake_selected = true // Bake only the selected timeline (off = every timeline with graph curves)
	timeline_graph_bake_tbx = [new_textbox_integer(), new_textbox_integer(), new_textbox_integer()] // Start/End/Step dragger textboxes
	// Graph point selection + box-select + multi-drag (v90):
	// selected points are (keyframe, channel) pairs on the
	// selected object, parallel arrays; box-select is the
	// stock timeline left-drag-empty gesture in the plot,
	// G grabs the selection while the mouse is over the plot
	timeline_graph_points_kf = []
	timeline_graph_points_chan = []
	timeline_graph_box_active = false
	timeline_graph_box_x0 = 0
	timeline_graph_box_y0 = 0
	timeline_graph_box_mode = 0 // 0 replace, 1 add (Shift), 2 remove (Ctrl)
	timeline_graph_plot_rect = [0, 0, 0, 0] // plot x/y/w/h, for G gating
	timeline_graph_swallow_rclick = false // cancel right-click must not open the transition menu
	timeline_graph_drag_multi = false
	timeline_graph_drag_grab = false // G grab: click confirms instead of release
	timeline_graph_drag_changed = false
	timeline_graph_drag_min_delta = 0
	timeline_graph_drag_max_delta = 0
	timeline_graph_drag_multi_kf = []
	timeline_graph_drag_multi_chan = []
	timeline_graph_drag_multi_vid = []
	timeline_graph_drag_multi_orig_kf = []
	timeline_graph_drag_multi_orig_pos = []
	timeline_graph_drag_multi_orig_val = []
	timeline_graph_drag_multi_detach = []
	timeline_graph_drag_multi_lo = []
	timeline_graph_drag_multi_hi = []
	
	timeline_search = ""
	timeline_rename = null
	
	timeline_hide_color_tag = array_create(9, false)
	
	timeline_select_box_min = [no_limit, no_limit, no_limit]
	timeline_select_box_max = [-no_limit, -no_limit, -no_limit]
	
	// tl_update_list_indent scope fix
	with (obj_timeline)
		tl_update_list()
}
