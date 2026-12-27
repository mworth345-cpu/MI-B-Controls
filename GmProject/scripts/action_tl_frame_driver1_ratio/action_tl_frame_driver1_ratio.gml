/// action_tl_frame_driver1_ratio(val, add)
/// @desc v23 Driver 1 ratio
function action_tl_frame_driver1_ratio(val, add)
{
	tl_value_set_start(action_tl_frame_driver1_ratio, true)
	tl_value_set(e_value.DRIVER1_RATIO, val, add)
	tl_value_set_done()
}
