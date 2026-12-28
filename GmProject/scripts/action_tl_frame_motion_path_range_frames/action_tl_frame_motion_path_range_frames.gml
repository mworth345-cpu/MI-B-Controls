/// action_tl_frame_motion_path_range_frames(value)
/// @desc v30: dedicated setter for e_value.MOTION_PATH_RANGE_FRAMES. Colour picker and
/// context menus call actions asynchronously, so a shared global
/// value-id (v29) got overwritten by later-drawn controls: picking a
/// colour toggled custom origin and wrote the colour into Origin Z.
/// v46 (Brooks): draw_dragger calls script(d, true) with a DELTA;
/// this action ignored add and set the value to the delta itself,
/// so dragging Origin oscillated frame to frame (cursor stutter).
/// Pass add through like action_tl_frame_pos; combine=true so a
/// drag is one undo step. Textbox/context calls pass absolute+false.
function action_tl_frame_motion_path_range_frames(val, add = false)
{
	tl_value_set_start(action_tl_frame_motion_path_range_frames, true)
	tl_value_set(e_value.MOTION_PATH_RANGE_FRAMES, val, add)
	tl_value_set_done()
	motion_path_cache_sig = ""
}
