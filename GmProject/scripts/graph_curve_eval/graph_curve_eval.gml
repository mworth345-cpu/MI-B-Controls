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

function graph_curve_is_custom(kf, channel)
{
	if (kf = null || channel < 0)
		return false
	return kf.value[graph_curve_base(channel)] = 1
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
	var trans = kf0.value[e_value.TRANSITION];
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
	var h = graph_curve_handles(kf0, kf1, vid);
	var p1x = x0 + h[0], p1y = v0 + h[1];
	var p2x = x1 + h[2], p2y = v1 + h[3];
	var targetx = x0 + t * len;
	// Bisection on the cubic x(u); handle dx clamps keep x(u)
	// monotonic, so this always converges.
	var lo = 0, hi = 1, u = t;
	for (var i = 0; i < 24; i++)
	{
		u = (lo + hi) / 2
		var w = 1 - u;
		var cx = w * w * w * x0 + 3 * w * w * u * p1x + 3 * w * u * u * p2x + u * u * u * x1;
		if (cx < targetx)
			lo = u
		else
			hi = u
	}
	var w2 = 1 - u;
	return w2 * w2 * w2 * v0 + 3 * w2 * w2 * u * p1y + 3 * w2 * u * u * p2y + u * u * u * v1
}
