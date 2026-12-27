/// action_tl_frame_copy_bend_blend(val, add)
/// @desc v22 Copy Transform constraint

function action_tl_frame_copy_bend_blend(val, add)
{
	tl_value_set_start(action_tl_frame_copy_bend_blend, true)
	tl_value_set(e_value.COPY_BEND_BLEND, val / 100, add)
	tl_value_set_done()
}
