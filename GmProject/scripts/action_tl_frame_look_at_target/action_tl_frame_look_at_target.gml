/// action_tl_frame_look_at_target(target)
/// @desc v24 Look-at constraint. Picker excludes self/
/// descendants/cycle targets; offset auto-captured so picking
/// a target does not snap the rotation. One undo entry.

function action_tl_frame_look_at_target(target)
{
	if (target != null && copy_constraint_target_creates_cycle(tl_edit, target))
		return 0
	var _off = copy_constraint_capture_offset(e_value.LOOK_AT_TARGET, target);
	tl_value_set_start(action_tl_frame_look_at_target, false)
	tl_value_set(e_value.LOOK_AT_TARGET, target, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.LOOK_AT_OFFSET_X + i, _off[i], false)
	tl_value_set_done()
}
