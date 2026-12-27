/// action_tl_frame_limit_scale_enable()
/// @desc v23 Limit scale axis enable toggle (axis_edit = X/Y/Z)
function action_tl_frame_limit_scale_enable()
{
	tl_value_set_start(action_tl_frame_limit_scale_enable, false)
	tl_value_set(e_value.LIMIT_SCALE_ENABLE_X + axis_edit, !tl_edit.value[e_value.LIMIT_SCALE_ENABLE_X + axis_edit], false)
	tl_value_set_done()
}
