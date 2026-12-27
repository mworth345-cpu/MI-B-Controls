/// action_tl_frame_copy_pos_bend()
/// @desc v19 Copy Transform constraint

function action_tl_frame_copy_pos_bend()
{
	tl_value_set_start(action_tl_frame_copy_pos_bend, false)
	tl_value_set(e_value.COPY_POS_BEND, !tl_edit.value[e_value.COPY_POS_BEND], false)
	tl_value_set_done()
}
