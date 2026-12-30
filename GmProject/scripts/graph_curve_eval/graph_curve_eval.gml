/// graph_curve_eval
/// @desc Per-channel graph curves (Option B: real Blender-style
/// absolute handles). Stock Mine-imator stores ONE transition per
/// keyframe, shared by every channel, so dragging a graph handle
/// used to change all channels together. Here each of the 12
/// transform channels (Position/Rotation/Scale/Bend X/Y/Z) has
/// its own curve data appended at the end of e_value, 5 values
/// per channel: MODE, HANDLE_R_DX, HANDLE_R_DY, HANDLE_L_DX,
/// HANDLE_L_DY. MODE 0 (default) inherits the stock transition,
/// so old projects play exactly as before and only changed curve
/// values are saved. MODE 1 on a keyframe means the segment
/// leaving that keyframe uses absolute bezier handles: the right
/// handle is stored on the start keyframe, the left handle on the
/// end keyframe, both as (frame offset, value offset) from their
/// keyframe. Flat channels can overshoot because handle height
/// is an absolute value offset, not a fraction of the segment.
/// The graph drawing and tl_update_values_ease call this same
/// evaluator, so the curve shown is the curve that plays. Stock
/// Mine-imator ignores the unknown GRAPH_* value names on load
/// and falls back to the shared transition (bake for sharing is
/// a later stage).
///
/// Per-channel interpolation (Blender-style): MODE is the
/// channel's interpolation mode for the segment leaving a
/// keyframe. 0 = inherit the stock shared TRANSITION, 1 =
/// custom absolute bezier handles, 2 = a named transition
/// stored per channel in GRAPH_<channel>_TRANSITION (linear,
/// instant, bezier, easeinquad, ...). Picking a transition
/// with a graph channel selected writes MODE 2 + the name for
/// that channel only, so it works even after the channel was
/// graph-edited (MODE 1 used to ignore the transition menu).
/// Picking one with no channel selected (or graph off) writes
/// the stock transition and clears every channel back to
/// MODE 0, so the shared transition works again everywhere.

/// Draw a line clipped geometrically to a rectangle. The graph
/// also uses the native clip shader, but segment endpoints are
/// clipped here first so a segment that starts before the plot
/// (for example frame 0 scrolled under the channel list) can
/// never paint across the list if the shader clip is inactive.
/// Liang-Barsky: keep the parameter range inside all four edges;
/// segments wholly outside draw nothing, crossing segments start
/// exactly on the edge with the correct interpolated height.
function graph_draw_line_clipped(x1, y1, x2, y2, rx, ry, rw, rh, color, alpha, width = 1)
{
	var dx = x2 - x1, dy = y2 - y1;
	var t0 = 0, t1 = 1;
	var edges = [[-dx, x1 - rx], [dx, rx + rw - x1], [-dy, y1 - ry], [dy, ry + rh - y1]];
	for (var i = 0; i < 4; i++)
	{
		var pp = edges[i][0], qq = edges[i][1];
		if (pp = 0)
		{
			if (qq < 0)
				return 0
		}
		else
		{
			var tt = qq / pp;
			if (pp < 0)
			{
				if (tt > t1) return 0
				if (tt > t0) t0 = tt
			}
			else
			{
				if (tt < t0) return 0
				if (tt < t1) t1 = tt
			}
		}
	}
	var lx1 = x1 + dx * t0, ly1 = y1 + dy * t0, lx2 = x1 + dx * t1, ly2 = y1 + dy * t1;
	if (width <= 1)
		draw_line_ext(lx1, ly1, lx2, ly2, color, alpha)
	else
	{
		// Curve thickness setting: native wide line, same
		// geometric clip above + clip shader, alpha kept
		var prevalpha = draw_get_alpha();
		draw_set_alpha(prevalpha * alpha)
		draw_line_width_color(lx1, ly1, lx2, ly2, width, color, color)
		draw_set_alpha(prevalpha)
	}
	return 1
}

function graph_curve_channel(vid)
{
	if (vid >= e_value.POS_X && vid <= e_value.SCA_Z)
		return vid - e_value.POS_X
	if (vid >= e_value.BEND_ANGLE_X && vid <= e_value.BEND_ANGLE_Z)
		return 9 + (vid - e_value.BEND_ANGLE_X)
	return -1
}

function graph_curve_base(channel)
{
	return e_value.GRAPH_POS_X_MODE + channel * 5
}

/// Per-channel keyed flag (graph mode):
/// GRAPH_<channel>_KEYED appended after the 60 curve values.
/// Default 1 = keyed, so stock/legacy keyframes key every
/// channel exactly as before and only unkeyed channels (0)
/// are written to the project file. A keyframe created by
/// moving/changing an object in graph mode starts unkeyed
/// everywhere; tl_value_set keys only the channels actually
/// changed, and evaluation/graph drawing interpolate each
/// channel between its own keyed keyframes only, so other
/// channels get no keyframe inserted into their curve.
function graph_curve_keyed_vid(channel)
{
	return e_value.GRAPH_POS_X_KEYED + channel
}

function graph_curve_is_keyed(kf, channel)
{
	if (kf = null || channel < 0)
		return true
	var v = kf.value[graph_curve_keyed_vid(channel)];
	return !is_real(v) || v != 0
}

function graph_curve_is_custom(kf, channel)
{
	if (kf = null || channel < 0)
		return false
	return kf.value[graph_curve_base(channel)] = 1
}

function graph_curve_transition_vid(channel)
{
	return e_value.GRAPH_POS_X_TRANSITION + channel
}

function graph_curve_mode(kf, channel)
{
	if (kf = null || channel < 0)
		return 0
	var m = kf.value[graph_curve_base(channel)];
	return is_real(m) ? m : 0
}

/// Effective transition name for one channel's segment leaving
/// kf: custom handles read as "bezier", MODE 2 reads its own
/// stored name, MODE 0 inherits the stock shared transition.
function graph_curve_transition(kf, channel)
{
	if (kf = null)
		return "linear"
	var mode = graph_curve_mode(kf, channel);
	if (mode = 1)
		return "bezier"
	if (mode = 2)
	{
		var name = kf.value[graph_curve_transition_vid(channel)];
		if (is_string(name) && name != "")
			return name
	}
	var stock = kf.value[e_value.TRANSITION];
	return is_string(stock) ? stock : "linear"
}

/// Eased progress for a non-custom segment of one channel.
/// MODE 2 "bezier" uses the keyframe's stock ease-in/out
/// values (the Keyframe settings sliders), like stock bezier.
function graph_curve_progress(kf, channel, t)
{
	var trans = graph_curve_transition(kf, channel);
	if (trans = "bezier" && is_real(kf.value[e_value.EASE_IN_X]) && is_real(kf.value[e_value.EASE_IN_Y]) && is_real(kf.value[e_value.EASE_OUT_X]) && is_real(kf.value[e_value.EASE_OUT_Y]))
		return ease_bezier_curve([0, 0], [kf.value[e_value.EASE_IN_X], kf.value[e_value.EASE_IN_Y]], [kf.value[e_value.EASE_OUT_X], kf.value[e_value.EASE_OUT_Y]], [1, 1], t)
	return ease(trans, t)
}

/// Channels selected in the graph channel tree for tl_edit,
/// as channel indices 0..11. Empty when graph mode is off
/// or no X/Y/Z row is selected.
/// Channel lock (v92): locked channel curve/points stay
/// visible but cannot be grabbed, box-selected, deleted,
/// transitioned or Auto-smoothed. Session/app state keyed
/// by object+channel like pin/eye, cleared on project
/// reset, never written into the project file.
function graph_channel_locked(timeline, channel)
{
	if (!instance_exists(timeline))
		return false
	var key = string(timeline) + ":" + string(channel div 3) + ":" + string(channel mod 3);
	return ds_map_exists(app.timeline_graph_channel_locked, key) && app.timeline_graph_channel_locked[?key]
}

function graph_curve_selected_channels()
{
	var result = [];
	if (!app.timeline_graph_show || !instance_exists(app.tl_edit))
		return result
	for (var g = 0; g < 4; g++)
	{
		for (var a = 0; a < 3; a++)
		{
			var key = string(app.tl_edit) + ":" + string(g) + ":" + string(a);
			if (ds_map_exists(app.timeline_graph_channel_selected, key) && app.timeline_graph_channel_selected[?key] &&
				!graph_channel_locked(app.tl_edit, g * 3 + a))
				result[array_length(result)] = g * 3 + a
		}
	}
	return result
}

/// Delete the selected channel(s)' keys on the selected
/// keyframe(s) of one timeline, Blender-style: only those
/// channels are unkeyed (GRAPH_<channel>_KEYED = 0), so the
/// keyframe itself and every other channel key on the same
/// frame stay. The channel then interpolates between its
/// neighbouring keyed keyframes (or holds/defaults when none
/// remain, see tl_update_values_ease). Curve data is kept, so
/// re-keying the channel at that frame brings its handles
/// back. Returns the undo snapshot for action_graph_kf_edit;
/// empty when none of the selected channels was keyed there.
function graph_curve_delete_selected_channels(timeline, channels)
{
	var oldvalues = [];
	for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
	{
		var kf = timeline.keyframe_list[|k];
		if (!kf.selected)
			continue
		for (var i = 0; i < array_length(channels); i++)
		{
			if (!graph_curve_is_keyed(kf, channels[i]) || graph_channel_locked(timeline, channels[i]))
				continue
			var keyedvid = graph_curve_keyed_vid(channels[i]);
			oldvalues[array_length(oldvalues)] = [k, keyedvid, kf.value[keyedvid]]
			kf.value[keyedvid] = 0
		}
	}
	return oldvalues
}

/// Graph point selection (v90 box-select / multi-drag): a
/// selected point is one (keyframe, channel) pair on the
/// selected object only, kept in parallel arrays on app
/// (timeline_graph_points_kf / _chan). Parallel arrays keep
/// CppGen typing simple. The point set is kept in sync with
/// the stock keyframe selection flags and the channel-tree
/// selection, so Delete, the transition menu and Auto keep
/// working: Delete unkeys exactly the selected points, the
/// transition menu applies per selected point when several
/// are selected, and a single selected point behaves exactly
/// like the old click-a-point selection.
function graph_point_index(kf, channel)
{
	for (var i = 0; i < array_length(app.timeline_graph_points_kf); i++)
		if (app.timeline_graph_points_kf[i] = kf && app.timeline_graph_points_chan[i] = channel)
			return i
	return -1
}

function graph_point_selected(kf, channel)
{
	return graph_point_index(kf, channel) >= 0
}

/// Fast membership set for one graph draw pass, so checking
/// every visible point against a big box selection is not
/// a scan per point. Caller destroys the map.
function graph_point_set()
{
	var pointset = ds_map_create();
	for (var i = 0; i < array_length(app.timeline_graph_points_kf); i++)
		pointset[?(string(app.timeline_graph_points_kf[i]) + ":" + string(app.timeline_graph_points_chan[i]))] = true
	return pointset
}

function graph_points_clear()
{
	app.timeline_graph_points_kf = []
	app.timeline_graph_points_chan = []
	return 0
}

/// Sync stock keyframe flags + channel-tree selection from
/// the point set. clearchan also clears the channel-tree
/// selection when the point set is empty (click-empty).
function graph_points_sync(clearchan)
{
	if (!instance_exists(app.tl_edit))
		return 0
	var tl = app.tl_edit;
	for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
		tl.keyframe_list[|k].selected = false
	tl.keyframe_select = null
	tl.keyframe_select_amount = 0
	if (array_length(app.timeline_graph_points_kf) > 0 || clearchan)
		ds_map_clear(app.timeline_graph_channel_selected)
	for (var i = 0; i < array_length(app.timeline_graph_points_kf); i++)
	{
		var kf = app.timeline_graph_points_kf[i];
		var chan = app.timeline_graph_points_chan[i];
		if (!instance_exists(kf))
			continue
		if (!kf.selected)
		{
			kf.selected = true
			tl.keyframe_select_amount++
		}
		tl.keyframe_select = kf
		app.timeline_graph_channel_selected[?(string(tl) + ":" + string(chan div 3) + ":" + string(chan mod 3))] = true
	}
	return 0
}

/// Drop points whose keyframe died (undo/redo snapshot
/// restore recreates keyframes), belongs to another object
/// (selected-object-only rule), or is no longer keyed for
/// that channel. Skipped while dragging: a detached
/// carrier unkeys the original for that channel mid-drag.
function graph_points_prune()
{
	if (app.timeline_graph_drag_kf != null || array_length(app.timeline_graph_points_kf) = 0)
		return 0
	var keptkf = [];
	var keptchan = [];
	var dropped = false;
	for (var i = 0; i < array_length(app.timeline_graph_points_kf); i++)
	{
		var kf = app.timeline_graph_points_kf[i];
		var chan = app.timeline_graph_points_chan[i];
		if (instance_exists(kf) && instance_exists(app.tl_edit) && kf.timeline = app.tl_edit && graph_curve_is_keyed(kf, chan) && !graph_channel_locked(app.tl_edit, chan))
		{
			keptkf[array_length(keptkf)] = kf
			keptchan[array_length(keptchan)] = chan
		}
		else
			dropped = true
	}
	if (dropped)
	{
		app.timeline_graph_points_kf = keptkf
		app.timeline_graph_points_chan = keptchan
		graph_points_sync(false)
	}
	return 0
}

function graph_points_set_single(kf, channel)
{
	app.timeline_graph_points_kf = [kf]
	app.timeline_graph_points_chan = [channel]
	graph_points_sync(false)
	return 0
}

function graph_points_toggle(kf, channel)
{
	if (graph_channel_locked(app.tl_edit, channel) && graph_point_index(kf, channel) < 0)
		return 0
	var idx = graph_point_index(kf, channel);
	if (idx >= 0)
	{
		var keptkf = [];
		var keptchan = [];
		for (var i = 0; i < array_length(app.timeline_graph_points_kf); i++)
		{
			if (i = idx)
				continue
			keptkf[array_length(keptkf)] = app.timeline_graph_points_kf[i]
			keptchan[array_length(keptchan)] = app.timeline_graph_points_chan[i]
		}
		app.timeline_graph_points_kf = keptkf
		app.timeline_graph_points_chan = keptchan
	}
	else
	{
		app.timeline_graph_points_kf[array_length(app.timeline_graph_points_kf)] = kf
		app.timeline_graph_points_chan[array_length(app.timeline_graph_points_chan)] = channel
	}
	graph_points_sync(false)
	return 0
}

/// Delete exactly the selected points' channel keys (one
/// undo snapshot for action_graph_kf_edit). Other channels
/// on the same frames stay, the object stays selected.
function graph_curve_delete_points(timeline)
{
	var oldvalues = [];
	for (var i = 0; i < array_length(app.timeline_graph_points_kf); i++)
	{
		var kf = app.timeline_graph_points_kf[i];
		var chan = app.timeline_graph_points_chan[i];
		if (!instance_exists(kf) || kf.timeline != timeline || !graph_curve_is_keyed(kf, chan) || graph_channel_locked(timeline, chan))
			continue
		var keyedvid = graph_curve_keyed_vid(chan);
		oldvalues[array_length(oldvalues)] = [ds_list_find_index(timeline.keyframe_list, kf), keyedvid, kf.value[keyedvid]]
		kf.value[keyedvid] = 0
	}
	return oldvalues
}

/// Next keyframe keyed for this channel after kf, or null.
function graph_curve_next_keyed(timeline, kf, channel)
{
	var vid = graph_curve_vid(channel);
	var start = ds_list_find_index(timeline.keyframe_list, kf);
	for (var k = start + 1; k < ds_list_size(timeline.keyframe_list); k++)
	{
		var cand = timeline.keyframe_list[|k];
		if (graph_curve_is_keyed(cand, channel) && is_real(cand.value[vid]))
			return cand
	}
	return null
}

/// True when G should grab the graph point selection
/// instead of starting the viewport modal move: graph on,
/// points selected, mouse over the graph plot (rect stored
/// by tab_timeline_graph each draw), nothing else busy.
function graph_points_g_ready()
{
	if (!app.timeline_graph_show || array_length(app.timeline_graph_points_kf) = 0)
		return false
	if (app.window_busy != "" || app.timeline_graph_drag_kf != null || app.timeline_graph_box_active)
		return false
	var rect = app.timeline_graph_plot_rect;
	return mouse_x >= rect[0] && mouse_x <= rect[0] + rect[2] && mouse_y >= rect[1] && mouse_y <= rect[1] + rect[3]
}

function graph_snapshot_destroy(graphsnap)
{
	if (is_real(graphsnap) && graphsnap >= 0 && ds_exists(graphsnap, ds_type_list))
	{
		for (var i = 0; i < ds_list_size(graphsnap); i++)
			ds_list_destroy(graphsnap[|i])
		ds_list_destroy(graphsnap)
	}
	return 0
}

/// Start dragging every selected point together (mouse
/// drag of a selected point, or G grab). Shared keyframes:
/// when every keyed channel on a keyframe is selected the
/// whole keyframe moves; when only some channels are
/// selected each one detaches onto its own carrier (the
/// single-point detach, generalised) and merges back on
/// release. Group X clamp is worked out here: the whole
/// group stops when the first point would land on or cross
/// an unselected neighbour key on its channel (whole
/// keyframes also stop at any non-moving keyframe), so
/// spacing inside the group is kept and nothing collides.
/// rangeslo/hi are the frozen per-channel value ranges, so
/// a Normalize Y drag moves points together on screen.
/// One whole-list snapshot = one undo entry / exact cancel.
function graph_multi_drag_start(timeline, rangeslo, rangeshi, grabmode)
{
	graph_points_prune() // locked points never join a multi-drag/G grab
	var npoints = array_length(app.timeline_graph_points_kf);
	if (npoints = 0 || !instance_exists(timeline))
		return false
	// Whole-keyframe flags first, before any detach unkeys
	// channels on the originals
	var wholeflags = array_create(npoints, false);
	for (var i = 0; i < npoints; i++)
	{
		var kf = app.timeline_graph_points_kf[i];
		var whole = true;
		for (var c = 0; c < 12; c++)
		{
			if (graph_curve_is_keyed(kf, c) && graph_point_index(kf, c) < 0)
				whole = false
		}
		wholeflags[i] = whole
	}
	// Group clamp from unselected neighbours
	var mindelta = -1000000;
	var maxdelta = 1000000;
	for (var i2 = 0; i2 < npoints; i2++)
	{
		var pkf = app.timeline_graph_points_kf[i2];
		var pchan = app.timeline_graph_points_chan[i2];
		mindelta = max(mindelta, -pkf.position)
		for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
		{
			var cand = timeline.keyframe_list[|k];
			if (cand = pkf)
				continue
			// Channel neighbour that is not itself selected
			if (graph_curve_is_keyed(cand, pchan) && graph_point_index(cand, pchan) < 0)
			{
				if (cand.position < pkf.position)
					mindelta = max(mindelta, cand.position + 1 - pkf.position)
				else if (cand.position > pkf.position)
					maxdelta = min(maxdelta, cand.position - 1 - pkf.position)
			}
			// A whole moving keyframe also stops at any
			// keyframe that is not moving whole with it
			if (wholeflags[i2])
			{
				var candmoving = false;
				for (var j = 0; j < npoints; j++)
					if (wholeflags[j] && app.timeline_graph_points_kf[j] = cand)
						candmoving = true
				if (!candmoving)
				{
					if (cand.position < pkf.position)
						mindelta = max(mindelta, cand.position + 1 - pkf.position)
					else if (cand.position > pkf.position)
						maxdelta = min(maxdelta, cand.position - 1 - pkf.position)
				}
			}
		}
	}
	if (maxdelta < mindelta)
	{
		mindelta = 0
		maxdelta = 0
	}
	app.timeline_graph_drag_snapshot = graph_curve_snapshot(timeline)
	app.timeline_graph_drag_multi_kf = []
	app.timeline_graph_drag_multi_chan = []
	app.timeline_graph_drag_multi_vid = []
	app.timeline_graph_drag_multi_orig_kf = []
	app.timeline_graph_drag_multi_orig_pos = []
	app.timeline_graph_drag_multi_orig_val = []
	app.timeline_graph_drag_multi_detach = []
	app.timeline_graph_drag_multi_lo = []
	app.timeline_graph_drag_multi_hi = []
	for (var i3 = 0; i3 < npoints; i3++)
	{
		var okf = app.timeline_graph_points_kf[i3];
		var ochan = app.timeline_graph_points_chan[i3];
		var ovid = graph_curve_vid(ochan);
		var carrier = wholeflags[i3] ? okf : graph_curve_detach_channel(timeline, okf, ochan);
		app.timeline_graph_drag_multi_kf[i3] = carrier
		app.timeline_graph_drag_multi_chan[i3] = ochan
		app.timeline_graph_drag_multi_vid[i3] = ovid
		app.timeline_graph_drag_multi_orig_kf[i3] = okf
		app.timeline_graph_drag_multi_orig_pos[i3] = okf.position
		app.timeline_graph_drag_multi_orig_val[i3] = okf.value[ovid]
		app.timeline_graph_drag_multi_detach[i3] = !wholeflags[i3]
		app.timeline_graph_drag_multi_lo[i3] = rangeslo[ochan]
		app.timeline_graph_drag_multi_hi[i3] = rangeshi[ochan]
	}
	app.timeline_graph_drag_multi = true
	app.timeline_graph_drag_grab = grabmode
	app.timeline_graph_drag_changed = false
	app.timeline_graph_drag_min_delta = mindelta
	app.timeline_graph_drag_max_delta = maxdelta
	app.timeline_graph_drag_tl = timeline
	app.timeline_graph_drag_handle = -1
	app.timeline_graph_drag_seeded = false
	app.timeline_graph_drag_mx = mouse_x
	app.timeline_graph_drag_my = mouse_y
	app.timeline_graph_drag_kf = app.timeline_graph_drag_multi_kf[0]
	app.timeline_graph_drag_kf2 = null
	return true
}

/// Apply the multi-drag delta: same frame shift for every
/// point (group-clamped), same screen Y distance for every
/// point (per-channel range, so Normalize points stay
/// together on screen). Handles travel with their points
/// because handle offsets are relative to the keyframe.
function graph_multi_drag_apply(ploth, zoom)
{
	var dframes = clamp(round((mouse_x - app.timeline_graph_drag_mx) / max(0.001, zoom)), app.timeline_graph_drag_min_delta, app.timeline_graph_drag_max_delta);
	var dypx = mouse_y - app.timeline_graph_drag_my;
	for (var i = 0; i < array_length(app.timeline_graph_drag_multi_kf); i++)
	{
		var kf = app.timeline_graph_drag_multi_kf[i];
		if (!instance_exists(kf))
			continue
		kf.position = app.timeline_graph_drag_multi_orig_pos[i] + dframes
		kf.value[app.timeline_graph_drag_multi_vid[i]] = app.timeline_graph_drag_multi_orig_val[i] - dypx / max(1, ploth) * (app.timeline_graph_drag_multi_hi[i] - app.timeline_graph_drag_multi_lo[i])
	}
	if (dframes != 0 || dypx != 0)
		app.timeline_graph_drag_changed = true
	graph_curve_sort_keyframes(app.timeline_graph_drag_tl)
	tl_update_length()
	return 0
}

function graph_multi_drag_cleanup()
{
	app.timeline_graph_drag_multi = false
	app.timeline_graph_drag_grab = false
	app.timeline_graph_drag_multi_kf = []
	app.timeline_graph_drag_multi_chan = []
	app.timeline_graph_drag_multi_vid = []
	app.timeline_graph_drag_multi_orig_kf = []
	app.timeline_graph_drag_multi_orig_pos = []
	app.timeline_graph_drag_multi_orig_val = []
	app.timeline_graph_drag_multi_detach = []
	app.timeline_graph_drag_multi_lo = []
	app.timeline_graph_drag_multi_hi = []
	app.timeline_graph_drag_detach = false
	app.timeline_graph_drag_orig_kf = null
	app.timeline_graph_drag_snapshot = -1
	app.timeline_graph_drag_kf = null
	app.timeline_graph_drag_kf2 = null
	app.timeline_graph_drag_tl = null
	if (app.window_busy = "timelinegraphdrag")
		app.window_busy = ""
	return 0
}

/// Release/confirm a multi-drag: detached carriers merge
/// back into their original (same frame) or an existing
/// keyframe at the target frame, the point selection is
/// rebuilt on the merged keyframes, and the whole move is
/// one undo entry. No change = no undo entry.
function graph_multi_drag_finish()
{
	var timeline = app.timeline_graph_drag_tl;
	var changed = app.timeline_graph_drag_changed;
	var graphsnap = app.timeline_graph_drag_snapshot;
	var newkf = [];
	var newchan = [];
	for (var i = 0; i < array_length(app.timeline_graph_drag_multi_kf); i++)
	{
		var carrier = app.timeline_graph_drag_multi_kf[i];
		var chan = app.timeline_graph_drag_multi_chan[i];
		var holder = carrier;
		if (app.timeline_graph_drag_multi_detach[i] && instance_exists(carrier) && instance_exists(app.timeline_graph_drag_multi_orig_kf[i]))
			holder = graph_curve_merge_channel(timeline, carrier, app.timeline_graph_drag_multi_orig_kf[i], chan)
		if (instance_exists(holder))
		{
			newkf[array_length(newkf)] = holder
			newchan[array_length(newchan)] = chan
		}
	}
	graph_curve_sort_keyframes(timeline)
	app.timeline_graph_points_kf = newkf
	app.timeline_graph_points_chan = newchan
	graph_points_sync(false)
	if (changed)
		action_graph_snapshot_edit(timeline, graphsnap)
	else
		graph_snapshot_destroy(graphsnap)
	graph_multi_drag_cleanup()
	return changed
}

/// Esc/right-click during a multi-drag or G grab: restore
/// the exact pre-drag keyframe list and rebuild the point
/// selection on the restored keyframes (snapshot restore
/// recreates instances, so points are found by frame+channel).
function graph_multi_drag_cancel()
{
	var timeline = app.timeline_graph_drag_tl;
	var graphsnap = app.timeline_graph_drag_snapshot;
	var wantpos = [];
	var wantchan = [];
	for (var i = 0; i < array_length(app.timeline_graph_drag_multi_chan); i++)
	{
		wantpos[i] = app.timeline_graph_drag_multi_orig_pos[i]
		wantchan[i] = app.timeline_graph_drag_multi_chan[i]
	}
	graph_curve_snapshot_restore(timeline, graphsnap)
	graph_snapshot_destroy(graphsnap)
	var newkf = [];
	var newchan = [];
	for (var j = 0; j < array_length(wantchan); j++)
	{
		for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
		{
			var kf = timeline.keyframe_list[|k];
			if (kf.position = wantpos[j] && graph_curve_is_keyed(kf, wantchan[j]))
			{
				newkf[array_length(newkf)] = kf
				newchan[array_length(newchan)] = wantchan[j]
				break
			}
		}
	}
	app.timeline_graph_points_kf = newkf
	app.timeline_graph_points_chan = newchan
	graph_points_sync(false)
	graph_multi_drag_cleanup()
	return 0
}

/// Transition the Keyframe settings should show: the first
/// selected graph channel's effective transition on the
/// selected keyframe, else the stock shared transition.
function graph_curve_selected_transition()
{
	var channels = graph_curve_selected_channels();
	if (array_length(channels) > 0)
	{
		var kf = app.tl_edit.keyframe_select;
		if (kf = null)
			kf = app.tl_edit.keyframe_current;
		if (kf != null)
			return graph_curve_transition(kf, channels[0])
	}
	return app.tl_edit.value[e_value.TRANSITION]
}

/// Handles for a segment as [rdx, rdy, ldx, ldy]: the stored
/// absolute handles when custom, otherwise the seed handles that
/// reproduce the current shape (exact for linear and stock
/// bezier, linear approximation for other easing presets).
function graph_curve_handles(kf0, kf1, vid)
{
	var channel = graph_curve_channel(vid);
	var len = kf1.position - kf0.position;
	if (len <= 0)
	{
		// Seamless-repeat wrap segment: real length spans
		// the loop boundary (same maths as the evaluator),
		// otherwise the dx clamps below zero both handles.
		var loopstart = app.timeline_region_start != null ? app.timeline_region_start : 0;
		var loopend = app.timeline_region_end != null ? app.timeline_region_end : app.timeline_length;
		len = max(1, (loopend - loopstart) - (kf0.position - kf1.position))
	}
	var dv = kf1.value[vid] - kf0.value[vid];
	if (graph_curve_is_custom(kf0, channel))
	{
		var base = graph_curve_base(channel);
		var rdx = is_real(kf0.value[base + 1]) ? kf0.value[base + 1] : len / 3;
		var rdy = is_real(kf0.value[base + 2]) ? kf0.value[base + 2] : dv / 3;
		var ldx = is_real(kf1.value[base + 3]) ? kf1.value[base + 3] : -len / 3;
		var ldy = is_real(kf1.value[base + 4]) ? kf1.value[base + 4] : -dv / 3;
		return [clamp(rdx, 0, len), rdy, clamp(ldx, -len, 0), ldy]
	}
	var trans = graph_curve_transition(kf0, channel);
	if (trans = "bezier" && is_real(kf0.value[e_value.EASE_IN_X]) && is_real(kf0.value[e_value.EASE_IN_Y]) && is_real(kf0.value[e_value.EASE_OUT_X]) && is_real(kf0.value[e_value.EASE_OUT_Y]))
		return [kf0.value[e_value.EASE_IN_X] * len, kf0.value[e_value.EASE_IN_Y] * dv,
			(kf0.value[e_value.EASE_OUT_X] - 1) * len, (kf0.value[e_value.EASE_OUT_Y] - 1) * dv]
	return [len / 3, dv / 3, -len / 3, -dv / 3]
}

/// Make a segment custom for ONE channel only, seeding handles
/// from the current shape so the curve does not jump.
function graph_curve_seed(kf0, kf1, vid)
{
	var channel = graph_curve_channel(vid);
	if (channel < 0 || graph_curve_is_custom(kf0, channel))
		return 0
	var h = graph_curve_handles(kf0, kf1, vid);
	var base = graph_curve_base(channel);
	kf0.value[base] = 1
	kf0.value[base + 1] = h[0]
	kf0.value[base + 2] = h[1]
	kf1.value[base + 3] = h[2]
	kf1.value[base + 4] = h[3]
	return 0
}

/// Value of one channel at progress t (0..1) across a segment.
/// Only call for custom segments; inherit segments keep the
/// stock shared-transition path in tl_update_values_ease.
function graph_curve_eval_segment(kf0, kf1, vid, t)
{
	return graph_curve_eval_handles(kf0, kf1, vid, t, graph_curve_handles(kf0, kf1, vid))
}

/// Same evaluator with the segment handles already fetched, so
/// graph drawing can fetch them once per segment instead of
/// once per sample. Playback and drawing still solve the exact
/// same cubic, so the curve shown is the curve that plays.
function graph_curve_eval_handles(kf0, kf1, vid, t, h)
{
	var x0 = kf0.position;
	var x1 = kf1.position;
	var v0 = kf0.value[vid];
	var v1 = kf1.value[vid];
	var len = x1 - x0;
	if (len <= 0)
	{
		// Seamless-repeat wrap: next key is the loop's first key,
		// so the real segment length spans the region boundary.
		var loopstart = app.timeline_region_start != null ? app.timeline_region_start : 0;
		var loopend = app.timeline_region_end != null ? app.timeline_region_end : app.timeline_length;
		len = (loopend - loopstart) - (x0 - x1)
		if (len <= 0)
			return v0
		x1 = x0 + len
	}
	if (t <= 0)
		return v0
	if (t >= 1)
		return v1
	var p1x = x0 + h[0], p1y = v0 + h[1];
	var p2x = x1 + h[2], p2y = v1 + h[3];
	var targetx = x0 + t * len;
	// Solve the cubic x(u) = targetx. Handle dx clamps keep
	// x(u) monotonic. Newton steps inside a bisection bracket
	// converge in a few iterations (this runs per custom
	// channel per frame in playback and per graph sample, so
	// the old fixed 24 bisection steps were the hot spot);
	// any step leaving the bracket falls back to bisection.
	var lo = 0, hi = 1, u = t;
	for (var i = 0; i < 16; i++)
	{
		var w = 1 - u;
		var cx = w * w * w * x0 + 3 * w * w * u * p1x + 3 * w * u * u * p2x + u * u * u * x1;
		var dx = cx - targetx;
		if (abs(dx) < 0.000001)
			break
		if (dx < 0)
			lo = u
		else
			hi = u
		var deriv = 3 * (w * w * h[0] + 2 * w * u * (p2x - p1x) + u * u * (-h[2]));
		var un = (deriv > 0.000001) ? u - dx / deriv : (lo + hi) / 2;
		if (un <= lo || un >= hi)
			un = (lo + hi) / 2
		u = un
	}
	var w2 = 1 - u;
	return w2 * w2 * w2 * v0 + 3 * w2 * w2 * u * p1y + 3 * w2 * u * u * p2y + u * u * u * v1
}

/// Apply the Bezier interpolation to the selected channel(s)
/// on the selected keyframe(s) of one timeline: MODE 1 with
/// absolute handles seeded from each segment's current shape
/// (exact for linear and stock bezier, linear-thirds for
/// other easing presets, stored handles kept when already
/// custom), transition name cleared. Other channels and the
/// stock transition are untouched. Returns the undo snapshot
/// ([keyframe index, valueid, oldvalue] entries, deduplicated
/// when segments share a keyframe) for action_graph_kf_edit.
function graph_curve_apply_bezier(timeline, channels)
{
	var oldvalues = [];
	var seen = ds_map_create();
	var nk = ds_list_size(timeline.keyframe_list);
	var anyselected = false;
	for (var k0 = 0; k0 < nk; k0++)
		if (timeline.keyframe_list[|k0].selected)
			anyselected = true
	for (var k = 0; k < nk; k++)
	{
		var kf = timeline.keyframe_list[|k];
		// Selected keyframe(s); with none selected, the
		// keyframe Keyframe settings is showing.
		if (!kf.selected && (anyselected || (kf != timeline.keyframe_select && kf != timeline.keyframe_current)))
			continue
		for (var i = 0; i < array_length(channels); i++)
		{
			var channel = channels[i];
			var vid = graph_curve_vid(channel);
			var base = graph_curve_base(channel);
			var transvid = graph_curve_transition_vid(channel);
			// Next keyed keyframe for this channel = segment end
			var kf1 = null, k1 = -1;
			for (var j = k + 1; j < nk; j++)
			{
				var cand = timeline.keyframe_list[|j];
				if (graph_curve_is_keyed(cand, channel) && is_real(cand.value[vid]))
				{
					kf1 = cand
					k1 = j
					break
				}
			}
			var h = null;
			if (kf1 != null && is_real(kf.value[vid]))
				h = graph_curve_handles(kf, kf1, vid)
			// Snapshot before writing, once per keyframe+value.
			// Parallel int arrays: CppGen cannot type nested arrays here.
			var snapk = [], snapv = [];
			snapk[array_length(snapk)] = k
			snapv[array_length(snapv)] = base
			snapk[array_length(snapk)] = k
			snapv[array_length(snapv)] = transvid
			snapk[array_length(snapk)] = k
			snapv[array_length(snapv)] = base + 1
			snapk[array_length(snapk)] = k
			snapv[array_length(snapv)] = base + 2
			if (h != null)
			{
				snapk[array_length(snapk)] = k1
				snapv[array_length(snapv)] = base + 3
				snapk[array_length(snapk)] = k1
				snapv[array_length(snapv)] = base + 4
			}
			for (var e = 0; e < array_length(snapk); e++)
			{
				var key = string(snapk[e]) + ":" + string(snapv[e]);
				if (!ds_map_exists(seen, key))
				{
					seen[?key] = true
					oldvalues[array_length(oldvalues)] = [snapk[e], snapv[e], timeline.keyframe_list[|snapk[e]].value[snapv[e]]]
				}
			}
			kf.value[base] = 1
			kf.value[transvid] = ""
			if (h != null)
			{
				kf.value[base + 1] = h[0]
				kf.value[base + 2] = h[1]
				kf1.value[base + 3] = h[2]
				kf1.value[base + 4] = h[3]
			}
			else
			{
				// Last keyed key: no segment yet, seed a
				// neutral handle instead of stale values
				kf.value[base + 1] = 10
				kf.value[base + 2] = 0
			}
		}
	}
	ds_map_destroy(seen)
	return oldvalues
}

function graph_curve_vid(channel)
{
	if (channel < 9)
		return e_value.POS_X + channel
	return e_value.BEND_ANGLE_X + (channel - 9)
}

/// Split: a keyframe inserted between kf0 and kf1 keeps the
/// exact curve shape (Blender insert-key). For every channel
/// custom on kf0, the cubic is subdivided at the inserted
/// frame (de Casteljau): kf0's right handle and kf1's left
/// handle shrink to the subdivided handles, the new keyframe
/// gets the curve value at its frame plus its own left/right
/// handles and MODE 1, so both halves together draw and play
/// identically to the original segment. Channels inheriting
/// the stock transition are untouched. The old neighbour
/// handle values are stashed on the new keyframe so removing
/// it (undo of the insert, or deleting it) restores the
/// original segment exactly, unless the handles were edited
/// since (see graph_curve_split_restore).
function graph_curve_split(timeline, kfnew)
{
	// Fresh keyframes copy the timeline's current values, which
	// can carry stale GRAPH data; start from inherit everywhere
	// and let the split fill in the custom channels.
	for (var c = 0; c < 12; c++)
	{
		var cbase = graph_curve_base(c);
		kfnew.value[cbase] = 0
		kfnew.value[cbase + 1] = 0
		kfnew.value[cbase + 2] = 0
		kfnew.value[cbase + 3] = 0
		kfnew.value[cbase + 4] = 0
		kfnew.value[graph_curve_transition_vid(c)] = ""
	}
	var entries = [];
	for (var channel = 0; channel < 12; channel++)
	{
		// Split the segment this channel actually plays: its
		// own nearest KEYED neighbours. Immediate list
		// neighbours may be other-channel keys (this channel
		// unkeyed there, stored value stale), and subdividing
		// that dormant segment pinned the channel wrongly.
		var kf0 = null, kf1 = null;
		for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
		{
			var candkf = timeline.keyframe_list[|k];
			if (!graph_curve_is_keyed(candkf, channel))
				continue
			if (candkf.position < kfnew.position)
				kf0 = candkf
			else if (candkf.position > kfnew.position && kf1 = null)
				kf1 = candkf
		}
		if (kf0 = null || kf1 = null)
			continue
		var x0 = kf0.position, x1 = kf1.position;
		var len = x1 - x0;
		if (len <= 0)
			continue
		if (graph_curve_mode(kf0, channel) = 2)
		{
			// Per-channel named transition: both halves keep it
			kfnew.value[graph_curve_base(channel)] = 2
			kfnew.value[graph_curve_transition_vid(channel)] = kf0.value[graph_curve_transition_vid(channel)]
			kfnew.value[graph_curve_keyed_vid(channel)] = 1
			continue
		}
		if (!graph_curve_is_custom(kf0, channel))
			continue
		var vid = graph_curve_vid(channel);
		var base = graph_curve_base(channel);
		var v0 = kf0.value[vid], v1 = kf1.value[vid];
		if (!is_real(v0) || !is_real(v1))
			continue
		var h = graph_curve_handles(kf0, kf1, vid);
		var p1x = x0 + h[0], p1y = v0 + h[1];
		var p2x = x1 + h[2], p2y = v1 + h[3];
		// Solve x(u) = inserted frame (monotonic, see evaluator)
		var lo = 0, hi = 1, u = (kfnew.position - x0) / len;
		for (var i = 0; i < 24; i++)
		{
			u = (lo + hi) / 2
			var w = 1 - u;
			var cx = w * w * w * x0 + 3 * w * w * u * p1x + 3 * w * u * u * p2x + u * u * u * x1;
			if (cx < kfnew.position)
				lo = u
			else
				hi = u
		}
		// De Casteljau subdivision at u
		var q0x = lerp(x0, p1x, u), q0y = lerp(v0, p1y, u);
		var q1x = lerp(p1x, p2x, u), q1y = lerp(p1y, p2y, u);
		var q2x = lerp(p2x, x1, u), q2y = lerp(p2y, v1, u);
		var r0x = lerp(q0x, q1x, u), r0y = lerp(q0y, q1y, u);
		var r1x = lerp(q1x, q2x, u), r1y = lerp(q1y, q2y, u);
		var sx = lerp(r0x, r1x, u), sy = lerp(r0y, r1y, u);
		entries[array_length(entries)] = [kf0, base + 1, kf0.value[base + 1], q0x - x0]
		entries[array_length(entries)] = [kf0, base + 2, kf0.value[base + 2], q0y - v0]
		entries[array_length(entries)] = [kf1, base + 3, kf1.value[base + 3], q2x - x1]
		entries[array_length(entries)] = [kf1, base + 4, kf1.value[base + 4], q2y - v1]
		kf0.value[base + 1] = q0x - x0
		kf0.value[base + 2] = q0y - v0
		kf1.value[base + 3] = q2x - x1
		kf1.value[base + 4] = q2y - v1
		kfnew.value[vid] = sy
		kfnew.value[graph_curve_keyed_vid(channel)] = 1
		kfnew.value[base] = 1
		kfnew.value[base + 1] = r1x - sx
		kfnew.value[base + 2] = r1y - sy
		kfnew.value[base + 3] = r0x - sx
		kfnew.value[base + 4] = r0y - sy
	}
	if (array_length(entries) > 0)
		kfnew.graph_split_restore = [entries]
	return 0
}

/// Removing a keyframe that split a curve restores the
/// neighbours' original handles, per entry: only while that
/// handle still holds the split-written value; any handle
/// edit since the insert wins for that entry and the rest
/// still restore.
function graph_curve_split_restore(kf)
{
	if (!is_array(kf.graph_split_restore))
		return 0
	var entries = kf.graph_split_restore[0];
	for (var i = 0; i < array_length(entries); i++)
	{
		var entry = entries[i];
		if (instance_exists(entry[0]) && is_real(entry[0].value[entry[1]]) && abs(entry[0].value[entry[1]] - entry[3]) <= 0.000001)
			entry[0].value[entry[1]] = entry[2]
	}
	return 0
}

/// True when any OTHER transform channel is keyed on this
/// keyframe. Mine-imator keyframes are shared by every
/// channel, so dragging one channel's point in X used to move
/// every other channel's key on the same frame with it. When
/// this is true the point drag detaches the grabbed channel
/// onto its own carrier keyframe first (below), so only that
/// channel moves in X; the other keys stay on their frame.
function graph_curve_other_keyed(kf, channel)
{
	for (var c = 0; c < 12; c++)
	{
		if (c != channel && graph_curve_is_keyed(kf, c))
			return true
	}
	return false
}

/// Keep the keyframe list position-sorted after a detached
/// carrier keyframe moves in X past its neighbours.
function graph_curve_sort_keyframes(timeline)
{
	var list = timeline.keyframe_list;
	for (var i = 1; i < ds_list_size(list); i++)
	{
		var kf = list[|i];
		var j = i - 1;
		while (j >= 0 && list[|j].position > kf.position)
		{
			list[|j + 1] = list[|j]
			j--
		}
		list[|j + 1] = kf
	}
	return 0
}

/// Detach ONE channel from a shared keyframe onto a carrier
/// keyframe at the same frame: the carrier copies every value
/// but is keyed only for the grabbed channel, and the original
/// keyframe is unkeyed for that channel, so every other
/// channel's key stays exactly where it was. Dragging the
/// carrier in X then moves only the grabbed channel's key.
/// On release graph_curve_merge_channel folds the carrier back
/// into the original (same frame) or into an existing keyframe
/// at the target frame, so no duplicate frame is left behind.
function graph_curve_detach_channel(timeline, kf, channel)
{
	var carrier = new_obj(obj_keyframe);
	carrier.value = array_copy_1d(kf.value)
	carrier.position = kf.position
	carrier.timeline = timeline
	carrier.selected = false
	carrier.edit = false
	carrier.created = false
	carrier.sound_play_index = null
	carrier.graph_split_restore = null
	if (carrier.value[e_value.SOUND_OBJ] != null)
		carrier.value[e_value.SOUND_OBJ].count++
	for (var c = 0; c < 12; c++)
		carrier.value[graph_curve_keyed_vid(c)] = (c = channel) ? 1 : 0
	kf.value[graph_curve_keyed_vid(channel)] = 0
	ds_list_insert(timeline.keyframe_list, ds_list_find_index(timeline.keyframe_list, kf) + 1, carrier)
	return carrier
}

/// Release a detached carrier: same frame as the original (or
/// an existing keyframe at the target frame) merges the
/// channel's value/curve data into that keyframe and destroys
/// the carrier; any other frame keeps the carrier as the
/// channel's own keyframe. Returns the keyframe that now
/// holds the channel's key.
function graph_curve_merge_channel(timeline, carrier, original, channel)
{
	var target = null;
	if (carrier.position = original.position)
		target = original
	else
	{
		for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
		{
			var kf = timeline.keyframe_list[|k];
			if (kf != carrier && kf.position = carrier.position)
			{
				target = kf
				break
			}
		}
	}
	if (target = null)
		return carrier
	var vid = graph_curve_vid(channel);
	var base = graph_curve_base(channel);
	target.value[vid] = carrier.value[vid]
	for (var f = 0; f < 5; f++)
		target.value[base + f] = carrier.value[base + f]
	target.value[graph_curve_transition_vid(channel)] = carrier.value[graph_curve_transition_vid(channel)]
	target.value[graph_curve_keyed_vid(channel)] = 1
	carrier.graph_split_restore = null
	with (carrier)
		instance_destroy()
	return target
}

/// Whole keyframe-list snapshot for undo of a detached point
/// drag (keyframe count/order can change, so the index-based
/// graph undo cannot describe it). A ds_list of ds_lists:
/// [position, selected, value0, value1, ...]. ds_lists keep
/// CppGen typing simple (no nested arrays).
function graph_curve_snapshot(timeline)
{
	var graphsnap = ds_list_create();
	for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
	{
		var kf = timeline.keyframe_list[|k];
		var entry = ds_list_create();
		ds_list_add(entry, kf.position)
		ds_list_add(entry, kf.selected ? 1 : 0)
		for (var v = 0; v < e_value.amount; v++)
			ds_list_add(entry, kf.value[v])
		ds_list_add(graphsnap, entry)
	}
	return graphsnap
}

function graph_curve_snapshot_restore(timeline, graphsnap)
{
	while (ds_list_size(timeline.keyframe_list) > 0)
	{
		var oldkf = timeline.keyframe_list[|0];
		oldkf.graph_split_restore = null
		with (oldkf)
			instance_destroy()
	}
	timeline.keyframe_select = null
	timeline.keyframe_select_amount = 0
	for (var k = 0; k < ds_list_size(graphsnap); k++)
	{
		var entry = graphsnap[|k];
		var kf = new_obj(obj_keyframe);
		kf.position = entry[|0]
		kf.selected = (entry[|1] > 0)
		kf.edit = false
		kf.created = false
		kf.sound_play_index = null
		kf.graph_split_restore = null
		kf.timeline = timeline
		kf.value = array_create(e_value.amount, null)
		for (var v = 0; v < e_value.amount; v++)
			kf.value[v] = entry[|v + 2]
		if (kf.value[e_value.SOUND_OBJ] != null)
			kf.value[e_value.SOUND_OBJ].count++
		ds_list_add(timeline.keyframe_list, kf)
		if (kf.selected)
		{
			timeline.keyframe_select = kf
			timeline.keyframe_select_amount++
		}
	}
	with (timeline)
		tl_update_values()
	tl_update_length()
	return 0
}

/// Undo the insert split for channels an edit did NOT affect:
/// a keyframe created by moving X inside Y's custom segment
/// split Y's curve and keyed Y there, even though Y was not
/// touched. Restoring Y's neighbour handles and unkeying Y on
/// the new keyframe leaves Y's curve exactly as it was, with
/// no Y point added. Channels the edit affected keep their
/// split (their new key is real) and their restore entries,
/// so undoing the insert still restores them on destroy.
function graph_curve_split_restore_channels(kf, affected)
{
	if (!is_array(kf.graph_split_restore))
		return 0
	var entries = kf.graph_split_restore[0];
	var kept = [];
	for (var i = 0; i < array_length(entries); i++)
	{
		var entry = entries[i];
		var channel = (entry[1] - e_value.GRAPH_POS_X_MODE) div 5;
		if (channel >= 0 && channel < 12 && affected[channel])
			kept[array_length(kept)] = entry
		else if (instance_exists(entry[0]))
			entry[0].value[entry[1]] = entry[2]
	}
	for (var c = 0; c < 12; c++)
	{
		if (!affected[c] && graph_curve_mode(kf, c) != 0)
			kf.value[graph_curve_keyed_vid(c)] = 0
	}
	if (array_length(kept) > 0)
		kf.graph_split_restore = [kept]
	else
		kf.graph_split_restore = null
	return 0
}

/// Prune redundant channel keys on an existing shared
/// keyframe when a graph-mode edit lands on it. Legacy/stock
/// keyframes are keyed for every channel, so moving X at a
/// frame where Y was animated showed points for every other
/// animated channel too, even though the edit only affected
/// X. A channel whose value here is exactly what its curve
/// already passes through (interpolated between its own
/// neighbouring keyed keys, or held from the previous key)
/// carries no authored key at this frame, so it is unkeyed;
/// the curve does not change. Affected channels, custom/
/// named-transition channels (MODE 1/2), the first keyframe
/// and real peaks (value off the curve) are kept. Returns
/// flat [keyedvid, oldflag, keyedvid, oldflag...] pairs
/// (nested arrays break CppGen typing) for the history entry,
/// so undo rekeys them.
function graph_curve_prune_redundant(timeline, kf, affected)
{
	var pruned = [];
	var index = ds_list_find_index(timeline.keyframe_list, kf);
	if (index <= 0)
		return pruned
	for (var c = 0; c < 12; c++)
	{
		if (affected[c] || !graph_curve_is_keyed(kf, c) || graph_curve_mode(kf, c) != 0)
			continue
		var vid = graph_curve_vid(c);
		var val = kf.value[vid];
		if (!is_real(val))
			continue
		var prevkf = null, nextkf = null;
		for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
		{
			var otherkf = timeline.keyframe_list[|k];
			if (otherkf = kf || !graph_curve_is_keyed(otherkf, c) || !is_real(otherkf.value[vid]))
				continue
			if (otherkf.position < kf.position)
				prevkf = otherkf
			else if (otherkf.position > kf.position && nextkf = null)
				nextkf = otherkf
		}
		// Only prune when the merged segment really is the
		// same shape as the two halves: both neighbours must
		// exist, prev must be stock mode, and this keyframe's
		// transition+ease must equal prev's. Otherwise the
		// value can sit on the merged curve while the second
		// half's easing (or an overshoot after the last key)
		// would be lost by unkeying.
		if (prevkf = null || nextkf = null || graph_curve_mode(prevkf, c) != 0)
			continue
		if (kf.value[e_value.TRANSITION] != prevkf.value[e_value.TRANSITION] ||
			kf.value[e_value.EASE_IN_X] != prevkf.value[e_value.EASE_IN_X] ||
			kf.value[e_value.EASE_IN_Y] != prevkf.value[e_value.EASE_IN_Y] ||
			kf.value[e_value.EASE_OUT_X] != prevkf.value[e_value.EASE_OUT_X] ||
			kf.value[e_value.EASE_OUT_Y] != prevkf.value[e_value.EASE_OUT_Y])
			continue
		var t = (kf.position - prevkf.position) / max(1, nextkf.position - prevkf.position);
		var expected = tl_value_interpolate(vid, graph_curve_progress(prevkf, c, t), prevkf.value[vid], nextkf.value[vid]);
		if (expected != null && abs(val - expected) <= 0.0001 + abs(expected) * 0.000001)
		{
			var keyedvid = graph_curve_keyed_vid(c);
			pruned[array_length(pruned)] = keyedvid
			pruned[array_length(pruned)] = kf.value[keyedvid]
			kf.value[keyedvid] = 0
		}
	}
	return pruned
}

/// Evaluated value of ONE transform channel at a frame,
/// exactly as playback sees it: the channel interpolates
/// between its own keyed keyframes only (custom handles,
/// its named transition, or the shared stock transition),
/// holds outside them, and defaults when it has no keys.
/// Bake samples this, so the baked keyframes land on the
/// curve that was playing.
function graph_curve_value_at(timeline, channel, frame)
{
	var vid = graph_curve_vid(channel);
	var prevkf = null, nextkf = null;
	for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
	{
		var kf = timeline.keyframe_list[|k];
		if (!graph_curve_is_keyed(kf, channel) || !is_real(kf.value[vid]))
			continue
		if (kf.position <= frame)
			prevkf = kf
		else if (nextkf = null)
			nextkf = kf
	}
	if (prevkf != null && nextkf != null)
	{
		var t = (frame - prevkf.position) / max(1, nextkf.position - prevkf.position);
		if (graph_curve_is_custom(prevkf, channel))
			return graph_curve_eval_segment(prevkf, nextkf, vid, t)
		return tl_value_interpolate(vid, graph_curve_progress(prevkf, channel, t), prevkf.value[vid], nextkf.value[vid])
	}
	if (prevkf != null)
		return prevkf.value[vid]
	if (nextkf != null)
		return nextkf.value[vid]
	return timeline.value_default[vid]
}

/// Evaluated value of any keyframe value at a frame, for
/// the non-transform values a baked keyframe carries:
/// stock shared-transition interpolation between the
/// neighbouring keyframes, so inserting baked keys does
/// not pin colour/visibility/etc. at the marker's values.
/// Transform channels route to graph_curve_value_at.
function graph_curve_bake_value(timeline, vid, frame)
{
	var channel = graph_curve_channel(vid);
	if (channel >= 0)
		return graph_curve_value_at(timeline, channel, frame)
	var prevkf = null, nextkf = null;
	for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
	{
		var kf = timeline.keyframe_list[|k];
		if (kf.position <= frame)
			prevkf = kf
		else if (nextkf = null)
			nextkf = kf
	}
	if (prevkf != null && nextkf != null && prevkf.value[vid] != null && nextkf.value[vid] != null)
	{
		var t = (frame - prevkf.position) / max(1, nextkf.position - prevkf.position);
		return tl_value_interpolate(vid, graph_curve_progress(prevkf, -1, t), prevkf.value[vid], nextkf.value[vid])
	}
	if (prevkf != null)
		return prevkf.value[vid] // even when null: stock holds it, do not pin nextkf's value backwards
	if (nextkf != null && nextkf.value[vid] != null)
		return nextkf.value[vid]
	return timeline.value_default[vid]
}

/// True when a timeline's animation would play differently
/// in stock Mine-imator / Vexel: any channel custom (MODE
/// 1), on its own named transition (MODE 2), or unkeyed on
/// some keyframe (stock would pin that keyframe's stored
/// value). Inherit-only timelines are already stock-exact
/// and Bake leaves them alone.
function graph_curve_bake_affected(timeline)
{
	for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
	{
		var kf = timeline.keyframe_list[|k];
		for (var c = 0; c < 12; c++)
		{
			if (graph_curve_mode(kf, c) != 0 || !graph_curve_is_keyed(kf, c))
				return true
		}
	}
	return false
}

/// Clear every channel's graph data on one keyframe and
/// key it for all 12 channels, so stock builds read the
/// baked values with the linear transition Bake sets.
function graph_curve_bake_clear(kf)
{
	for (var c = 0; c < 12; c++)
	{
		var base = graph_curve_base(c);
		kf.value[base] = 0
		kf.value[base + 1] = 0
		kf.value[base + 2] = 0
		kf.value[base + 3] = 0
		kf.value[base + 4] = 0
		kf.value[graph_curve_keyed_vid(c)] = 1
		kf.value[graph_curve_transition_vid(c)] = ""
	}
	kf.value[e_value.TRANSITION] = "linear"
	kf.graph_split_restore = null
	return 0
}

/// Neighbour keyframe just outside a partial bake range:
/// only the side facing the range is made stock-linear.
/// The outside segment keeps its curve: prevkf keeps its
/// left handles, nextkf keeps mode/transition/right handles
/// and its stock TRANSITION (which governs nextkf onward).
function graph_curve_bake_clear_neighbour(kf, isprev)
{
	for (var c = 0; c < 12; c++)
	{
		var base = graph_curve_base(c);
		if (isprev)
		{
			kf.value[base] = 0
			kf.value[base + 1] = 0
			kf.value[base + 2] = 0
			kf.value[graph_curve_transition_vid(c)] = ""
		}
		else
		{
			kf.value[base + 3] = 0
			kf.value[base + 4] = 0
		}
		kf.value[graph_curve_keyed_vid(c)] = 1
	}
	if (isprev)
		kf.value[e_value.TRANSITION] = "linear"
	kf.graph_split_restore = null
	return 0
}

/// Bake one timeline: sample ALL 12 transform channels
/// (Position/Rotation/Scale/Bend X/Y/Z, never just the
/// selected channel or keyframes) on the Range/Step grid
/// plus every existing keyframe inside the range, BEFORE
/// changing anything, then write stock keyframes at those
/// frames with the sampled values and a linear transition.
/// Existing keyframes in range keep their other values
/// (only transform values are replaced, with the curve
/// values they already played); new keyframes carry every
/// other value interpolated at their frame. The immediate
/// neighbour keyframe each side of the range also gets its
/// transform values/keyed flags fixed and graph data
/// cleared, so the segments crossing the range edges play
/// the same in stock. Returns frames baked.
function graph_curve_bake_timeline(timeline, startframe, endframe, step)
{
	// Neighbours just outside the range first: the crossing
	// segments are sampled on the same step grid, not just
	// linearised, so a partial bake keeps their shape.
	var prevkf = null, nextkf = null;
	for (var k0 = 0; k0 < ds_list_size(timeline.keyframe_list); k0++)
	{
		var kf0 = timeline.keyframe_list[|k0];
		if (kf0.position < startframe)
			prevkf = kf0
		else if (kf0.position > endframe && nextkf = null)
			nextkf = kf0
	}
	var gridstart = (prevkf != null) ? prevkf.position : startframe;
	var gridend = (nextkf != null) ? nextkf.position : endframe;
	// Sample phase: ds_lists, no nested arrays (CppGen)
	var frames = ds_list_create();
	for (var f = gridstart; f <= gridend; f += step)
		ds_list_add(frames, f)
	if (ds_list_find_index(frames, startframe) < 0)
		ds_list_add(frames, startframe)
	if (ds_list_find_index(frames, endframe) < 0)
		ds_list_add(frames, endframe)
	for (var k = 0; k < ds_list_size(timeline.keyframe_list); k++)
	{
		var kpos = timeline.keyframe_list[|k].position;
		if (kpos >= startframe && kpos <= endframe && ds_list_find_index(frames, kpos) < 0)
			ds_list_add(frames, kpos)
	}
	ds_list_sort(frames, true)
	var samples = ds_list_create();
	for (var i = 0; i < ds_list_size(frames); i++)
	{
		var sample = ds_list_create();
		ds_list_add(sample, frames[|i])
		for (var v = 0; v < e_value.amount; v++)
			ds_list_add(sample, graph_curve_bake_value(timeline, v, frames[|i]))
		ds_list_add(samples, sample)
	}
	var prevvals = ds_list_create();
	var nextvals = ds_list_create();
	for (var c2 = 0; c2 < 12; c2++)
	{
		ds_list_add(prevvals, (prevkf != null) ? graph_curve_value_at(timeline, c2, prevkf.position) : 0)
		ds_list_add(nextvals, (nextkf != null) ? graph_curve_value_at(timeline, c2, nextkf.position) : 0)
	}

	// Apply phase
	for (var i2 = 0; i2 < ds_list_size(samples); i2++)
	{
		var sample2 = samples[|i2];
		var frame = sample2[|0];
		var kf = null;
		for (var k3 = 0; k3 < ds_list_size(timeline.keyframe_list); k3++)
		{
			if (timeline.keyframe_list[|k3].position = frame)
			{
				kf = timeline.keyframe_list[|k3]
				break
			}
		}
		if (kf = null)
		{
			// New stock keyframe carrying every value
			// interpolated at this frame
			kf = new_obj(obj_keyframe);
			kf.selected = false
			kf.edit = false
			kf.created = false
			kf.sound_play_index = null
			kf.graph_split_restore = null
			kf.position = frame
			kf.timeline = timeline
			kf.value = array_create(e_value.amount, null)
			for (var v2 = 0; v2 < e_value.amount; v2++)
				kf.value[v2] = sample2[|v2 + 1]
			kf.value[e_value.SOUND_OBJ] = null // a baked key must not replay the neighbour's sound
			ds_list_add(timeline.keyframe_list, kf)
		}
		else
		{
			// Existing keyframe: transform values only, its
			// other authored values stay exactly as they were
			for (var c3 = 0; c3 < 12; c3++)
			{
				var vid3 = graph_curve_vid(c3);
				kf.value[vid3] = sample2[|vid3 + 1]
			}
		}
		if (kf != prevkf && kf != nextkf)
			graph_curve_bake_clear(kf)
	}
	if (prevkf != null)
	{
		for (var c4 = 0; c4 < 12; c4++)
			prevkf.value[graph_curve_vid(c4)] = prevvals[|c4]
		graph_curve_bake_clear_neighbour(prevkf, true)
	}
	if (nextkf != null)
	{
		for (var c5 = 0; c5 < 12; c5++)
			nextkf.value[graph_curve_vid(c5)] = nextvals[|c5]
		graph_curve_bake_clear_neighbour(nextkf, false)
	}
	graph_curve_sort_keyframes(timeline)
	var baked = ds_list_size(samples);
	for (var i3 = 0; i3 < ds_list_size(samples); i3++)
		ds_list_destroy(samples[|i3])
	ds_list_destroy(samples)
	ds_list_destroy(frames)
	ds_list_destroy(prevvals)
	ds_list_destroy(nextvals)
	return baked
}

/// Bake Graph Curves: timelines whose animation uses
/// graph data (custom handles, per-channel transitions or
/// unkeyed channels) get ALL their Position/Rotation/Scale/
/// Bend channels baked to stock linear keyframes over the
/// Range every Step frames, so the project plays the same
/// in other Mine-imator builds, which ignore GRAPH_* data.
/// selectedonly (the dropdown toggle, on by default) limits
/// the bake to the selected timeline (tl_edit); off bakes
/// every affected timeline in the project.
/// There is no remove-curves option: baking itself replaces
/// the curves with keyframes (one undo entry brings them
/// back). Inherit-only timelines already play stock-exact
/// and are untouched. Returns timelines baked, 0 when
/// nothing needed baking, -1 when the range/step would
/// make more than 5000 frames per timeline.
function graph_curve_bake(startframe, endframe, step, selectedonly = false)
{
	startframe = max(0, round(startframe))
	endframe = max(startframe, round(endframe))
	if (app.timeline_length > 0)
		endframe = min(endframe, app.timeline_length)
	startframe = min(startframe, endframe)
	step = clamp(round(step), 1, 10000)
	if ((endframe - startframe) div step + 1 > 5000)
		return -1
	var targets = ds_list_create();
	if (selectedonly)
	{
		if (instance_exists(app.tl_edit) && ds_list_size(app.tl_edit.keyframe_list) > 0 && graph_curve_bake_affected(app.tl_edit))
			ds_list_add(targets, app.tl_edit)
	}
	else
	{
		for (var t = 0; t < ds_list_size(app.project_timeline_list); t++)
		{
			var tl = app.project_timeline_list[|t];
			if (instance_exists(tl) && ds_list_size(tl.keyframe_list) > 0 && graph_curve_bake_affected(tl))
				ds_list_add(targets, tl)
		}
	}
	if (ds_list_size(targets) = 0)
	{
		ds_list_destroy(targets)
		return 0
	}
	var beforesnaps = ds_list_create();
	for (var t2 = 0; t2 < ds_list_size(targets); t2++)
	{
		var entry = ds_list_create();
		ds_list_add(entry, save_id_get(targets[|t2]))
		ds_list_add(entry, graph_curve_snapshot(targets[|t2]))
		ds_list_add(beforesnaps, entry)
	}
	for (var t3 = 0; t3 < ds_list_size(targets); t3++)
		graph_curve_bake_timeline(targets[|t3], startframe, endframe, step)
	var aftersnaps = ds_list_create();
	for (var t4 = 0; t4 < ds_list_size(targets); t4++)
	{
		var entry2 = ds_list_create();
		ds_list_add(entry2, save_id_get(targets[|t4]))
		ds_list_add(entry2, graph_curve_snapshot(targets[|t4]))
		ds_list_add(aftersnaps, entry2)
	}
	var bakedcount = ds_list_size(targets);
	ds_list_destroy(targets)
	action_graph_bake(beforesnaps, aftersnaps)
	project_changed = true
	render_samples = -1
	tl_update_length()
	with (obj_timeline)
		tl_update_values()
	tl_update_matrix()
	app_update_tl_edit()
	return bakedcount
}
