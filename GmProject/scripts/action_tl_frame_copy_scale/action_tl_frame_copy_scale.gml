/// action_tl_frame_copy_scale()
/// @desc v19 Copy Transform constraint

function action_tl_frame_copy_scale()
{
	tl_value_set_start(action_tl_frame_copy_scale, false)
	tl_value_set(e_value.COPY_SCALE_X + axis_edit, !tl_edit.value[e_value.COPY_SCALE_X + axis_edit], false)
	tl_value_set_done()
}
