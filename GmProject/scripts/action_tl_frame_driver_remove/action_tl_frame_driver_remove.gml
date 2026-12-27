/// action_tl_frame_driver_remove(slot)
/// @desc v24 Remove driver: clears source, resets ratio/offset
/// and Map a range, one undo entry. Channel picks are kept.
function action_tl_frame_driver_remove(slot)
{
	var base = e_value.DRIVER1_TARGET + slot * 5;
	var mbase = e_value.DRIVER1_MAP + slot * 5;
	tl_value_set_start(action_tl_frame_driver_remove, false)
	tl_value_set(base, null, false)
	tl_value_set(base + 3, 1, false)
	tl_value_set(base + 4, 0, false)
	tl_value_set(mbase, false, false)
	tl_value_set(mbase + 1, 0, false)
	tl_value_set(mbase + 2, 1, false)
	tl_value_set(mbase + 3, 0, false)
	tl_value_set(mbase + 4, 1, false)
	tl_value_set_done()
}
