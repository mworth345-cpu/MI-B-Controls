/// action_graph_kf_edit(timeline, oldvalues)
/// @arg timeline
/// @arg oldvalues  Array of [keyframe index, valueid, oldvalue]
///                 taken before a graph-editor drag or Auto;
///                 valueid -1 means the keyframe position
///                 (point drag X), restored the same way.
///                 current values become the redo state. Entries
///                 may span several keyframes (a handle drag
///                 touches both segment ends). One undo entry.

function action_graph_kf_edit(timeline, oldvalues)
{
	if (history_undo || history_redo)
	{
		var tl = save_id_find(history_data.graph_tl_save_id);
		// Detached point drag: whole-list snapshot undo/redo
		// (keyframe count/order changed, indices cannot say it)
		if (history_data.graph_snapshot_before >= 0)
		{
			if (tl != null && instance_exists(tl))
			{
				graph_curve_snapshot_restore(tl, history_undo ? history_data.graph_snapshot_before : history_data.graph_snapshot_after)
				project_changed = true
				render_samples = -1
				with (tl)
					tl_update_values()
				with (app)
					tl_update_matrix()
				app_update_tl_edit()
			}
			return 0
		}
		if (tl != null && instance_exists(tl))
		{
			for (var i = 0; i < array_length(history_data.graph_values); i++)
			{
				var entry = history_data.graph_values[i];
				if (entry[0] < ds_list_size(tl.keyframe_list))
				{
					var kf = tl.keyframe_list[|entry[0]];
					if (entry[1] < 0)
						kf.position = history_undo ? entry[2] : entry[3]
					else
						kf.value[entry[1]] = history_undo ? entry[2] : entry[3]
				}
			}
			project_changed = true
			render_samples = -1
			tl_update_length()
			with (tl)
				tl_update_values()
			with (app)
				tl_update_matrix()
		}
	}
	else
	{
		var entries = [];
		for (var i = 0; i < array_length(oldvalues); i++)
		{
			var kf2 = timeline.keyframe_list[|oldvalues[i][0]];
			entries[array_length(entries)] = [oldvalues[i][0], oldvalues[i][1], oldvalues[i][2], (oldvalues[i][1] < 0) ? kf2.position : kf2.value[oldvalues[i][1]]]
		}
		with (history_set(action_graph_kf_edit))
		{
			graph_tl_save_id = save_id_get(timeline)
			graph_values = entries
			graph_snapshot_before = -1
			graph_snapshot_after = -1
		}
	}
}

/// Undo entry for a detached channel point drag: before is a
/// graph_curve_snapshot taken at grab time, the after snapshot
/// is taken here at release. One undo entry restores the
/// whole keyframe list (frames, values, channel keyed flags
/// and selection) exactly.
function action_graph_snapshot_edit(timeline, before)
{
	with (history_set(action_graph_kf_edit))
	{
		graph_tl_save_id = save_id_get(timeline)
		graph_values = []
		graph_snapshot_before = before
		graph_snapshot_after = graph_curve_snapshot(timeline)
	}
	return 0
}
