/// action_tl_frame_driver3_offset(val, add)
/// @desc v23 Driver 3 offset
function action_tl_frame_driver3_offset(val, add)
{
	tl_value_set_start(action_tl_frame_driver3_offset, true)
	tl_value_set(e_value.DRIVER3_OFFSET, val, add)
	tl_value_set_done()
}
