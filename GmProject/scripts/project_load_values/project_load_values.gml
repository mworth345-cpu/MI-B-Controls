/// project_load_values(map, array)
/// @arg map
/// @arg array

function project_load_values(map, arr)
{
	if (!ds_map_valid(map))
		return 0
	var key = ds_map_find_first(map);
	
	while (!is_undefined(key))
	{
		var index = ds_list_find_index(value_name_list, project_load_values_update_name(key));
		
		if (index >= 0)
		{
			if (tl_value_is_bool(index))
				arr[@ index] = value_get_real(map[?key], arr[@ index])
			else if (tl_value_is_color(index))
				arr[@ index] = value_get_color(map[?key], arr[@ index])
			else if (tl_value_is_string(index))
				arr[@ index] = value_get_string(map[?key], arr[@ index])
			else if (map[?key] = "null")
				arr[@ index] = null
			else
				arr[@ index]= map[?key]
		}
		
		key = ds_map_find_next(map, key)
	}
	
	// v63 migration: Rotate is MICB COPY_POS_CHILD (on =
	// target-space orbit, orientation untouched; off =
	// translation-only copy). Keep the two values in sync
	// so MICB reads the same state we evaluate. A MICB file
	// carries CHILD (or neither, both default on) and no
	// ROTATE: Rotate takes CHILD. A v56-v62 file saved
	// Rotate off with CHILD forced on, and its position
	// orbited: Rotate turns back on so the rig keeps its
	// authored position instead of jumping to the delta
	// formula with a target-space offset. Unchecking Rotate
	// now writes CHILD off too, so an explicit off sticks.
	if (ds_map_exists(map, "COPY_POS_CHILD") && !ds_map_exists(map, "COPY_POS_ROTATE"))
		arr[@ e_value.COPY_POS_ROTATE] = arr[@ e_value.COPY_POS_CHILD] ? 1 : 0
	else if (!arr[@ e_value.COPY_POS_ROTATE] && arr[@ e_value.COPY_POS_CHILD])
		arr[@ e_value.COPY_POS_ROTATE] = 1
	arr[@ e_value.COPY_POS_CHILD] = arr[@ e_value.COPY_POS_ROTATE] ? 1 : 0
}
