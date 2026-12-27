/// action_tl_frame_driver2_source(channel)
/// @desc v23 Driver 2 source channel; offset recaptured so
/// switching channels does not jump (when a target is set).
function action_tl_frame_driver2_source(channel)
{
	var _off = driver_capture_offset(1, tl_edit.value[e_value.DRIVER2_TARGET], channel, tl_edit.value[e_value.DRIVER2_DEST]);
	tl_value_set_start(action_tl_frame_driver2_source, false)
	tl_value_set(e_value.DRIVER2_SOURCE, channel, false)
	if (_off != null)
		tl_value_set(e_value.DRIVER2_OFFSET, _off, false)
	tl_value_set_done()
}
