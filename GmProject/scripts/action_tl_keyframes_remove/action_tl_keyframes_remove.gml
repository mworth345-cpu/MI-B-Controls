/// action_tl_keyframes_remove()
/// @desc Removes selected keyframes. In graph mode with
/// channel(s) selected it deletes only those channels' keys
/// on the selected keyframe(s), Blender-style: the keyframe
/// and the other channel keys on the same frame stay, and
/// the object stays selected. With no channel selected (or
/// graph off) it is the stock whole-keyframe delete, except
/// graph mode still keeps the object selected afterwards
/// (see tl_keyframes_remove).

function action_tl_keyframes_remove()
{
	if (!history_undo && !history_redo)
	{
		// Graph point selection (box-select): Delete unkeys
		// exactly the selected points' channel keys, one
		// undo, object stays selected
		if (app.timeline_graph_show && array_length(app.timeline_graph_points_kf) > 0 && instance_exists(app.tl_edit))
		{
			var pointold = graph_curve_delete_points(app.tl_edit);
			if (array_length(pointold) > 0)
			{
				action_graph_kf_edit(app.tl_edit, pointold)
				graph_points_clear()
				project_changed = true
				render_samples = -1
				scene_edit_invalidate()
				with (obj_timeline)
					tl_update_values()
				tl_update_matrix()
				tl_update_length()
				app_update_tl_edit()
				return 0
			}
		}
		var channels = graph_curve_selected_channels();
		if (array_length(channels) > 0 && instance_exists(app.tl_edit) && app.tl_edit.keyframe_select_amount > 0)
		{
			var oldvalues = graph_curve_delete_selected_channels(app.tl_edit, channels);
			if (array_length(oldvalues) > 0)
			{
				action_graph_kf_edit(app.tl_edit, oldvalues)
				project_changed = true
				render_samples = -1
				scene_edit_invalidate() // v74/v75: motion path + playback cache
				with (obj_timeline)
					tl_update_values()
				tl_update_matrix()
				tl_update_length()
				app_update_tl_edit()
				return 0
			}
			// Nothing keyed for the selected channels: fall
			// through to the stock whole-keyframe delete
			// instead of Delete appearing dead
		}
	}
	
	scene_edit_invalidate() // undo/redo too: motion path + playback cache
	if (history_undo)
	{
		with (history_data)
		{
			history_restore_keyframes()
			history_restore_tl_select()
		}
	}
	else
	{
		if (!history_redo)
		{
			with (history_set(action_tl_keyframes_remove))
			{
				history_save_keyframes()
				history_save_tl_select()
			}
		}
		
		tl_keyframes_remove()
	}
	
	with (obj_timeline)
		tl_update_values()
	
	tl_update_matrix()
	tl_update_length()
	
	app_update_tl_edit()
}
