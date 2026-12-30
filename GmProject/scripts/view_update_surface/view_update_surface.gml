/// view_update_surface(view, camera)
/// @arg view
/// @arg camera

function view_update_surface(view, cam)
{
	render_view_current = view
	
	// Render
	render_lights = (view.quality != e_view_mode.FLAT)
	render_particles = view.particles
	render_effects = view.effects
	render_quality = view.quality
	render_watermark = (settings.show && settings.program.show && setting_watermark_custom && collapse_map[?"watermark"])
	
	// v10 viewport resolution scale (default 100% = off, identical call):
	// render internally at 75%/50%, view_draw upscales the surface to the
	// panel via draw_surface_size. Everything downstream keys off
	// render_width/render_height (projection aspect, effect surfaces,
	// selection surface, TAA/sample reset on size change), so it scales
	// consistently. content_* stays in panel pixels: mouse, picking
	// (view_click renders its own full-size surface), place-depth
	// (view_draw, full-size) and modal/box-select coords are untouched.
	// Invalid value or tiny panel falls back to 100% for this frame.
	// v11: the gizmo overlay DRAWING was the leak (see overlay block
	// below): primitive coordinates are surface pixels, not content px.
	var vscale = 1;
	if (setting_viewport_resolution_scale = 0.9 || setting_viewport_resolution_scale = 0.85 || setting_viewport_resolution_scale = 0.8 || setting_viewport_resolution_scale = 0.75 || setting_viewport_resolution_scale = 0.5)
		vscale = setting_viewport_resolution_scale
	var renderw = round(content_width * vscale);
	var renderh = round(content_height * vscale);
	if (renderw < 16 || renderh < 16)
	{
		vscale = 1
		renderw = content_width
		renderh = content_height
	}
	render_start(view.surface, cam, renderw, renderh)
	
	if (view.quality = e_view_mode.RENDER)
		render_high()
	else
		render_low()
	

	// v28 motion paths (Brooks, Blender-like): sample selected
	// object world positions over the whole timeline. Cached --
	// resampling re-evaluates the scene per sample (bake pattern),
	// so it only runs when the signature changes (selection,
	// length, keyframe count or any POS/ROT keyframe value).
	// Max ~121 samples regardless of length. Marker restored.
	if (tl_edit != null && instance_exists(tl_edit) && tl_edit.value[e_value.MOTION_PATH] && timeline_length <= 0)
	{
		// v41 (Brooks): deleting every keyframe makes
		// timeline_length 0, so the sampling block below never
		// runs -- and the cache was never cleared, so the draw
		// block kept drawing the old trajectory forever (stale
		// path with no keyframes left). Clear it here; the draw
		// gate also checks timeline_length as a belt. Adding a
		// keyframe again resamples from the empty signature.
		if (array_length(motion_path_cache_points) > 0 || motion_path_cache_sig != "")
		{
			motion_path_cache_points = [];
			motion_path_cache_frames = [];
			motion_path_cache_tags = [];
			motion_path_cache_keyed = [];
			motion_path_cache_tl = null;
			motion_path_cache_sig = "";
			motion_path_cache_tag_sig = "";
		}
	}
	// v44 (Brooks): FPS dropped moving a leg with the (bent-half)
	// motion path on. Root cause: dragging changes the keyframe
	// POS/ROT/BEND value every frame, so the signature changed
	// every frame and the cache resampled ~121 frames per render
	// -- each sample is bake_transform_evaluate (every timeline's
	// values + two full matrix passes), i.e. ~121 scene
	// evaluations per displayed frame. While a transform
	// interaction is active (gizmo drag, G/R/S/B modal, GG place,
	// motion-path cursor drag, panel dragger, dragging keyframes
	// in the timeline) keep drawing the cached path and skip the
	// signature loop too; the signature is left stale, so the
	// first frame after release/confirm resamples exactly once.
	// Cancelling a modal restores the old values, the signature
	// matches again and no resample happens at all. Only defer
	// when a cache for this object exists -- first enable (or a
	// selection change) still samples immediately.
	// v45 (Brooks): freeze is an MI B-Controls tab toggle
	// ("Freeze motion path while dragging", default ON). Off =
	// never defer: the path resamples live every drag frame
	// (the v44 FPS cost) for a live-updating path.
	var _mp_defer = setting_motion_path_freeze_drag && (view_control_modal || place_gg || motion_path_cursor_drag || timeline_graph_drag_kf != null || window_busy = "rendercontrol" || window_busy = "timelinemovekeyframes" || string_copy(window_busy, max(1, string_length(window_busy) - 3), 4) = "drag") && motion_path_cache_tl = tl_edit && array_length(motion_path_cache_points) > 0;
	if (!_mp_defer && tl_edit != null && instance_exists(tl_edit) && tl_edit.value[e_value.MOTION_PATH] && timeline_length > 0)
	{
		// v36 (Brooks): capture settings ONCE at the marker and use
		// them for every sample. Reading tl_edit.value[...] inside
		// the sample loop read each sample frame's interpolated
		// value: origin offset drifted between keyframes (path
		// moved randomly) and the signature changed every frame
		// while scrubbing/playing, forcing a full ~121-frame
		// scene resample per render (stutter). Range mode now
		// samples the whole timeline once and filters at draw
		// time, so marker movement never invalidates the cache.
		var _mp_custom = tl_edit.value[e_value.MOTION_PATH_CUSTOM_ORIGIN];
		var _mp_bent = tl_edit.value[e_value.MOTION_PATH_ORIGIN_BENT_HALF];
		var _mp_ox = tl_edit.value[e_value.MOTION_PATH_ORIGIN_X];
		var _mp_oy = tl_edit.value[e_value.MOTION_PATH_ORIGIN_Y];
		var _mp_oz = tl_edit.value[e_value.MOTION_PATH_ORIGIN_Z];
		// v43/v93 (Brooks): keyed-only numbers ("Show unkeyed
		// frames" off) is a filter in
		// the Show frame numbers section (like the v40 tag filter),
		// not a within-range sub-option. It only filters the frame
		// numbers at draw time; here it just adds the keyed frames
		// to the sample set so their numbers have a point to sit on
		// (the even sweep alone would skip most keyed frames).
		var _mp_keyed_only = (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS] && tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY]);
		var _mp_start = 0;
		var _mp_end = timeline_length;
		var _sig = string(tl_edit) + "|" + string(_mp_end) + "|" + string(_mp_custom) + string(_mp_bent) + string(_mp_ox) + string(_mp_oy) + string(_mp_oz) + string(_mp_keyed_only);
		// v74 (Brooks): motion path speed stages 1-2. Stage 1
		// measure (counters). Stage 2 stop re-reading everything
		// every frame: the relevant-timeline collection + hash
		// below only reruns when the edit revision, selection,
		// length or captured settings change. Scrubbing/playing
		// reuses the cached signature, so no per-frame keyframe
		// re-reads on a big rig. Any edit bumps the revision
		// (scene_edit_invalidate), so the path cannot go stale.
		motion_path_perf_sig_checks++
		var _mp_sig_key = _sig + "|" + string(scene_edit_revision);
		if (_mp_sig_key = motion_path_sig_key && motion_path_cache_sig != "")
			_sig = motion_path_cache_sig
		else
		{
		motion_path_perf_sig_rebuilds++
		// v52 (Brooks, final-version audit): the signature used
		// to sum only POS/ROT/BEND/SCA_X keyframe values of every
		// timeline, so easing/transition edits, Copy/Driver/IK/
		// Look-at/Limit settings, SCA_Y/Z and reparenting never
		// resampled and the path went stale until an unrelated
		// edit. Now: collect the timelines that can move this
		// object (itself, ancestors, part_of, and every
		// constraint/driver/IK/path target named in live values,
		// defaults or any keyframe, to a fixpoint, plus the
		// inherit-pose source tree), then hash every
		// motion-relevant value of their defaults and keyframes:
		// POS/ROT/SCA/BEND, PATH/IK, and the contiguous
		// ROT_TARGET..LOOK_AT_OFFSET_Z block (Copy Transform,
		// transition/easing, Copy Bend, Bend IK, Drivers, Limit,
		// Look-at).
		// Parent identity and inherit flags are hashed
		// too, so reparenting resamples. Unrelated timelines are
		// skipped, which also keeps the per-frame cost down.
		var _mp_rel = [tl_edit];
		var _mp_target_vids = [e_value.PATH_OBJ, e_value.IK_TARGET, e_value.IK_TARGET_ANGLE, e_value.POS_TARGET, e_value.ROT_TARGET, e_value.SCALE_TARGET, e_value.BEND_TARGET, e_value.BEND_IK_TARGET, e_value.LOOK_AT_TARGET, e_value.IK_CHAIN_TARGET, e_value.IK_CHAIN_POLE_TARGET, e_value.DRIVER1_TARGET, e_value.DRIVER2_TARGET, e_value.DRIVER3_TARGET, e_value.DRIVER4_TARGET, e_value.DRIVER5_TARGET];
		var _mp_rel_changed = true;
		while (_mp_rel_changed)
		{
			_mp_rel_changed = false
			for (var _ri = 0; _ri < array_length(_mp_rel); _ri++)
			{
				var _rtl = _mp_rel[_ri];
				var _cands = [_rtl.parent, _rtl.part_of];
				// Follow path: the path table is built from the
				// path point children, so they are relevant too.
				if (_rtl.type = e_tl_type.PATH)
				{
					var _pstack = [_rtl];
					for (var _psi = 0; _psi < array_length(_pstack); _psi++)
						for (var _pt = 0; _pt < ds_list_size(_pstack[_psi].tree_list); _pt++)
						{
							_cands[array_length(_cands)] = _pstack[_psi].tree_list[|_pt]
							_pstack[array_length(_pstack)] = _pstack[_psi].tree_list[|_pt]
						}
				}
				// Inherit-pose source: matching parts under the
				// model root's parent.
				if (_rtl.part_of != null && instance_exists(_rtl.part_of) && _rtl.part_of.parent != null && _rtl.part_of.parent != app)
				{
					var _stack = [_rtl.part_of.parent];
					for (var _si2 = 0; _si2 < array_length(_stack); _si2++)
					{
						var _node = _stack[_si2];
						_cands[array_length(_cands)] = _node
						for (var _ct = 0; _ct < ds_list_size(_node.tree_list); _ct++)
							_stack[array_length(_stack)] = _node.tree_list[|_ct]
					}
				}
				for (var _tv = 0; _tv < array_length(_mp_target_vids); _tv++)
				{
					var _tvid = _mp_target_vids[_tv];
					_cands[array_length(_cands)] = _rtl.value[_tvid]
					_cands[array_length(_cands)] = _rtl.value_default[_tvid]
					for (var _tk2 = 0; _tk2 < ds_list_size(_rtl.keyframe_list); _tk2++)
						_cands[array_length(_cands)] = _rtl.keyframe_list[|_tk2].value[_tvid]
				}
				for (var _ci = 0; _ci < array_length(_cands); _ci++)
				{
					var _cand = _cands[_ci];
					if (_cand != null && _cand != app && instance_exists(_cand) && !array_contains(_mp_rel, _cand))
					{
						_mp_rel[array_length(_mp_rel)] = _cand
						_mp_rel_changed = true
					}
				}
			}
		}
		var _hash = 5381;
		// v41 (Brooks): explicit keyframe count + position sum in
		// the signature, so any keyframe delete/add/move always
		// resamples even if the hash terms happened to cancel.
		var _kf_total = 0;
		var _pos_sum = 0;
		var _mp_ranges = [[0, e_value.BEND_ANGLE_Z], [e_value.PATH_OBJ, e_value.IK_ANGLE_OFFSET], [e_value.ROT_TARGET, e_value.LOOK_AT_OFFSET_Z], [e_value.GRAPH_POS_X_MODE, e_value.GRAPH_BEND_Z_TRANSITION]]; // v76: graph handles/transitions/keyed flags move the path too
		for (var _ri = 0; _ri < array_length(_mp_rel); _ri++)
		{
			var _rtl = _mp_rel[_ri];
			_hash = motion_path_sig_mix(_hash, real(_rtl))
			_hash = motion_path_sig_mix(_hash, (_rtl.parent != null && _rtl.parent != app) ? real(_rtl.parent) : -1)
			_hash = motion_path_sig_mix(_hash, _rtl.inherit_position + _rtl.inherit_rotation * 2 + _rtl.inherit_scale * 4 + _rtl.inherit_bend * 8 + _rtl.inherit_pose * 16 + _rtl.inherit_rot_point * 32 + _rtl.lock_bend * 64 + _rtl.scale_resize * 128)
			_kf_total += ds_list_size(_rtl.keyframe_list);
			// src -1 = value_default (constraint settings can live
			// there with no keyframes), then each keyframe.
			for (var _src = -1; _src < ds_list_size(_rtl.keyframe_list); _src++)
			{
				var _vals = (_src < 0 ? _rtl.value_default : _rtl.keyframe_list[|_src].value);
				if (_src >= 0)
				{
					_hash = motion_path_sig_mix(_hash, _rtl.keyframe_list[|_src].position)
					_pos_sum += _rtl.keyframe_list[|_src].position;
				}
				for (var _rg = 0; _rg < array_length(_mp_ranges); _rg++)
					for (var _vid = _mp_ranges[_rg][0]; _vid <= _mp_ranges[_rg][1]; _vid++)
						{ _hash = motion_path_sig_mix(_hash, _vals[_vid]); motion_path_perf_hash_values++ }
			}
		}
		_sig += "|" + string(array_length(_mp_rel)) + "|" + string(_kf_total) + "|" + string(_pos_sum) + "|" + string(_hash);
		motion_path_perf_relevant += array_length(_mp_rel)
		motion_path_sig_key = _mp_sig_key
		}
		if (_sig != motion_path_cache_sig)
		{
			var _marker_save = timeline_marker;
			motion_path_cache_points = [];
			motion_path_cache_frames = [];
			// v43: build the sample frame list first -- the even
			// sweep (max ~121) always, so the path line/dots never
			// change with the number filters. With the keyed-frames
			// number filter on, the object's keyed frames (capped at
			// an even 121 subset, lag) are merged in so a number can
			// sit on every (shown) keyed frame.
			var _sample_frames = [];
			var _step = max(1, ceil(max(1, _mp_end - _mp_start) / 120));
			for (var _fr = _mp_start; _fr <= _mp_end; _fr += _step)
				_sample_frames[array_length(_sample_frames)] = _fr;
			if (array_length(_sample_frames) = 0 || _sample_frames[array_length(_sample_frames) - 1] != _mp_end)
				_sample_frames[array_length(_sample_frames)] = _mp_end;
			if (_mp_keyed_only)
			{
				var _keyed_frames = [];
				for (var _kk = 0; _kk < ds_list_size(tl_edit.keyframe_list); _kk++)
				{
					var _kpos = tl_edit.keyframe_list[|_kk].position;
					if (_kpos < _mp_start || _kpos > _mp_end)
						continue
					if (array_length(_keyed_frames) > 0 && _keyed_frames[array_length(_keyed_frames) - 1] = _kpos)
						continue
					_keyed_frames[array_length(_keyed_frames)] = _kpos;
				}
				var _keyed_count = array_length(_keyed_frames);
				var _keyed_show = min(_keyed_count, 121);
				var _merged = [];
				var _si = 0;
				var _ki2 = 0;
				while (_si < array_length(_sample_frames) || _ki2 < _keyed_show)
				{
					var _kfr2 = -1;
					if (_ki2 < _keyed_show)
					{
						var _kindex = (_keyed_count <= 121 ? _ki2 : round(_ki2 * (_keyed_count - 1) / 120));
						_kfr2 = _keyed_frames[_kindex];
					}
					if (_kfr2 >= 0 && (_si >= array_length(_sample_frames) || _kfr2 < _sample_frames[_si]))
					{
						_merged[array_length(_merged)] = _kfr2;
						_ki2++;
					}
					else
					{
						if (_kfr2 = _sample_frames[_si])
							_ki2++;
						_merged[array_length(_merged)] = _sample_frames[_si];
						_si++;
					}
				}
				_sample_frames = _merged;
			}
			motion_path_perf_resamples++
			motion_path_perf_samples += array_length(_sample_frames)
			var _mp_sample_t0 = current_time;
			for (var _sfi = 0; _sfi < array_length(_sample_frames); _sfi++)
			{
				bake_transform_evaluate(_sample_frames[_sfi], true);
				motion_path_cache_points[array_length(motion_path_cache_points)] = motion_path_origin_point(tl_edit, _mp_custom, _mp_bent, _mp_ox, _mp_oy, _mp_oz);
				motion_path_cache_frames[array_length(motion_path_cache_frames)] = _sample_frames[_sfi];
			}
			motion_path_perf_sample_ms += current_time - _mp_sample_t0
			bake_transform_evaluate(_marker_save, true);
			timeline_marker_previous = _marker_save;
			motion_path_cache_tl = tl_edit;
			motion_path_cache_sig = _sig;
			motion_path_cache_tag_sig = "" // v40: frames changed, remap tags below
		}
		// v40 (Brooks): KEYFRAME_TAG per cached frame, for the
		// frame-number tag filter. Refreshed only when tags/count
		// change and WITHOUT resampling the scene (two-pointer
		// merge, cached frames and keyframes both ascending), so
		// retagging a keyframe never causes the v36 stutter.
		// v74: tag/keyed map only rescans keyframes after an edit.
		if (motion_path_tag_revision != scene_edit_revision || motion_path_cache_tag_sig = "")
		{
		var _tag_sum = ds_list_size(tl_edit.keyframe_list) * 1000003;
		for (var _tk = 0; _tk < ds_list_size(tl_edit.keyframe_list); _tk++)
		{
			var _ttag = tl_edit.keyframe_list[|_tk].value[e_value.KEYFRAME_TAG];
			if (is_real(_ttag)) _tag_sum += _ttag * (_tk + 1);
		}
		var _tag_sig = string(tl_edit) + "|" + string(array_length(motion_path_cache_frames)) + "|" + string_format(_tag_sum, 1, 4);
		if (_tag_sig != motion_path_cache_tag_sig && motion_path_cache_tl = tl_edit)
		{
			motion_path_cache_tags = array_create(array_length(motion_path_cache_frames), 0);
			motion_path_cache_keyed = array_create(array_length(motion_path_cache_frames), 0); // v43
			var _tki = 0;
			var _tkcount = ds_list_size(tl_edit.keyframe_list);
			for (var _ti = 0; _ti < array_length(motion_path_cache_frames); _ti++)
			{
				while (_tki < _tkcount && tl_edit.keyframe_list[|_tki].position < motion_path_cache_frames[_ti])
					_tki++
				if (_tki < _tkcount && tl_edit.keyframe_list[|_tki].position = motion_path_cache_frames[_ti])
				{
					motion_path_cache_keyed[_ti] = 1; // v43: cached frame is a keyed frame
					var _ftag = tl_edit.keyframe_list[|_tki].value[e_value.KEYFRAME_TAG];
					if (is_real(_ftag)) motion_path_cache_tags[_ti] = _ftag;
				}
			}
			motion_path_cache_tag_sig = _tag_sig;
		}
		motion_path_tag_revision = scene_edit_revision
		}
	}

	// v18 (Brooks): Blender tools work with the overlay disabled.
	// Modal begin/update/release, box select, gizmos and axis guides
	// all lived inside if (view.gizmos), so with overlays off G/R/S
	// requests never started and a running gesture could not cancel.
	// The block now also runs while a Blender gesture is pending/
	// active on this view (or GG placing); plain overlay shapes and
	// idle gizmos still respect the toggle.
	// v23 (Brooks): overlays off must show NO gizmos or guidelines
	// either -- v18 let the modal gizmo/guides/marker draw. The
	// overlay flag below suppresses gizmo primitives (via
	// view_control_gizmo_show), axis guides, bend guides, the pivot
	// marker and the box-select rectangle, while every modal
	// begin/update/confirm/cancel path still runs.
	var blender_active = setting_blender_modal_controls && ((view_control_modal_pending != "" && view = view_control_modal_pending_view) || (view_control_modal && view_control_edit_view = view) || (view_control_box_select && view = view_control_box_view) || place_gg);
	if (view.gizmos || blender_active)
	{
		// Selection
		if (view.gizmos && tl_edit_amount > 0)
			view.surface_select = render_select(e_render_mode.SELECT, view.surface_select)
		
		// Shapes and controls
		if (surface_exists(render_target))
		{
			surface_set_target(render_target)
			{
				// v11 ROOT CAUSE of the displaced gizmo/origin marker at
				// <100%: 2D primitive draws ignore the camera ortho.
				// PrimitiveRenderer::SubmitBatch submits
				// MVP = GFX->surface->ortho (Ortho(0, surface_w,
				// surface_h, 0)), so primitive coordinates are always
				// SURFACE pixels. v10 set a content-size ortho via
				// render_set_projection_ortho, which only changes the
				// 3D view/proj matrices, and drew the overlay in content
				// coordinates into the smaller surface: a point at
				// content x landed at surface x, then the present
				// upscale moved it to x / vscale on screen (2x at 50%,
				// clipped past the edge) -- the "3D cursor moves away".
				// Fix: logical coordinates stay in content pixels
				// everywhere (view_shape_project, mouse - content_x,
				// hit-testing, modal, box-select logic); only the draw
				// boundary scales by render/content (exact ratio, so
				// rounding of renderw/renderh cannot drift the edges).
				// At 100% both scales are 1 and drawing is unchanged.
				view_control_overlay_hidden = !view.gizmos // v23: draw suppression only, controls still run
				view_overlay_scale_x = renderw / content_width
				view_overlay_scale_y = renderh / content_height
				
				// Shapes (overlay only; v18)
				if (view.gizmos)
				with (obj_timeline)
				{
					with (app)
					{
						var tl = other.id;
						if (tl.hide || !tl.value_inherit[e_value.VISIBLE])
							continue
						
						draw_set_color((tl.selected || tl.parent_is_selected) ? c_white : c_controls)
						
						if (tl.type = e_tl_type.SPOT_LIGHT)
							view_shape_spotlight(tl)
						else if (tl.type = e_tl_type.POINT_LIGHT)
							view_shape_pointlight(tl)
						else if (tl.type = e_tl_type.CAMERA && tl != cam)
							view_shape_camera(tl)
						else if (tl.type = e_temp_type.PARTICLE_SPAWNER)
							view_shape_particles(tl)
						else if (tl.type = e_tl_type.PATH)
							view_shape_path(view, tl)
						
						if (dev_mode_show_bones && tl.selected && tl.type = e_tl_type.BODYPART && array_length(tl.part_joints_pos) > 0)
						{
							// Draw bones
							for (var i = 0; i < 2; i++)
								view_shape_bone(tl.part_joints_pos[i], point3D_distance(tl.part_joints_pos[i], tl.part_joints_pos[i + 1]), tl.part_joints_bone_matrix[i])
						}
					}
				}
				
				// Modal controls (Blender-style): start session requested via keyboard
				if (view_control_modal_pending != "" && view = view_control_modal_pending_view)
				{
					view_control_modal_begin(view_control_modal_pending, view)
					view_control_modal_pending = ""
					view_control_modal_pending_view = null
				}
				
				view_control_box_select_update(view) // Modal controls (Blender-style)
				var pivotpos = view_control_pivot_world_current(); // v14: always defined (guides/marker/gizmos)
				
				// Controls (v18: also during a modal gesture with
				// overlay off; v23: their gizmos/guides/marker do
				// not draw then, only the modal updates run)
				if (tl_edit != null && tl_edit != cam && (view.gizmos || view_control_modal))
				{
					var vis = tl_edit.render_visible;
					
					// Update 2D position
					tl_edit.world_pos_2d = view_shape_project(tl_edit.world_pos)
					tl_edit.world_pos_2d_error = (point3D_project_error || tl_edit.world_pos_2d[X] < 0 || tl_edit.world_pos_2d[Y] < 0 || tl_edit.world_pos_2d[X] >= content_width || tl_edit.world_pos_2d[Y] >= content_height)
					
					if (vis)
					{
						view_control_ratio = 1//max(1, (100 / content_height) * 1.25)
						
						if (tl_edit.value_type[e_value_type.TRANSFORM_SCA] && (setting_tool_scale || setting_tool_transform || (view_control_modal && view_control_modal_mode = "scale")))
							view_control_scale(view)
						
						if (tl_edit.value_type[e_value_type.CAMERA] && tl_edit.value[e_value.CAM_ROTATE])
							view_control_camera(view)
						
						if (tl_edit.value_type[e_value_type.TRANSFORM_POS] && (setting_tool_move || setting_tool_transform || (view_control_modal && view_control_modal_mode = "move")))
							view_control_move(view)
						
						if (tl_edit.value_type[e_value_type.TRANSFORM_ROT] && (setting_tool_rotate || setting_tool_transform || (view_control_modal && view_control_modal_mode = "rotate")))
							view_control_rotate(view)
						
						if (tl_edit.value_type[e_value_type.TRANSFORM_BEND] && setting_tool_bend)
							view_control_bend(view)
						
						view.control_mouseon_last = view.control_mouseon
						view.control_mouseon = null
						
						if (window_busy = "rendercontrol" && view_control_edit_view = view)
							app_mouse_wrap(content_x, content_y, content_width, content_height)
						
					if (view.gizmos && tl_edit.value_type[e_value_type.TRANSFORM_POS]) // v23: no pivot marker with overlays off
					{
						pivotpos = view_control_pivot_world_current() // v14: after controls moved it
						var pcoord = point3D_project(pivotpos, view_proj_matrix, content_width, content_height);
						if (!point3D_project_error)
							draw_circle_ext((pcoord[X] + 1) * view_overlay_scale_x, (pcoord[Y] + 1) * view_overlay_scale_y, 6 * view_overlay_scale_x, false, 64, c_white, 1)
					}
					}
				}
				

				// v28 motion path draw: path-colour line + frame dots,
				// current-frame sample highlighted. Overlay only.
				if (view.gizmos && tl_edit != null && instance_exists(tl_edit) && tl_edit.value[e_value.MOTION_PATH] && timeline_length > 0 && motion_path_cache_tl = tl_edit && array_length(motion_path_cache_points) > 0)
				{
					var _prev = null;
					var _mp_rf_draw = max(1, tl_edit.value[e_value.MOTION_PATH_RANGE_FRAMES]);
					var _mp_tag_filter = tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBER_TAG]; // v40: 0 = all numbers
					var _mp_keyed_filter = tl_edit.value[e_value.MOTION_PATH_KEYED_ONLY]; // v43/v93: stored keyed-only; UI switch is inverted "Show unkeyed frames"
					// v89 (Brooks): numbers draw from the dedicated
					// 24pt font scaled DOWN (numscale * 8/24), crisp
					// at every 0.5-3x setting, centred above the
					// point with a fixed gap so they never drift.
					// Font/filter set once around the loop, restored
					// after; sampling and filters untouched.
					var _numscale = clamp(setting_motion_path_number_scale, 0.5, 3); // v51 (Brooks): Settings number display scale
					var _numdrawscale = _numscale * 8 / 24;
					var _numoldfont = draw_get_font();
					var _numoldfilter = gpu_get_tex_filter();
					if (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS])
					{
						draw_set_font(font_motion_path_number)
						draw_set_halign(fa_center)
						draw_set_valign(fa_bottom)
						gpu_set_tex_filter(true)
					}
					for (var _i = 0; _i < array_length(motion_path_cache_points); _i++)
					{
						// v36: within-range is a draw filter over the
						// full-timeline cache (no resample on scrub).
						if (tl_edit.value[e_value.MOTION_PATH_RANGE] && abs(motion_path_cache_frames[_i] - timeline_marker) > _mp_rf_draw)
						{
							_prev = null;
							continue;
						}
						var _coord = point3D_project(motion_path_cache_points[_i], view_proj_matrix, content_width, content_height);
						if (point3D_project_error)
						{
							_prev = null;
							continue;
						}
						var _px = (_coord[X] + 1) * view_overlay_scale_x;
						var _py = (_coord[Y] + 1) * view_overlay_scale_y;
						if (_prev != null)
							draw_line_ext(_prev[0], _prev[1], _px, _py, tl_edit.value[e_value.MOTION_PATH_COLOR], 0.85);
						var _cur = (motion_path_cache_frames[_i] = round(timeline_marker));
						draw_circle_ext(_px, _py, (_cur ? 5 : 2.5) * view_overlay_scale_x, false, 24, _cur ? c_white : tl_edit.value[e_value.MOTION_PATH_COLOR], 0.95);
						if (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS])
						{
							// v40 (Brooks): tag filter -- a picked tag
							// shows only numbers at keyframes with
							// that colour tag (sampled non-keyed
							// points have tag 0, so they drop out).
							// Numbers at tagged keyframes draw in
							// the tag colour; untagged keep path colour.
							var _ptag = (_i < array_length(motion_path_cache_tags) ? motion_path_cache_tags[_i] : 0);
							var _pkeyed = (_i < array_length(motion_path_cache_keyed) ? motion_path_cache_keyed[_i] : 0);
							if ((_mp_tag_filter = 0 || _ptag = _mp_tag_filter) && (!_mp_keyed_filter || _pkeyed))
							{
								var _numcol = tl_edit.value[e_value.MOTION_PATH_COLOR];
								if (is_real(_ptag) && _ptag >= 1 && _ptag <= array_length(setting_theme.accent_list))
									_numcol = setting_theme.accent_list[_ptag - 1];
								var _numoldcol = draw_get_color();
								draw_set_color(_numcol)
								draw_text_transformed(_px, _py - 4, string(motion_path_cache_frames[_i]), _numdrawscale, _numdrawscale, 0)
								draw_set_color(_numoldcol)
							}
						}
						_prev = [_px, _py];
					}
					if (tl_edit.value[e_value.MOTION_PATH_FRAME_NUMBERS])
					{
						gpu_set_tex_filter(_numoldfilter)
						draw_set_font(_numoldfont)
						draw_set_halign(fa_left)
						draw_set_valign(fa_top)
					}
				}

				// v29 custom origin 3D cursor: ring in path colour,
				// click-drag moves offset in view plane (normal drag);
				// offset also editable in properties (draggers) and
				// object itself moves with Blender G/R/S as usual.
				if (view.gizmos && tl_edit != null && instance_exists(tl_edit) && tl_edit.value[e_value.MOTION_PATH] && tl_edit.value[e_value.MOTION_PATH_CUSTOM_ORIGIN])
				{
					var _op = motion_path_origin_point(tl_edit, true, tl_edit.value[e_value.MOTION_PATH_ORIGIN_BENT_HALF], tl_edit.value[e_value.MOTION_PATH_ORIGIN_X], tl_edit.value[e_value.MOTION_PATH_ORIGIN_Y], tl_edit.value[e_value.MOTION_PATH_ORIGIN_Z]);
					var _oc = point3D_project(_op, view_proj_matrix, content_width, content_height);
					if (!point3D_project_error)
					{
						var _ox = (_oc[X] + 1) * view_overlay_scale_x; var _oy = (_oc[Y] + 1) * view_overlay_scale_y;
						draw_circle_ext(_ox, _oy, 9 * view_overlay_scale_x, true, 32, tl_edit.value[e_value.MOTION_PATH_COLOR], 1)
						draw_circle_ext(_ox, _oy, 2 * view_overlay_scale_x, false, 16, tl_edit.value[e_value.MOTION_PATH_COLOR], 1)
						// v46 (Brooks): hit-test was mouse_x/mouse_y (window
						// coords) against _ox/_oy (content coords), off by
						// content_x/content_y, so the ring drag never started
						// and the click fell through to viewclick/camera/gizmo.
						// Every other overlay hit-test uses mouse_x - content_x.
						// Grabbing also sets window_busy so view_update click/
						// camera handling and gizmo continuation cannot fight
						// the drag (suffix "drag" keeps the v44/v45 freeze).
						if (mouse_left_pressed && content_mouseon && point_distance(mouse_x - content_x, mouse_y - content_y, _ox / view_overlay_scale_x, _oy / view_overlay_scale_y) < 14)
						{
							motion_path_cursor_drag = true
							window_busy = "motionpathcursordrag"
						}
					}
					if (motion_path_cursor_drag)
					{
						if (mouse_left)
						{
							// Direct value edit while dragging (smooth, no
							// history spam); persisted on release below. No
							// cache_sig clear: origin is in the signature, so
							// freeze-on resamples once after release and
							// freeze-off resamples live.
							tl_edit.value[e_value.MOTION_PATH_ORIGIN_X] += mouse_dx * 0.05
							tl_edit.value[e_value.MOTION_PATH_ORIGIN_Z] -= mouse_dy * 0.05
							project_changed = true
						}
						else
						{
							motion_path_cursor_drag = false
							if (window_busy = "motionpathcursordrag")
								window_busy = ""
							// v46: write dragged offset into the keyframe
							// (undoable); before it lived only in value[]
							// and was lost on save/reload.
							action_tl_frame_motion_path_origin_x(tl_edit.value[e_value.MOTION_PATH_ORIGIN_X], false)
							action_tl_frame_motion_path_origin_z(tl_edit.value[e_value.MOTION_PATH_ORIGIN_Z], false)
						}
					}
				}
				// v12 axis guide lines (Brooks): modal G/R/S red/green/blue
				// through pivot along orientation axes, 50% transparent;
				// locked axis brighter (0.9) + thicker (3 lines).
				if (view.gizmos && setting_blender_modal_controls && setting_axis_guides && tl_edit != null && // v23/v57: no guidelines with overlays or Blender controls off
					((view_control_modal && ((view_control_modal_mode = "move" && setting_axis_guides_move) || (view_control_modal_mode = "rotate" && setting_axis_guides_rotate) || (view_control_modal_mode = "scale" && setting_axis_guides_scale))) || (place_gg && setting_axis_guides_place)))
				{
					// v13 (Brooks): guides anchored at the 3D cursor /
					// origin marker (same pivotpos, same +1 draw offset),
					// drawn in screen space on top of the viewport (this
					// overlay pass has no depth test), and ALL THREE axes
					// always visible: an axis pointing at the camera used
					// to project to a point (or error behind camera at
					// full length) and vanish, leaving only 2 axes. Now
					// direction comes from a short probe, length is at
					// least 48px each way, and a camera-facing axis gets
					// a stub at a fixed screen angle + coloured dot.
					var _guide_colors = [c_control_red, c_control_green, c_control_blue];
					var _cen = point3D_project(pivotpos, view_proj_matrix, content_width, content_height);
					if (!point3D_project_error)
					{
						var _cx = _cen[X] + 1;
						var _cy = _cen[Y] + 1;
						for (var _ax = 0; _ax < 3; _ax++)
						{
							var _od = view_control_orientation_axis(_ax);
							var _dir = _od[1];
							var _probe = point3D_project(point3D_add(pivotpos, _dir), view_proj_matrix, content_width, content_height);
							var _sdx = 0;
							var _sdy = 0;
							if (!point3D_project_error)
							{
								_sdx = _probe[X] - _cen[X];
								_sdy = _probe[Y] - _cen[Y];
							}
							var _slen = sqrt(_sdx * _sdx + _sdy * _sdy);
							var _half = setting_axis_guides_length;
							if (_slen < 0.5)
							{
								// Camera-facing axis: fixed-angle stub.
								var _ang = 45 + _ax * 60;
								_sdx = dcos(_ang);
								_sdy = -dsin(_ang);
								_half = 48;
							}
							else
							{
								_sdx /= _slen;
								_sdy /= _slen;
								_half = max(48, _slen * setting_axis_guides_length);
							}
							var _x1 = _cx - _sdx * _half;
							var _y1 = _cy - _sdy * _half;
							var _x2 = _cx + _sdx * _half;
							var _y2 = _cy + _sdy * _half;
							var _locked = (view_control_modal_axis = _ax);
							var _alpha = (_locked ? min(1, setting_axis_guides_opacity + 0.4) : setting_axis_guides_opacity);
							draw_line_ext(_x1 * view_overlay_scale_x, _y1 * view_overlay_scale_y, _x2 * view_overlay_scale_x, _y2 * view_overlay_scale_y, _guide_colors[_ax], _alpha)
							draw_circle_ext(_cx * view_overlay_scale_x, _cy * view_overlay_scale_y, 3 * view_overlay_scale_x, false, 32, _guide_colors[_ax], _alpha)
							if (_locked)
							{
								draw_line_ext(_x1 * view_overlay_scale_x, (_y1 + 1) * view_overlay_scale_y, _x2 * view_overlay_scale_x, (_y2 + 1) * view_overlay_scale_y, _guide_colors[_ax], _alpha)
								draw_line_ext((_x1 + 1) * view_overlay_scale_x, _y1 * view_overlay_scale_y, (_x2 + 1) * view_overlay_scale_x, _y2 * view_overlay_scale_y, _guide_colors[_ax], _alpha)
							}
						}
					}
				}

				// Alpha fix (v11: surface pixels, so render size, not content)
				gpu_set_blendmode_ext(bm_src_color, bm_one)
				draw_box(0, 0, render_width, render_height, false, c_black, 1)
				gpu_set_blendmode(bm_normal)
			}
			surface_reset_target()
			// v11: overlay draw scale applies only inside the block above;
			// every other primitive draw (UI, present, place) is 1:1.
			view_overlay_scale_x = 1
			view_overlay_scale_y = 1
			view_control_overlay_hidden = false // v23: per-view draw flag, never leaks to UI/other view
		}
	}

	// v11: no ortho restore needed. The v10 gizmo ortho never affected
	// primitive draws (surface ortho does), and the place-selection
	// surface below is render-sized and drawn 1:1 in surface pixels;
	// render_world_start resets the 3D projection when it renders.
	
	// Placed objects
	if (place_tl != null)
		view.surface_select = render_select(e_render_mode.PLACE, view.surface_select)
	
	view.surface = render_done()
	render_lights = true
	render_particles = true
}

/// motion_path_origin_point(tl, custom, bent_half, ox, oy, oz)
/// @desc v36 (Brooks): world point the motion path traces.
/// Custom origin offset is transformed by the object matrix; with
/// bent-half on (body part with a bend part) the bend matrix is
/// pre-multiplied exactly like Copy Position/Rotation bent-half
/// (tl_update_matrix), so the cursor/path parent to the bent
/// (lower) half. Before v36 MOTION_PATH_ORIGIN_BENT_HALF was
/// never read outside the UI, so the toggle did nothing.
function motion_path_origin_point(tl, custom, bent_half, ox, oy, oz)
{
	if (!custom)
		return point3D(tl.world_pos[X], tl.world_pos[Y], tl.world_pos[Z])
	var mat = tl.matrix;
	if (bent_half && tl.type = e_tl_type.BODYPART && tl.model_part != null && tl.model_part.bend_part != null)
	{
		var bendangle = vec3(tl.value_inherit[e_value.BEND_ANGLE_X], tl.value_inherit[e_value.BEND_ANGLE_Y], tl.value_inherit[e_value.BEND_ANGLE_Z]);
		mat = matrix_multiply(copy_bend_matrix_cached(tl, bendangle), mat)
	}
	return point3D_mul_matrix(point3D(ox, oy, oz), mat)
}

/// motion_path_sig_mix(hash, val)
/// @desc v52: rolling hash for the motion-path cache signature.
/// Numbers (incl. bools and target instance ids) are quantized
/// and mixed mod 2^31-1 so small edits cannot cancel out in a
/// plain sum; strings (transition names) hash per character;
/// null mixes a fixed sentinel distinct from 0.
function motion_path_sig_mix(hash, val)
{
	if (is_string(val))
	{
		for (var i = 1; i <= string_length(val); i++)
			hash = motion_path_sig_mix(hash, ord(string_char_at(val, i)))
		return hash
	}
	var term = -987654321;
	if (is_real(val))
		term = round(val * 4096)
	term = term - floor(term / 2147483647) * 2147483647
	hash = hash * 33 + term
	hash = hash - floor(hash / 2147483647) * 2147483647
	return hash
}
