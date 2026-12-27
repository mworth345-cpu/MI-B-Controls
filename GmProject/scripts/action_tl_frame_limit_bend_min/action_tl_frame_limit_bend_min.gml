/// action_tl_frame_limit_bend_min(val, add)
/// @desc v23 Limit bend min (axis_edit = X/Y/Z)
function action_tl_frame_limit_bend_min(val, add)
{
	tl_value_set_start(action_tl_frame_limit_bend_min, true)
	tl_value_set(e_value.LIMIT_BEND_ENABLE_X + 3 + axis_edit, val, add)
	tl_value_set_done()
}
