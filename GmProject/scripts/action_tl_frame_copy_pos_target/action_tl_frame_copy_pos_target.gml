/// action_tl_frame_copy_pos_target()
/// @desc v19 Copy Transform constraint

function action_tl_frame_copy_pos_target(target)
{
	// v61 (Brooks, MICB): no self/children targets; cycles allowed.
	if (constraint_target_is_self_or_child(tl_edit, target))
		return 0
	// v55: cycles allowed, MICB two-pass evaluation handles them safely.
	// v23: capture offset first so the object stays in its
	// current transform when the target is set (MICB behaviour);
	// target + offsets are one undo entry.
	var _off = copy_constraint_capture_offset(e_value.POS_TARGET, target);
	tl_value_set_start(action_tl_frame_copy_pos_target, false)
	tl_value_set(e_value.POS_TARGET, target, false)
	if (target != null)
		tl_value_set(e_value.COPY_POS_CHILD, tl_edit.value[e_value.COPY_POS_ROTATE], false) // v63: CHILD mirrors Rotate for MICB
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_POS_OFFSET_X + i, _off[i], false)
	tl_value_set_done()
}
