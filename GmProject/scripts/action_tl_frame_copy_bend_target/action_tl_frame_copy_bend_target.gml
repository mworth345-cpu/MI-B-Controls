/// action_tl_frame_copy_bend_target(target)
/// @desc v22 Copy Transform constraint

function action_tl_frame_copy_bend_target(target)
{
	tl_value_set_start(action_tl_frame_copy_bend_target, false)
	tl_value_set(e_value.BEND_TARGET, target, false)
	tl_value_set_done()
}
