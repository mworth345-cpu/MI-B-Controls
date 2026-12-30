/// action_tl_frame_motion_path_keyed_only(value)
/// @desc v39/v93: dedicated setter for e_value.MOTION_PATH_KEYED_ONLY.
//// The switch now reads "Show unkeyed frames" (off by default =
/// only keyed numbers), so the incoming value is inverted before
/// storing; the stored meaning is unchanged, which is what keeps
/// existing projects behaving exactly as saved. Dedicated
/// action per control like the other motion-path settings (v30:
/// asynchronous colour picker overwrote a shared global value-id).
function action_tl_frame_motion_path_keyed_only(val)
{
	tl_value_set_start(action_tl_frame_motion_path_keyed_only, false)
	tl_value_set(e_value.MOTION_PATH_KEYED_ONLY, !val, false)
	tl_value_set_done()
	motion_path_cache_sig = ""
}
