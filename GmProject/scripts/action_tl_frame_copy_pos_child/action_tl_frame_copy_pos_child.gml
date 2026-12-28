/// action_tl_frame_copy_pos_child()
/// @desc v19 Copy Transform constraint; v23 Child defaults ON
/// (tl_value_default), non-child kept for delta-copy tricks.
/// Toggling Child with a target set recaptures the offset for
/// the new mode first, so switching modes does not jump --
/// Child + offsets are one undo entry.

function action_tl_frame_copy_pos_child()
{
	var _child = !tl_edit.value[e_value.COPY_POS_CHILD];
	var _off = null;
	if (tl_edit.value[e_value.POS_TARGET] != null)
		_off = copy_constraint_capture_offset(e_value.POS_TARGET, tl_edit.value[e_value.POS_TARGET], _child);
	tl_value_set_start(action_tl_frame_copy_pos_child, false)
	tl_value_set(e_value.COPY_POS_CHILD, _child, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_POS_OFFSET_X + i, _off[i], false)
	tl_value_set_done()
}
