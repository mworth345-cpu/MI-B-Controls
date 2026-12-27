/// action_tl_frame_driver5_dest(channel)
/// @desc v23 Driver 4 dest channel; offset recaptured so
/// switching channels does not jump (when a target is set).
function action_tl_frame_driver5_dest(channel)
{
	var _off = driver_capture_offset(4, tl_edit.value[e_value.DRIVER5_TARGET], tl_edit.value[e_value.DRIVER5_SOURCE], channel);
	tl_value_set_start(action_tl_frame_driver5_dest, false)
	tl_value_set(e_value.DRIVER5_DEST, channel, false)
	if (_off != null)
		tl_value_set(e_value.DRIVER5_OFFSET, _off, false)
	tl_value_set_done()
}
