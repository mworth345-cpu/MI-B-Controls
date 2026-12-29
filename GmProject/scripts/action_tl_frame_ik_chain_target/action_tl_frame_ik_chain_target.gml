/// action_tl_frame_ik_chain_target(target)
/// @desc v71 IK Chain constraint. No self/children targets
/// (v61 MICB picker rule); cycles between separate objects
/// stay allowed. One undo entry.

function action_tl_frame_ik_chain_target(target)
{
	if (constraint_target_is_self_or_child(tl_edit, target))
		return 0
	tl_value_set_start(action_tl_frame_ik_chain_target, false)
	tl_value_set(e_value.IK_CHAIN_TARGET, target, false)
	tl_value_set_done()
}
