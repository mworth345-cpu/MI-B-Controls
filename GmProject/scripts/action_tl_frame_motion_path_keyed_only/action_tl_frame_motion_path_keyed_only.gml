/// action_tl_frame_motion_path_keyed_only(value)
/// @desc v39: dedicated setter for e_value.MOTION_PATH_KEYED_ONLY
/// ("Only show keyed frames", frame-number filter, v43). Dedicated
/// action per control like the other motion-path settings (v30:
/// asynchronous colour picker overwrote a shared global value-id).
function action_tl_frame_motion_path_keyed_only(val)
{
	tl_value_set_start(action_tl_frame_motion_path_keyed_only, false)
	tl_value_set(e_value.MOTION_PATH_KEYED_ONLY, val, false)
	tl_value_set_done()
	motion_path_cache_sig = ""
}
