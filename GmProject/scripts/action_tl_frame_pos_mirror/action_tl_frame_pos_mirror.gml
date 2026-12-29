/// action_tl_frame_pos_mirror()
/// @desc v58/v69: mirror position values across the YZ plane
/// (left-right mirror): POS_X is negated, POS_Y and POS_Z are
/// kept. Registered as its own script and passed to
/// draw_button_icon as the click script (like the copy/paste/
/// reset cluster) instead of relying on the button return value
/// plus a secondary function inside the tab file, which Brooks
/// reported as UI working but the mirror not functioning.
/// One undo entry.

function action_tl_frame_pos_mirror()
{
	tl_value_set_start(action_tl_frame_pos_mirror, false)
	tl_value_set(e_value.POS_X, -1, false, true)
	tl_value_set_done()
}
