/// action_tl_frame_copy_scale_offset(val, add)
/// @desc v22 Copy Transform constraint

function action_tl_frame_copy_scale_offset(val, add)
{
	tl_value_set_start(action_tl_frame_copy_scale_offset, true)
	tl_value_set(e_value.COPY_SCALE_OFFSET_X + axis_edit, val, add)
	tl_value_set_done()
}
