/// action_tl_frame_limit_pos_enable()
/// @desc v23 Limit pos axis enable toggle (axis_edit = X/Y/Z)
function action_tl_frame_limit_pos_enable()
{
	tl_value_set_start(action_tl_frame_limit_pos_enable, false)
	tl_value_set(e_value.LIMIT_POS_ENABLE_X + axis_edit, !tl_edit.value[e_value.LIMIT_POS_ENABLE_X + axis_edit], false)
	tl_value_set_done()
}
