/// action_tl_frame_copy_pos_child()
/// @desc v19 Copy Transform constraint

function action_tl_frame_copy_pos_child()
{
	tl_value_set_start(action_tl_frame_copy_pos_child, false)
	tl_value_set(e_value.COPY_POS_CHILD, !tl_edit.value[e_value.COPY_POS_CHILD], false)
	tl_value_set_done()
}
