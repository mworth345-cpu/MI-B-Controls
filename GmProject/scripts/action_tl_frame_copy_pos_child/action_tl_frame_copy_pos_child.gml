/// action_tl_frame_copy_pos_child()
/// @desc v19 Copy Transform constraint; v23 Child defaults ON
/// (tl_value_default). v54 (Brooks): the toggle is Rotate, and
/// it only gates orientation. Position always follows in
/// target space, so Rotate off still moves/orbits with the
/// target, just without turning. Toggling with a target set
/// recaptures the offset first, so switching does not jump.
/// Rotate + offsets are one undo entry.

function action_tl_frame_copy_pos_child()
{
	var _child = !tl_edit.value[e_value.COPY_POS_CHILD];
	var _off = null;
	var _roff = null;
	if (tl_edit.value[e_value.POS_TARGET] != null)
	{
		_off = copy_constraint_capture_offset(e_value.POS_TARGET, tl_edit.value[e_value.POS_TARGET], _child);
		// v53: Rotate ON also rotates with the target; capture
		// its offset (own rotation included) so toggling on
		// does not snap the orientation.
		if (_child && tl_edit.value[e_value.ROT_TARGET] = null)
			_roff = copy_constraint_capture_offset(e_value.ROT_TARGET, tl_edit.value[e_value.POS_TARGET], null, true);
	}
	tl_value_set_start(action_tl_frame_copy_pos_child, false)
	tl_value_set(e_value.COPY_POS_CHILD, _child, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_POS_OFFSET_X + i, _off[i], false)
	if (_roff != null)
		for (var j = X; j <= Z; j++)
			tl_value_set(e_value.COPY_ROT_OFFSET_X + j, _roff[j], false)
	tl_value_set_done()
}
