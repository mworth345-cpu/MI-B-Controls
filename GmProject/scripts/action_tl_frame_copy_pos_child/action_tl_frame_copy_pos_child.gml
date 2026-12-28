/// action_tl_frame_copy_pos_child()
/// @desc Copy Position "Rotate" checkbox. v64 (Brooks):
/// On: position is evaluated in target space (moves and
/// orbits with a turning target) and the object also
/// rotates with the target, composed with its own
/// rotation. Off: only the position is copied
/// (translation delta), so it still moves with the target
/// but does not orbit or rotate with it. Toggling with a
/// target set recaptures the position offset (and, when
/// turning on with no Copy Rotation target, the rotation
/// offset) for the new state first, so switching does not
/// jump. Rotate + CHILD + offsets are one undo entry;
/// CHILD is written in sync so MICB reads the same state.

function action_tl_frame_copy_pos_child()
{
	var _rotate = !tl_edit.value[e_value.COPY_POS_ROTATE];
	var _off = null;
	var _roff = null;
	if (tl_edit.value[e_value.POS_TARGET] != null)
	{
		_off = copy_constraint_capture_offset(e_value.POS_TARGET, tl_edit.value[e_value.POS_TARGET], _rotate);
		// v64: turning Rotate on captures the rotation offset
		// too (Copy Rotation target stays in charge if set).
		if (_rotate && tl_edit.value[e_value.ROT_TARGET] = null)
			_roff = copy_constraint_capture_offset(e_value.ROT_TARGET, tl_edit.value[e_value.POS_TARGET], null, true);
	}
	tl_value_set_start(action_tl_frame_copy_pos_child, false)
	tl_value_set(e_value.COPY_POS_ROTATE, _rotate, false)
	tl_value_set(e_value.COPY_POS_CHILD, _rotate, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_POS_OFFSET_X + i, _off[i], false)
	if (_roff != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_ROT_OFFSET_X + i, _roff[i], false)
	tl_value_set_done()
}
