/// action_tl_frame_driver1_offset(val, add)
/// @desc v23 Driver 1 offset
function action_tl_frame_driver1_offset(val, add)
{
	tl_value_set_start(action_tl_frame_driver1_offset, true)
	tl_value_set(e_value.DRIVER1_OFFSET, val, add)
	tl_value_set_done()
}
