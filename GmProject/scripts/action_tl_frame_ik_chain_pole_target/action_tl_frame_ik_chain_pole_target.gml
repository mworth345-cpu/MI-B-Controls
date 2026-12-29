/// action_tl_frame_ik_chain_pole_target(target)
/// @desc v71 IK Chain pole target (elbow/knee direction).
/// Same picker rule as the chain target.

function action_tl_frame_ik_chain_pole_target(target)
{
	if (constraint_target_is_self_or_child(tl_edit, target))
		return 0
	tl_value_set_start(action_tl_frame_ik_chain_pole_target, false)
	tl_value_set(e_value.IK_CHAIN_POLE_TARGET, target, false)
	tl_value_set_done()
}
