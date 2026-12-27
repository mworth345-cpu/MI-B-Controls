/// action_tl_frame_driver3_source(channel)
/// @desc v23 Driver 3 source channel; offset recaptured so
/// switching channels does not jump (when a target is set).
function action_tl_frame_driver3_source(channel)
{
	var _off = driver_capture_offset(2, tl_edit.value[e_value.DRIVER3_TARGET], channel, tl_edit.value[e_value.DRIVER3_DEST]);
	tl_value_set_start(action_tl_frame_driver3_source, false)
	tl_value_set(e_value.DRIVER3_SOURCE, channel, false)
	if (_off != null)
		tl_value_set(e_value.DRIVER3_OFFSET, _off, false)
	tl_value_set_done()
}
