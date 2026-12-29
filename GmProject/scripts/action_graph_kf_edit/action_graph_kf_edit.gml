/// action_graph_kf_edit(timeline, keyframe, oldvalues)
/// @arg timeline
/// @arg keyframe
/// @arg oldvalues  Array of [valueid, oldvalue] taken before a
///                 graph-editor drag; current values become the
///                 redo state. One undo entry per drag.

function action_graph_kf_edit(timeline, keyframe, oldvalues)
{
	if (history_undo || history_redo)
	{
		var tl = save_id_find(history_data.graph_tl_save_id);
		if (tl != null && instance_exists(tl) && history_data.graph_kf_index < ds_list_size(tl.keyframe_list))
		{
			var kf = tl.keyframe_list[|history_data.graph_kf_index];
			for (var i = 0; i < array_length(history_data.graph_values); i++)
			{
				var entry = history_data.graph_values[i];
				kf.value[entry[0]] = history_undo ? entry[1] : entry[2]
			}
			project_changed = true
			render_samples = -1
			with (tl)
				tl_update_values()
		}
	}
	else
	{
		var entries = [];
		for (var i = 0; i < array_length(oldvalues); i++)
			entries[array_length(entries)] = [oldvalues[i][0], oldvalues[i][1], keyframe.value[oldvalues[i][0]]]
		with (history_set(action_graph_kf_edit))
		{
			graph_tl_save_id = save_id_get(timeline)
			graph_kf_index = ds_list_find_index(timeline.keyframe_list, keyframe)
			graph_values = entries
		}
	}
}
