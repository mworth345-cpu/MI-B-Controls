/// app_startup_interface_views()

function app_startup_interface_views()
{
	view_area_x = 0
	view_area_y = 0
	view_area_width = 0
	view_area_height = 0
	
	view_click_x = 0
	view_click_y = 0
	
	view_resize_width = 0
	view_resize_height = 0
	
	view_glow_left_top = false
	view_glow_top = false
	view_glow_right_top = false
	view_glow_right = false
	view_glow_right_bottom = false
	view_glow_bottom = false
	view_glow_left_bottom = false
	view_glow_left = false
	
	view_split = setting_view_split
	
	view_main = new_obj(obj_view)
	view_main.overlays = setting_view_main_overlays
	view_main.aspect_ratio = setting_view_main_aspect_ratio
	view_main.grid = setting_view_main_grid
	view_main.gizmos = setting_view_main_gizmos
	view_main.effects = setting_view_main_effects
	view_main.particles = setting_view_main_particles
	view_main.location = setting_view_main_location
	view_main.quality = e_view_mode.SHADED
	view_main.camera = -4
	view_main.title = ""
	
	view_second = new_obj(obj_view)
	view_second.show = setting_view_second_show
	view_second.overlays = setting_view_second_overlays
	view_second.aspect_ratio = setting_view_second_aspect_ratio
	view_second.grid = setting_view_second_grid
	view_second.gizmos = setting_view_second_gizmos
	view_second.effects = setting_view_second_effects
	view_second.particles = setting_view_second_particles
	view_second.location = setting_view_second_location
	view_second.location_last = view_second.location
	view_second.width = setting_view_second_width
	view_second.height = setting_view_second_height
	view_second.quality = e_view_mode.SHADED
	view_second.camera = -5
	view_second.title = ""
	
	view_glow_ani = 0
	view_glow_location_prev = ""
	
	view_render = false
	view_render_real_time = true
	
	view_control_ratio = 1
	// v11: gizmo-overlay draw scale (render-surface px per content px).
	// 1 except inside view_update_surface's overlay block at viewport
	// resolution scale <100%; see that script for why primitives need it.
	view_overlay_scale_x = 1
	view_overlay_scale_y = 1
	motion_path_cache_tl = null // v28 motion paths cache
	motion_path_cache_points = []
	motion_path_cache_frames = []
	motion_path_cache_tags = [] // v40: KEYFRAME_TAG per cached frame (0 = untagged/no keyframe)
	motion_path_cache_keyed = [] // v43: 1 per cached frame that is a keyed frame (frame-number keyed filter)
	motion_path_cache_tag_sig = ""
	motion_path_cache_sig = ""
	motion_path_edit_vid = 0 // v29
	motion_path_cursor_drag = false
	motion_path_sig_key = "" // v74: revision/settings key for cached signature
	motion_path_tag_revision = -1 // v74: revision the tag/keyed map was built at
	motion_path_perf_sig_checks = 0 // v74 measure only
	motion_path_perf_sig_rebuilds = 0
	motion_path_perf_relevant = 0
	motion_path_perf_hash_values = 0
	motion_path_perf_resamples = 0
	motion_path_perf_samples = 0
	motion_path_perf_sample_ms = 0
	scene_edit_revision = 0 // v74/v75: bumped by edits, never by playback/scrubbing
	playback_cache_map = null // v75: frame -> final pose entry (loop cache)
	playback_cache_order = [] // v75: oldest-first keys for eviction
	playback_cache_hits = 0 // v75 measure only
	playback_cache_misses = 0
	playback_cache_stores = 0
	playback_cache_evictions = 0
	view_control_edit = null
	view_control_edit_view = null
	view_control_vec = vec2(0, 0)
	view_control_pos = vec2(0, 0)
	view_control_flip = false
	
	// Modal controls (Blender-style)
	view_control_modal = false
view_control_modal_plane_pending = -1 // v19
	copy_constraint_evaluating = [] // v19, v52: shared stack, read as app.*
	copy_eval_counter = 0 // v68: evaluation/change sequence for constraint cycles
	copy_constrained_list = [] // v68: cached constrained timelines
	copy_target_map = null // v68: timelines used as constraint targets
	copy_mark_call = 0 // v68: descendant-mark stamp
	copy_constraint_cache_dirty = true // v72: rebuild constrained list/targets only when they change
	copy_perf_rebuilds = 0 // v72: measure first (counters only, no behaviour)
	copy_perf_scanned = 0 // v72: timelines scanned rebuilding the cache
	copy_perf_mark_iterations = 0 // v72: fixpoint iterations in mark_dirty
	copy_perf_settle_passes = 0 // v72: settle passes in tl_update_matrix
	bake_transform_evaluating = false // v52: suppress audio/particle triggers while sampling
	view_control_modal_mode = ""
	view_control_modal_axis = -1
	view_control_modal_pending = ""
	view_control_modal_pending_view = null
	view_control_modal_history_amount = 0
	view_control_modal_committed = false
	view_control_modal_cancelled = false
	// Modal controls (Blender-style): orientation/pivot/box-select state
	view_control_pivot_median = vec3(0)
	view_control_pivot_items = []
	view_control_box_select = false
	view_control_box_view = null
	view_control_box_start = [0, 0]
	view_control_box_add = false
	view_control_modal_plane_axis = -1
	view_control_modal_numeric = ""
	view_control_modal_free = false
	view_control_modal_total = 0
	view_control_modal_angle_prev = 0 // v12: bounded modal R total
	view_control_modal_angle_valid = false
	view_control_modal_rot_snapshot = []
	view_control_modal_rot_kf_snapshot = []
	view_control_modal_history_entries = 0 // v18: entries this gesture created
	view_control_modal_snapshot = [] // v18: exact POS/ROT/SCA live snapshot
	view_control_modal_kf_snapshot = [] // v18: exact POS/ROT/SCA keyframe snapshot
	view_control_rotate_prev_total = 0
	view_control_rotate_committed = false
	// v9: rotate begin-snapshot state (one absolute writer, see view_control_modal)
	view_control_rotate_snapshot = []
	view_control_rotate_kf_snapshot = []
	view_control_rotate_kf_stale = true
	view_control_rotate_axis_world = vec3(0, 0, 1)
	view_control_rotate_pivot = vec3(0)
	view_control_rotate_total = 0
	view_control_rotate_factor = 1
	view_control_rotate_free = false
	view_control_rotate_matrix_mode = false // v16: view/free rigid matrix rotation
	view_control_rotate_wrap_x = 0
	view_control_rotate_wrap_y = 0
	view_control_rotate_free_last_x = -99999 // v14
	view_control_rotate_free_last_y = -99999
	view_control_swallow_click = false
	view_control_value = 0
	view_control_move_distance = 0
	view_control_scale_coords = vec2(0)
	view_control_scale_amount = 1
	view_control_scale_start = 0
	view_control_value_scale = vec3(1)
	view_control_matrix = null
	view_control_length = null
	view_control_ray_dir = vec3(0)
	view_control_plane_normal = vec3(0)
	view_control_plane_origin = vec3(0)
	view_control_plane = false
	view_control_move_flip_axis = [false, false, false]
	view_control_gizmo_draw_hidden = false // v11: primitive suppression flag, see view_control_gizmo_visibility
	view_control_overlay_hidden = false // v23: overlays off for the view being drawn; gizmos/guides hidden, modal controls still run
	// v17 Copy Transform state (see action_copy_transform)
	// v20 Bake Transform state (see action_bake_transform)
	bake_use = [true, true, true, true]
	bake_start = 0
	bake_end = -1
	bake_step = 1
}
