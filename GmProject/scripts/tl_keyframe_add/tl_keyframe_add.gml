/// tl_keyframe_add(position, [keyframe], [splitcurve])
/// @arg position
/// @arg [keyframe]
/// @arg [splitcurve] Insert-key split: a fresh keyframe landing
/// inside a custom graph-curve segment subdivides it so the
/// curve shape is preserved (graph_curve_split). Only user
/// insert paths opt in; paste/load/move keep stock behaviour.
/// @desc Adds a new keyframe (or existing, if submitted) to the timeline.

function tl_keyframe_add(pos, kf = null, splitcurve = false)
{
	var i;
	
	// Find index
	for (i = 0; i < ds_list_size(keyframe_list); i++)
	{
		if (keyframe_list[|i].position = pos) // Find next empty slot
		{
			while (i < ds_list_size(keyframe_list))
			{
				if (keyframe_list[|i].position != pos)
					break
				i++
				pos++
			}
			break
		}
		if (keyframe_list[|i].position > pos)
			break
	}
	
	// Neighbours the fresh keyframe lands between, for split
	var splitkf0 = null, splitkf1 = null;
	if (splitcurve && kf < 0)
	{
		for (var j = 0; j < ds_list_size(keyframe_list); j++)
		{
			var otherkf = keyframe_list[|j];
			if (otherkf.position < pos)
				splitkf0 = otherkf
			else if (otherkf.position > pos && splitkf1 = null)
				splitkf1 = otherkf
		}
	}
	
	app.timeline_length = max(app.timeline_length, pos)
	
	// Set new keyframe
	if (kf < 0)
	{
		kf = new_obj(obj_keyframe)
		kf.selected = false
		
		// Get current parameters
		for (var v = 0; v < e_value.amount; v++)
			kf.value[v] = value[v] 
		
		if (kf.value[e_value.SOUND_OBJ] != null)
			kf.value[e_value.SOUND_OBJ].count++
	}
	
	kf.position = pos
	kf.timeline = id
	if (splitkf0 != null && splitkf1 != null)
		graph_curve_split(splitkf0, kf, splitkf1)
	kf.sound_play_index = null
	ds_list_insert(keyframe_list, i, kf)
	
	keyframe_next = keyframe_current
	keyframe_current = kf
	
	return kf
}
