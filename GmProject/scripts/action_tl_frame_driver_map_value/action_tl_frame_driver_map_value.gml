/// action_tl_frame_driver_map_value(val, add)
/// @desc v24 Map a range dragger; axis_edit = slot*4 + field
/// (0 in-min, 1 in-max, 2 out-min, 3 out-max).
function action_tl_frame_driver_map_value(val, add)
{
	var slot = clamp(floor(axis_edit / 4), 0, 3);
	var field = clamp(round(axis_edit) - slot * 4, 0, 3);
	tl_value_set_start(action_tl_frame_driver_map_value, true)
	tl_value_set(e_value.DRIVER1_MAP + slot * 5 + 1 + field, val, add)
	tl_value_set_done()
}
