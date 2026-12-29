/// action_tl_frame_ik_chain_length(val, add)
/// @desc v71 IK Chain length in joints including the end,
/// clamped to the 1..16 display/solver limit.

function action_tl_frame_ik_chain_length(val, add)
{
	tl_value_set_start(action_tl_frame_ik_chain_length, true)
	tl_value_set(e_value.IK_CHAIN_LENGTH, clamp(round(val), 1, 16), add)
	tl_value_set_done()
}
