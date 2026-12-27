/// action_tl_frame_driver5_target(target)
/// @desc v23 Driver 4: cycle-guarded (self allowed), offset
/// auto-captured, one undo entry.
function action_tl_frame_driver5_target(target)
{
	if (target != null && target != tl_edit && copy_constraint_target_creates_cycle(tl_edit, target))
		return 0
	var _off = driver_capture_offset(4, target, tl_edit.value[e_value.DRIVER5_SOURCE], tl_edit.value[e_value.DRIVER5_DEST]);
	tl_value_set_start(action_tl_frame_driver5_target, false)
	tl_value_set(e_value.DRIVER5_TARGET, target, false)
	if (_off != null)
		tl_value_set(e_value.DRIVER5_OFFSET, _off, false)
	tl_value_set_done()
}
