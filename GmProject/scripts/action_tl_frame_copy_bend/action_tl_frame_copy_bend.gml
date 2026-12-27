/// action_tl_frame_copy_bend()
/// @desc v22 Copy Transform constraint

function action_tl_frame_copy_bend()
{
	tl_value_set_start(action_tl_frame_copy_bend, false)
	tl_value_set(e_value.COPY_BEND_X + axis_edit, !tl_edit.value[e_value.COPY_BEND_X + axis_edit], false)
	tl_value_set_done()
}
