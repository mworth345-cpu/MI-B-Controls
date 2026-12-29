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
function graph_draw_line_clipped(x1, y1, x2, y2, rx, ry, rw, rh, color, alpha)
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
	draw_line_ext(x1 + dx * t0, y1 + dy * t0, x1 + dx * t1, y1 + dy * t1, color, alpha)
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
			if (ds_map_exists(app.timeline_graph_channel_selected, key) && app.timeline_graph_channel_selected[?key])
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
			if (!graph_curve_is_keyed(kf, channels[i]))
				continue
			var keyedvid = graph_curve_keyed_vid(channels[i]);
			oldvalues[array_length(oldvalues)] = [k, keyedvid, kf.value[keyedvid]]
			kf.value[keyedvid] = 0
		}
	}
	return oldvalues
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
			if (h != null)
			{
				snapk[array_length(snapk)] = k
				snapv[array_length(snapv)] = base + 1
				snapk[array_length(snapk)] = k
				snapv[array_length(snapv)] = base + 2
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
function graph_curve_split(kf0, kfnew, kf1)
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
	var x0 = kf0.position, x1 = kf1.position;
	var len = x1 - x0;
	if (len <= 0 || kfnew.position <= x0 || kfnew.position >= x1)
		return 0
	for (var channel = 0; channel < 12; channel++)
	{
		if (graph_curve_mode(kf0, channel) = 2)
		{
			// Per-channel named transition: both halves keep it
			kfnew.value[graph_curve_base(channel)] = 2
			kfnew.value[graph_curve_transition_vid(channel)] = kf0.value[graph_curve_transition_vid(channel)]
			continue
		}
		if (!graph_curve_is_custom(kf0, channel))
			continue
		var vid = graph_curve_vid(channel);
		var base = graph_curve_base(channel);
		var v0 = kf0.value[vid], v1 = kf1.value[vid];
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
		kfnew.graph_split_restore = [kf0, kf1, entries]
	return 0
}

/// Removing a keyframe that split a curve restores the
/// neighbours' original handles, but only while they are
/// still its immediate neighbours and their handles still
/// hold the split-written values; any handle edit since the
/// insert wins and nothing is restored.
function graph_curve_split_restore(kf)
{
	if (!is_array(kf.graph_split_restore))
		return 0
	var data = kf.graph_split_restore;
	var kf0 = data[0], kf1 = data[1], entries = data[2];
	if (!instance_exists(kf0) || !instance_exists(kf1) || !instance_exists(kf.timeline))
		return 0
	var list = kf.timeline.keyframe_list;
	var index = ds_list_find_index(list, kf);
	if (index <= 0 || index >= ds_list_size(list) - 1)
		return 0
	if (list[|index - 1] != kf0 || list[|index + 1] != kf1)
		return 0
	for (var i = 0; i < array_length(entries); i++)
	{
		var entry = entries[i];
		if (!is_real(entry[0].value[entry[1]]) || abs(entry[0].value[entry[1]] - entry[3]) > 0.000001)
			return 0
	}
	for (var i = 0; i < array_length(entries); i++)
		entries[i][0].value[entries[i][1]] = entries[i][2]
	return 0
}
