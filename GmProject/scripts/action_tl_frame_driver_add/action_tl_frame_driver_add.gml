/// action_tl_frame_driver_add()
/// @desc v24 + button (Brooks): add a driver (max 5). Sets the
/// lowest free DRIVER_MASK bit, one undo entry, selects its tab.
/// Returns the slot, or -1 when already at 5.
function action_tl_frame_driver_add()
{
	var mask = driver_shown_mask(tl_edit);
	for (var slot = 0; slot < 5; slot++)
	{
		if (mask & (1 << slot))
			continue
		tl_value_set_start(action_tl_frame_driver_add, false)
		tl_value_set(e_value.DRIVER_MASK, mask | (1 << slot), false)
		tl_value_set_done()
		return slot
	}
	return -1
}
