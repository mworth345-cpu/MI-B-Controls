/// action_tl_frame_copy_bend_target(target)
/// @desc v22 Copy Transform constraint

function action_tl_frame_copy_bend_target(target)
{
	// v23: picker excludes these, guard anyway (stale menu/ctrl-scroll)
	if (target != null && copy_constraint_target_creates_cycle(tl_edit, target))
		return 0
	tl_value_set_start(action_tl_frame_copy_bend_target, false)
	tl_value_set(e_value.BEND_TARGET, target, false)
	tl_value_set_done()
}
