/// tl_value_set(valueid, value, add, [multiply])
/// @arg valueid
/// @arg value
/// @arg add
/// @arg [multiply]
/// @desc Adds the given value to all selected timelines.

function tl_value_set()
{
	scene_edit_invalidate() // v74/v75: value edit or undo/redo restore
	if (history_undo)
	{
		// Restore keyframes FIRST, while the recorded indices
		// still point at the same keyframes. Destroying the
		// created keyframe first shifted every later index,
		// so its pre-edit values (incl. graph keyed flags)
		// landed on the NEXT keyframe, corrupting/unkeying it.
		// Restore keyframes
		for (var k = 0; k < history_data.kf_set_amount; k++)
		{
			var kflist = save_id_find(history_data.kf_set_tl_save_id[k]).keyframe_list;
			var kfindex = history_data.kf_set_index[k];
			if (kfindex < ds_list_size(kflist))
			{
				with (kflist[|kfindex])
					for (var v = 0; v < history_data.par_set_amount; v++)
						value[history_data.value[v]] = tl_value_find_save_id(history_data.value[v], history_data.kf_set_new_value[k, v], history_data.kf_set_old_value[k, v])
			}
		}
		// Remove keyframes created by the edit
		for (var k = 0; k < history_data.kf_add_amount; k++)
			with (save_id_find(history_data.kf_add_tl_save_id[k]))
				with (keyframe_list[|history_data.kf_add_index[k]])
					instance_destroy()
	}
	else if (history_redo)
	{
		// Add keyframes
		for (var k = 0; k < history_data.kf_add_amount; k++)
			with (save_id_find(history_data.kf_add_tl_save_id[k]))
				tl_keyframe_add(history_data.kf_add_pos[k], null, true)
		
		// Restore keyframes
		for (var k = 0; k < history_data.kf_set_amount; k++)
			with (save_id_find(history_data.kf_set_tl_save_id[k]).keyframe_list[|history_data.kf_set_index[k]])
				for (var v = 0; v < history_data.par_set_amount; v++) 
					value[history_data.value[v]] = tl_value_find_save_id(history_data.value[v], history_data.kf_set_old_value[k, v], history_data.kf_set_new_value[k, v])
		
		// Graph mode redo of an edit that created its keyframe:
		// tl_keyframe_add above re-split every custom channel
		// and defaulted every channel keyed again. Re-apply
		// affected-only, like the original edit did, so redo
		// does not add keys back onto untouched channels.
		var redohasflags = false;
		for (var v4 = 0; v4 < history_data.par_set_amount; v4++)
		{
			for (var c4 = 0; c4 < 12; c4++)
				if (history_data.value[v4] = graph_curve_keyed_vid(c4))
					redohasflags = true
		}
		if (redohasflags && history_data.kf_add_amount > 0)
		{
			for (var k3 = 0; k3 < history_data.kf_set_amount; k3++)
			{
				var redotl = save_id_find(history_data.kf_set_tl_save_id[k3]);
				if (redotl = null || ds_list_size(redotl.keyframe_list) <= 1)
					continue
				var redokf = redotl.keyframe_list[|history_data.kf_set_index[k3]];
				var redoaffected = array_create(12, false);
				for (var v3 = 0; v3 < history_data.par_set_amount; v3++)
				{
					var redochan = graph_curve_channel(history_data.value[v3]);
					if (redochan >= 0 && is_real(history_data.kf_set_old_value[k3, v3]) && is_real(history_data.kf_set_new_value[k3, v3]) &&
						abs(history_data.kf_set_new_value[k3, v3] - history_data.kf_set_old_value[k3, v3]) > snap_min)
						redoaffected[redochan] = true
				}
				graph_curve_split_restore_channels(redokf, redoaffected)
				for (var c3 = 0; c3 < 12; c3++)
				{
					if (!redoaffected[c3])
						redokf.value[graph_curve_keyed_vid(c3)] = 0
				}
			}
		}
	}
	else
	{
		var vid, val, add, mul, tlcount;
		vid = argument[0]
		val = argument[1]
		add = argument[2]
		mul = (argument_count > 3 ? argument[3] : false)
		tlcount = 0
		
		// Modify timelines
		with (obj_timeline)
		{
			if (!selected)
				continue
			
			if (history_data.scale_link_drag)
			{
				if (history_data.par_set_n = history_data.par_set_amount)
					history_data.tl_set_old_value[tlcount, history_data.par_set_n] = tl_value_get_save_id(vid, value[vid])
				
				value[vid] = history_data.tl_set_old_value[tlcount, history_data.par_set_n]
			}
			
			if (vid = e_value.SOUND_OBJ && value[e_value.SOUND_OBJ] != null)
				value[e_value.SOUND_OBJ].count--
			
			var nval;
			if (tl_value_is_string(vid) || tl_value_is_texture(vid) || tl_value_is_obj(vid))
				nval = val
			else if (mul)
				nval = value[vid] * val;
			else
				nval = value[vid] * add + val;
			
			if (value[vid] != nval)
				update_matrix = true
			
			value[vid] = tl_value_clamp(vid, nval)
			
			if (vid = e_value.SOUND_OBJ && value[e_value.SOUND_OBJ] != null)
				value[e_value.SOUND_OBJ].count++
			
			tlcount++
		}
		
		// Graph mode: changing a transform
		// channel keys that channel on the edited keyframes
		// (a fresh keyframe started unkeyed everywhere, so
		// only affected channels get a key). A channel only
		// counts as affected when its value actually changes:
		// the viewport move/scale gizmos write all three axes
		// every drag frame, including a zero delta for the
		// axes not being dragged, and those untouched axes
		// must not get a key. Flag flips are recorded below
		// as their own history value, so undo unkeys again.
		// Combine only merges same script+axis edits, so a
		// stale flag entry from the first call of a drag
		// still describes that whole drag.
		var graphchannel = graph_curve_channel(vid);
		var keyedvid = (graphchannel >= 0 && app.timeline_graph_show) ? graph_curve_keyed_vid(graphchannel) : -1;
		var flagold = [];
		var flagnew = [];
		
		// Save and modify keyframes
		for (var k = 0; k < history_data.kf_set_amount; k++)
		{
			with (save_id_find(history_data.kf_set_tl_save_id[k]).keyframe_list[|history_data.kf_set_index[k]])
			{
				if (history_data.par_set_n = history_data.par_set_amount)
					history_data.kf_set_old_value[k, history_data.par_set_n] = tl_value_get_save_id(vid, value[vid])
				
				if (history_data.scale_link_drag)
					value[vid] = history_data.kf_set_old_value[k, history_data.par_set_n]
				
				var oldval = value[vid];
				var nval;
				if (tl_value_is_string(vid) || tl_value_is_texture(vid) || tl_value_is_obj(vid))
					nval = val
				else if (mul)
					nval = value[vid] * val;
				else
					nval = value[vid] * add + val;
				
				value[vid] = tl_value_clamp(vid, nval)
				
				history_data.kf_set_new_value[k, history_data.par_set_n] = tl_value_get_save_id(vid, value[vid])
				
				if (keyedvid >= 0)
				{
					flagold[k] = is_real(value[keyedvid]) ? value[keyedvid] : 1
					// Only a channel the edit actually
					// affects gets a key. Gizmo/camera
					// writes are deltas (add): an untouched
					// axis carries a zero delta, so it must
					// not key, even when this keyframe's
					// stored value for that channel is stale
					// (copied when the keyframe was created
					// for another channel) and differs from
					// the curve. Absolute writes (property
					// field, paste, reset) are the user
					// setting that channel, so they key it.
					// snap_min covers sub-snap residue.
					var affected = true;
					if (mul)
						affected = abs(val - 1) > snap_min
					else if (add)
						affected = abs(val) > snap_min
					flagnew[k] = flagold[k]
					if (affected && ((!add && !mul) || (is_real(oldval) && is_real(value[vid]) && abs(value[vid] - oldval) > snap_min)))
						flagnew[k] = 1
					value[keyedvid] = flagnew[k]
				}
			}
		}
		
		if (copy_constraint_is_target_value(vid))
			app.copy_constraint_cache_dirty = true // v72: target picked/cleared in UI
		history_data.value[history_data.par_set_n] = vid
		history_data.par_set_n++
		history_data.par_set_amount = max(history_data.par_set_amount, history_data.par_set_n)
		
		// Always record the flag entry, flip or not: during a
		// combined drag (viewport XYZ writes three axes per
		// frame) the history slots must stay in the same order
		// every frame, or a flag entry that only appears on
		// the first frame shifts the following axes' slots.
		// On combine frames keep the original old flag, so
		// undo still unkeys a channel keyed mid-drag.
		if (keyedvid >= 0)
		{
			for (var k2 = 0; k2 < history_data.kf_set_amount; k2++)
			{
				if (history_data.par_set_n = history_data.par_set_amount)
					history_data.kf_set_old_value[k2, history_data.par_set_n] = flagold[k2]
				history_data.kf_set_new_value[k2, history_data.par_set_n] = flagnew[k2]
			}
			history_data.value[history_data.par_set_n] = keyedvid
			history_data.par_set_n++
			history_data.par_set_amount = max(history_data.par_set_amount, history_data.par_set_n)
		}
		
		return 0
	}
	
	// For undo / redo
	with (obj_timeline)
	{
		cam_goalzoom = null
		tl_update_values()
	}
		
	with (app)
	{
		tl_update_length()
		tl_update_matrix()
		app_update_tl_edit()
	}
}
