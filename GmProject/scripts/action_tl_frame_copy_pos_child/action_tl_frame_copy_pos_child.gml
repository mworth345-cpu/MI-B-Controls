/// action_tl_frame_copy_pos_child()
/// @desc Copy Position "Rotate" checkbox (label key kept from
/// when this toggled COPY_POS_CHILD). v56 (Brooks): Rotate is
/// its own value, COPY_POS_ROTATE (default off), split from
/// COPY_POS_CHILD, which keeps its MICB meaning: position in
/// target space, orientation untouched. Position always
/// follows in target space (v54 always-orbit, Rotate on or
/// off, so a turning target still moves/orbits the object);
/// Rotate only gates whether the object's own orientation
/// turns with the target (v53). Toggling with a target set
/// recaptures the offsets first, so switching does not jump.
/// Rotate + offsets + CHILD normalisation are one undo entry.
/// CHILD is written true here: our position is always
/// target-space, so the saved value must say so for MICB.

function action_tl_frame_copy_pos_child()
{
	var _rotate = !tl_edit.value[e_value.COPY_POS_ROTATE];
	var _off = null;
	var _roff = null;
	if (tl_edit.value[e_value.POS_TARGET] != null)
	{
		_off = copy_constraint_capture_offset(e_value.POS_TARGET, tl_edit.value[e_value.POS_TARGET]);
		// v53: Rotate ON also rotates with the target; capture
		// its offset (own rotation included) so toggling on
		// does not snap the orientation.
		if (_rotate && tl_edit.value[e_value.ROT_TARGET] = null)
			_roff = copy_constraint_capture_offset(e_value.ROT_TARGET, tl_edit.value[e_value.POS_TARGET], null, true);
	}
	tl_value_set_start(action_tl_frame_copy_pos_child, false)
	tl_value_set(e_value.COPY_POS_ROTATE, _rotate, false)
	tl_value_set(e_value.COPY_POS_CHILD, true, false)
	if (_off != null)
		for (var i = X; i <= Z; i++)
			tl_value_set(e_value.COPY_POS_OFFSET_X + i, _off[i], false)
	if (_roff != null)
		for (var j = X; j <= Z; j++)
			tl_value_set(e_value.COPY_ROT_OFFSET_X + j, _roff[j], false)
	tl_value_set_done()
}
