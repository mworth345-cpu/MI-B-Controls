/// action_tl_frame_keyframe_tag(tag)
/// @arg tag
/// @desc v39 (Brooks): set the keyframe colour tag (0 = none,
/// otherwise theme accent index + 1; right-click menu offers
/// 5 tags, v42 Brooks).
/// Applies to selected keyframes like Visible/Transition, one
/// undo step via tl_value_set history.
function action_tl_frame_keyframe_tag(tag)
{
	tl_value_set_start(action_tl_frame_keyframe_tag, false)
	tl_value_set(e_value.KEYFRAME_TAG, tag, false)
	tl_value_set_done()
}
