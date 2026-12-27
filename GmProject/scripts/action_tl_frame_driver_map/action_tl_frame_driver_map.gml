/// action_tl_frame_driver_map()
/// @desc v24 toggle Map a range for driver slot in axis_edit.
/// Enabling recaptures offset so nothing jumps (one undo).
function action_tl_frame_driver_map()
{
	var slot = clamp(round(axis_edit), 0, 3);
	var base = e_value.DRIVER1_TARGET + slot * 5;
	var mbase = e_value.DRIVER1_MAP + slot * 5;
	var _on = !tl_edit.value[mbase];
	var _off = null;
	// Capture with the new map state: temporarily flip, capture, restore.
	tl_edit.value[mbase] = _on
	if (tl_edit.value[base] != null)
		_off = driver_capture_offset(slot, tl_edit.value[base], tl_edit.value[base + 1], tl_edit.value[base + 2]);
	tl_edit.value[mbase] = !_on
	tl_value_set_start(action_tl_frame_driver_map, false)
	tl_value_set(mbase, _on, false)
	if (_off != null)
		tl_value_set(base + 4, _off, false)
	tl_value_set_done()
}
