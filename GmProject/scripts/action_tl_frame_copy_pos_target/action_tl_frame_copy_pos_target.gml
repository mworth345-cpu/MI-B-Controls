/// action_tl_frame_copy_pos_target()
/// @desc v19 Copy Transform constraint

function action_tl_frame_copy_pos_target(target)
{
	// v23: picker excludes these, guard anyway (stale menu/ctrl-scroll)
	if (target != null && copy_constraint_target_creates_cycle(tl_edit, target))
		return 0
	// v23: capture offset first so the object stays in its
	// current transform when the target is set (MICB behaviour);
	// target + offsets are one undo entry.
	var _off = copy_constraint_capture_offset(e_value.POS_TARGET, target);
	var _roff = null;
	// v53: Rotate ON also rotates with the target; capture its
	// offset (own rotation included) so picking a target does
	// not snap the orientation.
	if (target != null && tl_edit.value[e_value.COPY_POS_CHILD] && tl_edit.value[e_value.ROT_TARGET] = null)
		_roff = copy_constraint_capture_offset(e_value.ROT_TARGET, target, null, true);
	tl_value_set_start(action_tl_frame_copy_pos_target, false)
	tl_value_set(e_value.POS_TARGET, target, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_POS_OFFSET_X + i, _off[i], false)
	if (_roff != null)
		for (var j = X; j <= Z; j++)
			tl_value_set(e_value.COPY_ROT_OFFSET_X + j, _roff[j], false)
	tl_value_set_done()
}
