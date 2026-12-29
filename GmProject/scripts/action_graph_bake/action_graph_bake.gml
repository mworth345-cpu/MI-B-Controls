/// action_graph_bake(beforesnaps, aftersnaps)
/// @arg beforesnaps  ds_list of [timeline save_id, snapshot]
/// @arg aftersnaps   same, after baking
/// Undo entry for Bake Graph Curves: whole keyframe-list
/// snapshots of every baked timeline (keyframe count/order
/// changed, indices cannot describe it), so one undo brings
/// the graph curves back exactly and redo re-bakes. No
/// with() here: CppGen gave this function no self scope, so
/// the history object is written through its handle instead
/// (same as action_graph_snapshot_edit).

function action_graph_bake(beforesnaps = -1, aftersnaps = -1)
{
	if (history_undo || history_redo)
	{
		scene_edit_invalidate() // v74/v75: motion path + playback cache
		var snaps = history_undo ? history_data.graph_bake_before : history_data.graph_bake_after;
		if (snaps >= 0)
		{
			for (var i = 0; i < ds_list_size(snaps); i++)
			{
				var entry = snaps[|i];
				var tl = save_id_find(entry[|0]);
				if (tl != null && instance_exists(tl))
				{
					graph_curve_snapshot_restore(tl, entry[|1])
					with (tl)
						tl_update_values()
				}
			}
			project_changed = true
			render_samples = -1
			tl_update_length()
			with (app)
				tl_update_matrix()
			app_update_tl_edit()
		}
		return 0
	}
	project_changed = true
	var hist = history_set(action_graph_bake);
	hist.graph_bake_before = beforesnaps
	hist.graph_bake_after = aftersnaps
	return 0
}
