/// tl_value_set_start(script, combine)
/// @arg script
/// @arg combine

function tl_value_set_start(script, combine)
{
	with (app)
	{
		action_tl_play_break()
		timeline_marker = round(timeline_marker)
	}
	
	// Graph mode: moving/editing must not change a selected
	// keyframe away from the marker (stock behaviour). Edits
	// target the marker keyframe instead, creating one if needed.
	var graph = app.timeline_graph_show;
	// Graph mode: a keyframe created by moving/changing
	// the object keys only the affected channels
	// (tl_value_set marks each changed channel keyed),
	// not every channel everywhere.
	var channelmode = graph;
	
	// Used only in here
	with (obj_keyframe)
	{
		edit = selected && (!graph || position = app.timeline_marker)
		created = false
	}
	
	// Add new keyframes
	with (obj_timeline)
	{
		if (!selected || (keyframe_select != null && !graph))
			continue
		
		// If marker is on a keyframe, edit that, if not, add new keyframe
		if (keyframe_current && keyframe_current.position = app.timeline_marker)
			keyframe_current.edit = true
		else
		{
			var newkf = tl_keyframe_add(app.timeline_marker, null, true);
			newkf.created = true
			newkf.edit = true
			combine = false
			if (channelmode && ds_list_size(keyframe_list) > 1)
			{
				// Start unkeyed on EVERY transform channel;
				// tl_value_set keys only what actually
				// changes. Even channels the insert split a
				// custom curve on start unkeyed: moving X
				// inside Y's custom segment must not add a
				// Y point (tl_value_set_done restores Y's
				// split handles if Y was not affected). The
				// very first keyframe keys everything, so
				// the object's current pose is the base pose
				// instead of snapping to defaults.
				for (var c = 0; c < 12; c++)
					newkf.value[graph_curve_keyed_vid(c)] = 0
			}
		}
	}
	
	// Register history
	history_pop()
	
	// Graph mode: only merge repeated edits into the previous
	// history entry when they target the exact same keyframes,
	// so moving the marker cannot retarget an old entry (which
	// would edit the previous keyframe again).
	if (graph && combine && history_amount > 0 &&
		history[0].par_script = script &&
		history[0].save_axis_edit = axis_edit)
	{
		var editamount = 0;
		var matchamount = 0;
		var prevhistory = history[0];
		with (obj_keyframe)
		{
			if (edit)
			{
				editamount++
				var sid = save_id_get(timeline);
				var idx = ds_list_find_index(timeline.keyframe_list, id);
				for (var k = 0; k < prevhistory.kf_set_amount; k++)
				{
					if (prevhistory.kf_set_tl_save_id[k] = sid && prevhistory.kf_set_index[k] = idx)
					{
						matchamount++
						break
					}
				}
			}
		}
		if (editamount != history[0].kf_set_amount || matchamount != editamount)
			combine = false
	}
	if (combine && history_amount > 0 &&
		history[0].par_script = script &&
		history[0].save_axis_edit = axis_edit)
		history_data = history[0]
	else
	{
		history_push()
		
		history_data = new_history(tl_value_set)
		history_data.par_script = script
		
		history_data.par_set_amount = 0
		history_data.graph_pruned = false
		history_data.kf_add_amount = 0
		history_data.kf_set_amount = 0
		
		with (obj_keyframe)
		{
			if (created)
			{
				history_data.kf_add_tl_save_id[history_data.kf_add_amount] = save_id_get(timeline)
				history_data.kf_add_index[history_data.kf_add_amount] = ds_list_find_index(timeline.keyframe_list, id)
				history_data.kf_add_pos[history_data.kf_add_amount] = position
				history_data.kf_add_amount++
			}
			
			if (edit)
			{
				history_data.kf_set_tl_save_id[history_data.kf_set_amount] = save_id_get(timeline)
				history_data.kf_set_index[history_data.kf_set_amount] = ds_list_find_index(timeline.keyframe_list, id)
				history_data.kf_set_amount++
			}
		}
		
		history[0] = history_data
		
		log("Action", script_get_name(script))
	}
	
	history_data.par_set_n = 0
	render_samples = -1
	history_resource_update = true
}
