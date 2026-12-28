/// project_save_values(name, array, defaultarray)
/// @arg name
/// @arg array
/// @arg defaultarray

function project_save_values(name, arr, defarr)
{
	json_save_object_start(name)
	
		for (var v = 0; v < e_value.amount; v++)
		{
			// v56: COPY_POS_ROTATE is always written, even when
			// it equals the default. Its presence marks a v56+
			// file, so the load migration (which infers Rotate
			// for pre-v56 files from a captured rot offset)
			// never resurrects an explicit Rotate off. One
			// bool per keyframe/default; stock/MICB ignore it.
			if (arr[@ v] != defarr[@ v] || v = e_value.COPY_POS_ROTATE)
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
