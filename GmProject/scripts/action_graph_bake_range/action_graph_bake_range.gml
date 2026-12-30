/// action_graph_bake_range(val, add)
/// @desc Graph Bake dropdown Start/End/Step draggers, same
/// behaviour as action_bake_range for the constraint Bake
/// panels: axis_edit picks the field (0 start, 1 end with
/// -1 = whole timeline, 2 step), drag sends a delta with
/// add = true, typing sends the absolute value.

function action_graph_bake_range(val, add)
{
	if (axis_edit = 0)
		timeline_graph_bake_start = clamp(round(timeline_graph_bake_start * add + val), 0, 100000)
	else if (axis_edit = 1)
		timeline_graph_bake_end = clamp(round(timeline_graph_bake_end * add + val), -1, 100000)
	else
		timeline_graph_bake_step = clamp(round(timeline_graph_bake_step * add + val), 1, 1000)
}
