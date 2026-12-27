/// action_tl_frame_driver3_ratio(val, add)
/// @desc v23 Driver 3 ratio
function action_tl_frame_driver3_ratio(val, add)
{
	tl_value_set_start(action_tl_frame_driver3_ratio, true)
	tl_value_set(e_value.DRIVER3_RATIO, val, add)
	tl_value_set_done()
}
