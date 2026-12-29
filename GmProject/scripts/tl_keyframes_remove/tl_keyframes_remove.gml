/// tl_keyframes_remove()
/// @desc Remove all selected keyframes. Stock behaviour also
/// deselects the timeline that owned them; in graph mode the
/// object stays selected (only its keyframe selection is
/// cleared), so pressing Delete does not lose the object
/// being graph-edited.

function tl_keyframes_remove()
{
	// v41 (Brooks): deleting keyframes must not leave a stale
	// motion path. Force a resample on the next viewport draw
	// (view_update_surface also clears the cache outright when
	// no keyframes are left anywhere, timeline_length = 0).
	app.motion_path_cache_sig = ""
	scene_edit_invalidate() // v74/v75
	app.motion_path_cache_tag_sig = ""
	
	with (obj_keyframe) 
		if (selected)
			instance_destroy()
	
	with (obj_timeline)
	{
		if (!selected || keyframe_select = null)
			continue
		
		if (app.timeline_graph_show)
		{
			keyframe_select = null
			keyframe_select_amount = 0
		}
		else
			tl_deselect()
		update_matrix = true
	}
}
