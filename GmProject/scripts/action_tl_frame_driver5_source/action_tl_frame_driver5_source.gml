/// action_tl_frame_driver5_source(channel)
/// @desc v23 Driver 4 source channel; offset recaptured so
/// switching channels does not jump (when a target is set).
function action_tl_frame_driver5_source(channel)
{
	var _off = driver_capture_offset(4, tl_edit.value[e_value.DRIVER5_TARGET], channel, tl_edit.value[e_value.DRIVER5_DEST]);
	tl_value_set_start(action_tl_frame_driver5_source, false)
	tl_value_set(e_value.DRIVER5_SOURCE, channel, false)
	if (_off != null)
		tl_value_set(e_value.DRIVER5_OFFSET, _off, false)
	tl_value_set_done()
}
