/// action_tl_frame_copy_pos_child()
/// @desc Copy Position "Rotate" checkbox. v63 (Brooks,
/// MICB): Rotate is MICB COPY_POS_CHILD. On: position is
/// evaluated in target space, so the object moves and
/// orbits with a turning target, orientation untouched.
/// Off: only the position is copied (translation delta),
/// so it still moves with the target but does not orbit
/// or rotate with it. Toggling with a target set recaptures
/// the offset for the new state first, so switching does
/// not jump. Rotate + CHILD + offsets are one undo entry;
/// CHILD is written in sync so MICB reads the same state.

function action_tl_frame_copy_pos_child()
{
	var _rotate = !tl_edit.value[e_value.COPY_POS_ROTATE];
	var _off = null;
	if (tl_edit.value[e_value.POS_TARGET] != null)
		_off = copy_constraint_capture_offset(e_value.POS_TARGET, tl_edit.value[e_value.POS_TARGET], _rotate);
	tl_value_set_start(action_tl_frame_copy_pos_child, false)
	tl_value_set(e_value.COPY_POS_ROTATE, _rotate, false)
	tl_value_set(e_value.COPY_POS_CHILD, _rotate, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_POS_OFFSET_X + i, _off[i], false)
	tl_value_set_done()
}
