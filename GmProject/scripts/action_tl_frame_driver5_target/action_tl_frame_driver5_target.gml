/// action_tl_frame_driver5_target(target)
/// @desc v23 Driver 4: cycles allowed v55 (self allowed), offset
/// auto-captured, one undo entry.
function action_tl_frame_driver5_target(target)
{
	var _off = driver_capture_offset(4, target, tl_edit.value[e_value.DRIVER5_SOURCE], tl_edit.value[e_value.DRIVER5_DEST]);
	tl_value_set_start(action_tl_frame_driver5_target, false)
	tl_value_set(e_value.DRIVER5_TARGET, target, false)
	if (_off != null)
		tl_value_set(e_value.DRIVER5_OFFSET, _off, false)
	tl_value_set_done()
}
