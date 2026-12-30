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

	// Multi point selection (box-select): the transition
	// applies to exactly the selected points, not every
	// selected channel on every selected keyframe. One
	// undo entry; single/no point selection keeps the
	// existing behaviour below unchanged.
	if (app.timeline_graph_show && array_length(app.timeline_graph_points_kf) > 1 && instance_exists(app.tl_edit))
	{
		var pointold = [];
		var pointseen = ds_map_create();
		for (var pti = 0; pti < array_length(app.timeline_graph_points_kf); pti++)
		{
			var pkf = app.timeline_graph_points_kf[pti];
			var pchan = app.timeline_graph_points_chan[pti];
			if (!instance_exists(pkf) || pkf.timeline != app.tl_edit || graph_channel_locked(app.tl_edit, pchan))
				continue
			var pbase = graph_curve_base(pchan);
			var ptransvid = graph_curve_transition_vid(pchan);
			var pkidx = ds_list_find_index(app.tl_edit.keyframe_list, pkf);
			var pnext = (name = "bezier") ? graph_curve_next_keyed(app.tl_edit, pkf, pchan) : null;
			// Snapshot before writing, once per keyframe+value
			var snapk = [pkidx, pkidx];
			var snapv = [pbase, ptransvid];
			if (name = "bezier")
			{
				snapk[array_length(snapk)] = pkidx
				snapv[array_length(snapv)] = pbase + 1
				snapk[array_length(snapk)] = pkidx
				snapv[array_length(snapv)] = pbase + 2
				if (pnext != null)
				{
					var pnidx = ds_list_find_index(app.tl_edit.keyframe_list, pnext);
					snapk[array_length(snapk)] = pnidx
					snapv[array_length(snapv)] = pbase + 3
					snapk[array_length(snapk)] = pnidx
					snapv[array_length(snapv)] = pbase + 4
				}
			}
			for (var si = 0; si < array_length(snapk); si++)
			{
				var sekey = string(snapk[si]) + ":" + string(snapv[si]);
				if (!ds_map_exists(pointseen, sekey))
				{
					pointseen[?sekey] = true
					pointold[array_length(pointold)] = [snapk[si], snapv[si], app.tl_edit.keyframe_list[|snapk[si]].value[snapv[si]]]
				}
			}
			if (name = "bezier")
			{
				if (pnext != null && is_real(pkf.value[graph_curve_vid(pchan)]))
					graph_curve_seed(pkf, pnext, graph_curve_vid(pchan))
				else
				{
					pkf.value[pbase] = 1
					pkf.value[pbase + 1] = 10
					pkf.value[pbase + 2] = 0
				}
				pkf.value[ptransvid] = ""
			}
			else
			{
				pkf.value[pbase] = 2
				pkf.value[ptransvid] = name
			}
		}
		ds_map_destroy(pointseen)
		if (array_length(pointold) > 0)
			action_graph_kf_edit(app.tl_edit, pointold)
		project_changed = true
		render_samples = -1
		scene_edit_invalidate()
		with (app.tl_edit)
			tl_update_values()
		with (app)
			tl_update_matrix()
		return 0
	}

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
