/// action_tl_frame_transition(name)
/// @arg name
/// @desc Picking a transition is per-channel interpolation in
/// graph mode: with X/Y/Z channel(s) selected it writes MODE 2
/// + the transition name for those channels only, on the
/// selected keyframe(s) (right-click menu included), leaving
/// every other channel and the stock transition untouched.
/// With no channel selected (or graph off) it is the stock
/// shared transition, and every graph channel returns to
/// MODE 0 inherit so the transition works again even after
/// graph handle edits (MODE 1 custom used to ignore it).
/// "bezier" with channel(s) selected is the exception: it
/// writes MODE 1 custom absolute handles for those channels
/// (seeded, one undo entry), so the Bezier button in OTHER
/// unlocks the graph handles again after a named transition
/// hid them.

function action_tl_frame_transition(name)
{
	var channels = graph_curve_selected_channels();

	if (name = "bezier" && array_length(channels) > 0)
	{
		var oldvalues = graph_curve_apply_bezier(app.tl_edit, channels);
		if (array_length(oldvalues) > 0)
			action_graph_kf_edit(app.tl_edit, oldvalues)
		project_changed = true
		render_samples = -1
		with (app.tl_edit)
			tl_update_values()
		with (app)
			tl_update_matrix()
		return 0
	}

	// Transition picks target the selected keyframe segment,
	// not the marker keyframe graph editing uses, so start
	// with graph mode briefly off (stock selected-key rules).
	var graphwas = app.timeline_graph_show;
	app.timeline_graph_show = false
	tl_value_set_start(action_tl_frame_transition, false)
	app.timeline_graph_show = graphwas

	if (array_length(channels) > 0)
	{
		for (var i = 0; i < array_length(channels); i++)
		{
			tl_value_set(graph_curve_base(channels[i]), 2, false)
			tl_value_set(graph_curve_transition_vid(channels[i]), name, false)
		}
	}
	else
	{
		tl_value_set(e_value.TRANSITION, name, false)
		for (var c = 0; c < 12; c++)
		{
			tl_value_set(graph_curve_base(c), 0, false)
			tl_value_set(graph_curve_transition_vid(c), "", false)
		}
	}
	tl_value_set_done()
}
