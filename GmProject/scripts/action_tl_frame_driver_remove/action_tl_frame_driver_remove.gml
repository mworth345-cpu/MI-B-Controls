/// action_tl_frame_driver_remove(slot)
/// @desc v24 Remove driver: clears source, resets ratio/offset
/// and Map a range, clears its DRIVER_MASK bit (tab
/// disappears), one undo entry. Channel picks are kept.
function action_tl_frame_driver_remove(slot)
{
	var base = driver_base(slot);
	var mbase = driver_map_base(slot);
	tl_value_set_start(action_tl_frame_driver_remove, false)
	tl_value_set(base, null, false)
	tl_value_set(base + 3, 1, false)
	tl_value_set(base + 4, 0, false)
	tl_value_set(mbase, false, false)
	tl_value_set(mbase + 1, 0, false)
	tl_value_set(mbase + 2, 1, false)
	tl_value_set(mbase + 3, 0, false)
	tl_value_set(mbase + 4, 1, false)
	tl_value_set(e_value.DRIVER_MASK, driver_shown_mask(tl_edit) & ~(1 << slot), false)
	tl_value_set_done()
}
