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
	
	// v56 migration: COPY_POS_ROTATE split from COPY_POS_CHILD.
	// In v53/v54 the Rotate checkbox WAS COPY_POS_CHILD, and
	// turning it on (or picking a target with it on) captured
	// a non-zero COPY_ROT_OFFSET_*. So a pre-v56 file with a
	// Copy Position target, no Copy Rotation target (Rotate
	// only applied then), CHILD on and a captured rot offset
	// was rotating: keep it rotating. A sparse MICB rig has
	// rot offset 0 (absent) and stays off, orientation
	// untouched, as in MICB. CHILD off was Rotate off in
	// v53/v54, so it must not resurrect. Files saved by v56+
	// always carry COPY_POS_ROTATE (project_save_values), so
	// an explicit off there is never overridden here.
	// Derived both ways: a keyframe with CHILD off must also
	// override a Rotate-on inherited from migrated defaults.
	if (!ds_map_exists(map, "COPY_POS_ROTATE")
		&& arr[@ e_value.POS_TARGET] != null
		&& arr[@ e_value.ROT_TARGET] = null
		&& (arr[@ e_value.COPY_ROT_OFFSET_X] != 0 || arr[@ e_value.COPY_ROT_OFFSET_Y] != 0 || arr[@ e_value.COPY_ROT_OFFSET_Z] != 0))
		arr[@ e_value.COPY_POS_ROTATE] = arr[@ e_value.COPY_POS_CHILD] ? 1 : 0
}
