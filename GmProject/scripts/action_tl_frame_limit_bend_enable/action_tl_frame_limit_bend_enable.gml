/// action_tl_frame_limit_bend_enable()
/// @desc v23 Limit bend axis enable toggle (axis_edit = X/Y/Z)
function action_tl_frame_limit_bend_enable()
{
	tl_value_set_start(action_tl_frame_limit_bend_enable, false)
	tl_value_set(e_value.LIMIT_BEND_ENABLE_X + axis_edit, !tl_edit.value[e_value.LIMIT_BEND_ENABLE_X + axis_edit], false)
	tl_value_set_done()
}
