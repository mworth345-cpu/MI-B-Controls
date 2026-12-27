/// action_bake_range()
/// @desc v20 Bake range draggers (start/end/step). axis_edit picks
/// the field: 0 start, 1 end (-1 = whole timeline), 2 step.

function action_bake_range(val, add)
{
	if (axis_edit = 0)
		bake_start = max(0, round(bake_start * add + val))
	else if (axis_edit = 1)
		bake_end = max(-1, round(bake_end * add + val))
	else
		bake_step = max(1, round(bake_step * add + val))
}
