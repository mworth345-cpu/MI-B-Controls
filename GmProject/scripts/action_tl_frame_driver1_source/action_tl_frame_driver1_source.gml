/// action_tl_frame_driver1_source(channel)
/// @desc v23 Driver 1 source channel; offset recaptured so
/// switching channels does not jump (when a target is set).
function action_tl_frame_driver1_source(channel)
{
	var _off = driver_capture_offset(0, tl_edit.value[e_value.DRIVER1_TARGET], channel, tl_edit.value[e_value.DRIVER1_DEST]);
	tl_value_set_start(action_tl_frame_driver1_source, false)
	tl_value_set(e_value.DRIVER1_SOURCE, channel, false)
	if (_off != null)
		tl_value_set(e_value.DRIVER1_OFFSET, _off, false)
	tl_value_set_done()
}
