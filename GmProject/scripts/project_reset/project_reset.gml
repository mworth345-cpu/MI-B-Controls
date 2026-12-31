/// project_reset()

function project_reset()
{
	log("Resetting project")
	
	project_reset_backup()
	history_clear()
	
	temp_edit = null
	res_edit = null
	tl_edit = null
	tl_edit_amount = 0
	
	render_free()
	render_samples = -1
	
	lib_preview.update = true
	res_preview.update = true
	
	// Graph editor state does not carry into the next project
	// (Bake range/pan/scale/channel maps keyed by old ids)
	timeline_graph_bake_open = false
	timeline_graph_bake_start = 0
	timeline_graph_bake_end = -1
	timeline_graph_bake_step = 1
	timeline_graph_pan_v = 0
	timeline_graph_scale_v = 1
	timeline_graph_chan_scroll = 0
	timeline_graph_chan_scroll_goal = 0
	timeline_graph_drag_kf = null
	timeline_graph_drag_kf2 = null
	timeline_graph_drag_tl = null
	timeline_graph_drag_detach = false
	timeline_graph_drag_orig_kf = null
	graph_snapshot_destroy(timeline_graph_drag_snapshot)
	timeline_graph_drag_snapshot = -1
	timeline_graph_points_kf = []
	timeline_graph_points_chan = []
	timeline_graph_box_active = false
	timeline_graph_swallow_rclick = false
	timeline_graph_drag_multi = false
	timeline_graph_drag_grab = false
	timeline_graph_drag_multi_kf = []
	timeline_graph_drag_multi_chan = []
	timeline_graph_drag_multi_vid = []
	timeline_graph_drag_multi_orig_kf = []
	timeline_graph_drag_multi_orig_pos = []
	timeline_graph_drag_multi_orig_val = []
	timeline_graph_drag_multi_detach = []
	timeline_graph_drag_multi_lo = []
	timeline_graph_drag_multi_hi = []
	ds_map_clear(timeline_graph_group_open)
	ds_map_clear(timeline_graph_group_visible)
	ds_map_clear(timeline_graph_channel_visible)
	ds_map_clear(timeline_graph_channel_selected)
	ds_map_clear(timeline_graph_channel_pinned)
	ds_map_clear(timeline_graph_channel_locked)
	if (window_busy = "timelinegraphdrag")
		window_busy = ""

	project_file = ""
	project_folder = ""
	project_changed = false
	project_name = ""
	project_author = ""
	project_description = ""
	project_video_width = 1280
	project_video_height = 720
	project_video_template = find_videotemplate(project_video_width, project_video_height)
	project_video_keep_aspect_ratio = true
	project_render_settings = render_default
	project_tempo = 24
	project_grid_rows = 3
	project_grid_columns = 3
	image_preview_file = "" // v43
	view_main.camera = -4
	view_second.camera = -5
	
	app_update_step = 0
	
	project_path_tl_array = []
	project_use_path_tl_array = []
	project_ik_part_array = []
	project_inherit_pose_array = []
	
	ds_list_clear(project_model_list)
	
	camera_work_reset()
	
	log("Destroying instances")
	
	with (obj_template)
		instance_destroy()
	
	with (obj_timeline)
		if (!delete_ready)
			tl_remove_clean()
	
	with (obj_timeline)
		instance_destroy()
	
	with (obj_resource)
		if (id != mc_res)
			instance_destroy()
	
	with (obj_keyframe)
		instance_destroy()
	
	with (obj_marker)
		instance_destroy()
	
	with (mc_res)
		count = 0
	
	project_reset_render()
	project_reset_background()
	
	timeline.hor_scroll.value = 0
	timeline.ver_scroll.value = 0
	
	action_tl_play_break()
	timeline_repeat = false
	timeline_marker = 0
	timeline_marker_previous = 0
	timeline_length = 0
	timeline_zoom = 16
	timeline_zoom_goal = 16
	timeline_camera = null
	copy_kf_amount = 0
	timeline_marker_length = 0
	
	timeline_intervals_show = false
	timeline_interval_size = 24
	timeline_interval_offset = 0
	timeline_hide_color_tag = array_create(9, false)
	
	ds_list_clear(tree_list)
	ds_list_clear(tree_visible_list)
	ds_list_clear(project_timeline_list)
	copy_constraint_cache_dirty = true // v72
	scene_edit_invalidate() // v74/v75
	
	app_update_tl_edit()
	
	for (var v = 0; v < e_value.amount; v++)
		value_default[v] = tl_value_default(v)
	
	log("Project resetted")
}
