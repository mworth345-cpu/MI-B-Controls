/// action_tl_frame_driver1_target(target)
/// @desc v23 Driver 1: cycles allowed v55 (self allowed), offset
/// auto-captured, one undo entry.
function action_tl_frame_driver1_target(target)
{
	var _off = driver_capture_offset(0, target, tl_edit.value[e_value.DRIVER1_SOURCE], tl_edit.value[e_value.DRIVER1_DEST]);
	tl_value_set_start(action_tl_frame_driver1_target, false)
	tl_value_set(e_value.DRIVER1_TARGET, target, false)
	if (_off != null)
		tl_value_set(e_value.DRIVER1_OFFSET, _off, false)
	tl_value_set_done()
}
