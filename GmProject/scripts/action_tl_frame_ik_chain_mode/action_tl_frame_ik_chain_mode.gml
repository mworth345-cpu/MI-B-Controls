/// action_tl_frame_ik_chain_mode(mode)
/// @desc v71 IK Chain joint mode: 0 Rotate, 1 Bend, 2 Both.

function action_tl_frame_ik_chain_mode(mode)
{
	tl_value_set_start(action_tl_frame_ik_chain_mode, false)
	tl_value_set(e_value.IK_CHAIN_MODE, clamp(round(mode), 0, 2), false)
	tl_value_set_done()
}
