/// action_tl_frame_motion_path(value)
/// @desc v29: generic setter; motion_path_edit_vid set by UI.
function action_tl_frame_motion_path(val)
{
	tl_value_set_start(action_tl_frame_motion_path, false)
	tl_value_set(motion_path_edit_vid, val, false)
	tl_value_set_done()
	motion_path_cache_sig = ""
}
