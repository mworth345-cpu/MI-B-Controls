/// action_tl_frame_bend_ik_offset(val, add)
/// @desc v23 Bend IK constraint

function action_tl_frame_bend_ik_offset(val, add)
{
	tl_value_set_start(action_tl_frame_bend_ik_offset, true)
	tl_value_set(e_value.BEND_IK_OFFSET_X + axis_edit, val, add)
	tl_value_set_done()
}
