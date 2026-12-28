/// action_tl_frame_motion_path_origin_bent_half(value)
/// @desc v30: dedicated setter for e_value.MOTION_PATH_ORIGIN_BENT_HALF. Colour picker and
/// context menus call actions asynchronously, so a shared global
/// value-id (v29) got overwritten by later-drawn controls: picking a
/// colour toggled custom origin and wrote the colour into Origin Z.
function action_tl_frame_motion_path_origin_bent_half(val)
{
	tl_value_set_start(action_tl_frame_motion_path_origin_bent_half, false)
	tl_value_set(e_value.MOTION_PATH_ORIGIN_BENT_HALF, val, false)
	tl_value_set_done()
	motion_path_cache_sig = ""
}
