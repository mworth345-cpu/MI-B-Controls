/// action_tl_frame_limit_rot_enable()
/// @desc v23 Limit rot axis enable toggle (axis_edit = X/Y/Z)
function action_tl_frame_limit_rot_enable()
{
	tl_value_set_start(action_tl_frame_limit_rot_enable, false)
	tl_value_set(e_value.LIMIT_ROT_ENABLE_X + axis_edit, !tl_edit.value[e_value.LIMIT_ROT_ENABLE_X + axis_edit], false)
	tl_value_set_done()
}
