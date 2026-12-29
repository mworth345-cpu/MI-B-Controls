/// action_tl_frame_ik_chain_blend(val, add)
/// @desc v71 IK Chain blend percent.

function action_tl_frame_ik_chain_blend(val, add)
{
	tl_value_set_start(action_tl_frame_ik_chain_blend, true)
	tl_value_set(e_value.IK_CHAIN_BLEND, val / 100, add)
	tl_value_set_done()
}
