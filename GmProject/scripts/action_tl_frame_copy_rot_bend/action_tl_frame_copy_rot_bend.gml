/// action_tl_frame_copy_rot_bend()
/// @desc v19 Copy Transform constraint

function action_tl_frame_copy_rot_bend()
{
	tl_value_set_start(action_tl_frame_copy_rot_bend, false)
	tl_value_set(e_value.COPY_ROT_BEND, !tl_edit.value[e_value.COPY_ROT_BEND], false)
	tl_value_set_done()
}
