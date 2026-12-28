/// action_tl_frame_motion_path_frame_number_tag(value)
/// @desc v40 (Brooks): dedicated setter for
/// e_value.MOTION_PATH_FRAME_NUMBER_TAG -- filter for motion-path
/// frame numbers by keyframe colour tag. 0 = all frame numbers,
/// otherwise only numbers at keyframes whose KEYFRAME_TAG equals
/// this value. Dedicated action per control like the other
/// motion-path settings (v30). No cache clear: this is a draw-time
/// filter, clearing would force a full path resample (v36 stutter).
function action_tl_frame_motion_path_frame_number_tag(val)
{
	tl_value_set_start(action_tl_frame_motion_path_frame_number_tag, false)
	tl_value_set(e_value.MOTION_PATH_FRAME_NUMBER_TAG, val, false)
	tl_value_set_done()
}
