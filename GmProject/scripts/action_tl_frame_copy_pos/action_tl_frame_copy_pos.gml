/// action_tl_frame_copy_pos()
/// @desc v19 Copy Transform constraint

function action_tl_frame_copy_pos()
{
	tl_value_set_start(action_tl_frame_copy_pos, false)
	tl_value_set(e_value.COPY_POS_X + axis_edit, !tl_edit.value[e_value.COPY_POS_X + axis_edit], false)
	tl_value_set_done()
}
