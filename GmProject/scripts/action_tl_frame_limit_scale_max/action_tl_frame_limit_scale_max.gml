/// action_tl_frame_limit_scale_max(val, add)
/// @desc v23 Limit scale max (axis_edit = X/Y/Z)
function action_tl_frame_limit_scale_max(val, add)
{
	tl_value_set_start(action_tl_frame_limit_scale_max, true)
	tl_value_set(e_value.LIMIT_SCALE_ENABLE_X + 6 + axis_edit, val, add)
	tl_value_set_done()
}
