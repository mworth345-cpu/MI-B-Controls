/// action_tl_frame_driver5_offset(val, add)
/// @desc v23 Driver 4 offset
function action_tl_frame_driver5_offset(val, add)
{
	tl_value_set_start(action_tl_frame_driver5_offset, true)
	tl_value_set(e_value.DRIVER5_OFFSET, val, add)
	tl_value_set_done()
}
