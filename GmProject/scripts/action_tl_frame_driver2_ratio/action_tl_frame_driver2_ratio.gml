/// action_tl_frame_driver2_ratio(val, add)
/// @desc v23 Driver 2 ratio
function action_tl_frame_driver2_ratio(val, add)
{
	tl_value_set_start(action_tl_frame_driver2_ratio, true)
	tl_value_set(e_value.DRIVER2_RATIO, val, add)
	tl_value_set_done()
}
