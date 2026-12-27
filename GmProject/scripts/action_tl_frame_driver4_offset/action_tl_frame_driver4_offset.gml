/// action_tl_frame_driver4_offset(val, add)
/// @desc v23 Driver 4 offset
function action_tl_frame_driver4_offset(val, add)
{
	tl_value_set_start(action_tl_frame_driver4_offset, true)
	tl_value_set(e_value.DRIVER4_OFFSET, val, add)
	tl_value_set_done()
}
