/// tl_keyframes_remove()
/// @desc Remove all selected keyframes. Stock behaviour also
/// deselects the timeline that owned them; in graph mode the
/// object stays selected (only its keyframe selection is
/// cleared), so pressing Delete does not lose the object
/// being graph-edited.

function tl_keyframes_remove()
{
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
