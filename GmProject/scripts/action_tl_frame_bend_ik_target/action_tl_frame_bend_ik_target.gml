/// action_tl_frame_bend_ik_target(target)
/// @desc v23 Bend IK constraint (MICB-style). Picker excludes self/children
/// (v61, MICB); cycles allowed; guard anyway (stale menu).
/// Offset auto-captured first so the part stays in its current
/// bend; target + offsets are one undo entry.

function action_tl_frame_bend_ik_target(target)
{
	// v61 (Brooks, MICB): no self/children targets; cycles allowed.
	if (constraint_target_is_self_or_child(tl_edit, target))
		return 0
	var _off = copy_constraint_capture_offset(e_value.BEND_IK_TARGET, target);
	tl_value_set_start(action_tl_frame_bend_ik_target, false)
	tl_value_set(e_value.BEND_IK_TARGET, target, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.BEND_IK_OFFSET_X + i, _off[i], false)
	tl_value_set_done()
}
