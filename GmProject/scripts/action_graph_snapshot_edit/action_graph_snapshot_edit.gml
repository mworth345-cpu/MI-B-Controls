/// Undo entry for a detached channel point drag: beforesnap is
/// a graph_curve_snapshot taken at grab time, the after
/// snapshot is taken here at release. One undo entry restores
/// the whole keyframe list (frames, values, channel keyed
/// flags and selection) exactly. No with() here: CppGen gave
/// this function no self scope, so the history object is
/// written through its handle instead.
function action_graph_snapshot_edit(timeline, beforesnap)
{
	project_changed = true
	var hist = history_set(action_graph_kf_edit);
	hist.graph_tl_save_id = save_id_get(timeline)
	hist.graph_values = []
	hist.graph_snapshot_before = beforesnap
	hist.graph_snapshot_after = graph_curve_snapshot(timeline)
	return 0
}
