/// action_tl_frame_copy_rot()
/// @desc v19 Copy Transform constraint

function action_tl_frame_copy_rot()
{
	tl_value_set_start(action_tl_frame_copy_rot, false)
	tl_value_set(e_value.COPY_ROT_X + axis_edit, !tl_edit.value[e_value.COPY_ROT_X + axis_edit], false)
	tl_value_set_done()
}
