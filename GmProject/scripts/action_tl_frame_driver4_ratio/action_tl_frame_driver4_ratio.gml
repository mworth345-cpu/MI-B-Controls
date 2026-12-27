/// action_tl_frame_driver4_ratio(val, add)
/// @desc v23 Driver 4 ratio
function action_tl_frame_driver4_ratio(val, add)
{
	tl_value_set_start(action_tl_frame_driver4_ratio, true)
	tl_value_set(e_value.DRIVER4_RATIO, val, add)
	tl_value_set_done()
}
