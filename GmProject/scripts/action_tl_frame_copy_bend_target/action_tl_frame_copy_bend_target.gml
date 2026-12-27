/// action_tl_frame_copy_bend_target(target)
/// @desc v22 Copy Transform constraint

function action_tl_frame_copy_bend_target(target)
{
	// v23: picker excludes these, guard anyway (stale menu/ctrl-scroll)
	if (target != null && copy_constraint_target_creates_cycle(tl_edit, target))
		return 0
	// v23: capture offset first so the object stays in its
	// current transform when the target is set (MICB behaviour);
	// target + offsets are one undo entry.
	var _off = copy_constraint_capture_offset(e_value.BEND_TARGET, target);
	tl_value_set_start(action_tl_frame_copy_bend_target, false)
	tl_value_set(e_value.BEND_TARGET, target, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_BEND_OFFSET_X + i, _off[i], false)
	tl_value_set_done()
}
