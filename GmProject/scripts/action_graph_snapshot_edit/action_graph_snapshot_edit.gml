/// Undo entry for a detached channel point drag: before is a
/// graph_curve_snapshot taken at grab time, the after snapshot
/// is taken here at release. One undo entry restores the
/// whole keyframe list (frames, values, channel keyed flags
/// and selection) exactly.
function action_graph_snapshot_edit(timeline, beforesnap)
{
	with (history_set(action_graph_kf_edit))
	{
		graph_tl_save_id = save_id_get(timeline)
		graph_values = []
		graph_snapshot_before = beforesnap
		graph_snapshot_after = graph_curve_snapshot(timeline)
	}
	return 0
}
