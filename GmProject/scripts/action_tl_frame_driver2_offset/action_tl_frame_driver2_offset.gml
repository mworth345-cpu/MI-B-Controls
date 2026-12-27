/// action_tl_frame_driver2_offset(val, add)
/// @desc v23 Driver 2 offset
function action_tl_frame_driver2_offset(val, add)
{
	tl_value_set_start(action_tl_frame_driver2_offset, true)
	tl_value_set(e_value.DRIVER2_OFFSET, val, add)
	tl_value_set_done()
}
