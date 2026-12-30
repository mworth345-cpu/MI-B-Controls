/// project_save_values(name, array, defaultarray)
/// @arg name
/// @arg array
/// @arg defaultarray

function project_save_values(name, arr, defarr)
{
	json_save_object_start(name)
	
		for (var v = 0; v < e_value.amount; v++)
		{
			// v93: MOTION_PATH_KEYED_ONLY default flipped to true
			// (only keyed numbers). Always write it in
			// default_values so a reload can tell a new save from
			// an old file that never stored it (old implicit off
			// = all numbers, migrated in project_load_timeline).
			if (arr[@ v] != defarr[@ v] || (name = "default_values" && v = e_value.MOTION_PATH_KEYED_ONLY))
			{
				if (tl_value_is_bool(v))
					json_save_var_bool(value_name_list[|v], arr[@ v])
				else if (tl_value_is_color(v))
					json_save_var_color(value_name_list[|v], arr[@ v])
				else if (tl_value_is_string(v))
					json_save_var(value_name_list[|v], json_string_encode(arr[@ v]))
				else
					json_save_var(value_name_list[|v], tl_value_get_save_id(v, arr[@ v]))
			}
		}
	
	json_save_object_done()
}
