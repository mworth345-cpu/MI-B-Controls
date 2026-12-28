/// action_tl_frame_copy_rot_target()
/// @desc v19 Copy Transform constraint

function action_tl_frame_copy_rot_target(target)
{
	// v61 (Brooks, MICB): no self/children targets; cycles allowed.
	if (constraint_target_is_self_or_child(tl_edit, target))
		return 0
	// v55: cycles allowed, MICB two-pass evaluation handles them safely.
	// v23: capture offset first so the object stays in its
	// current transform when the target is set (MICB behaviour);
	// target + offsets are one undo entry.
	var _off = copy_constraint_capture_offset(e_value.ROT_TARGET, target);
	// v64: clearing Copy Rotation hands orientation back to
	// Copy Position Rotate (when on with a target); recapture
	// its offset from the current orientation so it does not
	// snap when it takes over.
	if (target = null && tl_edit.value[e_value.POS_TARGET] != null && tl_edit.value[e_value.COPY_POS_ROTATE])
		_off = copy_constraint_capture_offset(e_value.ROT_TARGET, tl_edit.value[e_value.POS_TARGET], null, true);
	tl_value_set_start(action_tl_frame_copy_rot_target, false)
	tl_value_set(e_value.ROT_TARGET, target, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_ROT_OFFSET_X + i, _off[i], false)
	tl_value_set_done()
}
