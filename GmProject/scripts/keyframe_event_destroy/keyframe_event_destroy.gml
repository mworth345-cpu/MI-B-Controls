/// keyframe_event_destroy()

function keyframe_event_destroy()
{
	graph_curve_split_restore(id)
	
	ds_list_delete_value(timeline.keyframe_list, id)
	
	if (value[e_value.SOUND_OBJ] != null)
		value[e_value.SOUND_OBJ].count--
}
