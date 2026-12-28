/// tab_timeline_graph(x, y, w, h)
/// @desc v28: HCl-style graph editor (Brooks). Channels panel on the
/// left (selected timeline, Position/Rotation/Scale/Bend, X/Y/Z
/// coloured pink/green/blue with eye toggles), curves on the right
/// sampled through the stock ease() transitions, teal playhead,
/// normalize / fit / fullscreen icons top-right. Dragging a point
/// edits that keyframe's normal value, so the result is already
/// stock/Vexel-exportable -- no custom curve data is saved, and
/// Bake is only needed for constraint results, not graph edits.

function tab_timeline_graph(gx, gy, gw, gh)
{
	var chanw, plotx, ploty, plotw, ploth;
	chanw = timeline_graph_fullscreen ? 0 : min(ui_px(150), gw / 3) // fullscreen = expanded plot
	plotx = gx + chanw
	ploty = gy + ui_px(24)
	plotw = gw - chanw
	ploth = gh - ui_px(24)
	if (plotw < 40 || ploth < 40)
		return 0

	// Dark HCl-style background
	draw_box(gx, gy, gw, gh, false, c_level_bottom, 1)
	draw_box(plotx, ploty, plotw, ploth, false, c_black, .35)
	draw_divide_vertical(plotx, gy, gh)

	// Top-right icons: ? help, normalize, fit, fullscreen (icons, not text)
	var ix = gx + gw - ui_px(24);
	if (draw_button_icon("graphfullscreen", ix, gy, 24, 24, timeline_graph_fullscreen, icons.EXTERNAL, null, false, "v28graphfullscreentip"))
		timeline_graph_fullscreen = !timeline_graph_fullscreen
	ix -= ui_px(26)
	if (draw_button_icon("graphfit", ix, gy, 24, 24, false, icons.CHEVRON_UP, null, false, "v28graphfittip"))
	{
		timeline_graph_normalize = false
		timeline.hor_scroll.value = 0
		timeline.hor_scroll.value_goal = 0
		if (timeline_length > 0)
			timeline_zoom_goal = clamp(plotw / max(1, timeline_length), 0.25, 32)
	}
	ix -= ui_px(26)
	if (draw_button_icon("graphnormalize", ix, gy, 24, 24, timeline_graph_normalize, icons.BEND, null, false, "v28graphnormalizetip"))
		timeline_graph_normalize = !timeline_graph_normalize
	ix -= ui_px(26)
	draw_button_icon("graphhelp", ix, gy, 24, 24, false, icons.HELP_CIRCLE, null, false, "v28graphhelptip")

	var groups = [["v28graphposition", e_value.POS_X], ["v28graphrotation", e_value.ROT_X], ["v28graphscale", e_value.SCA_X], ["v28graphbend", e_value.BEND_ANGLE_X]];
	var axisnames = ["X", "Y", "Z"];
	var axiscolors = [make_color_rgb(244, 63, 94), make_color_rgb(34, 197, 94), make_color_rgb(59, 130, 246)];
	var tl = tl_edit;
	// Channels panel
	if (chanw > 0)
		draw_label(text_get("v28graphchannels"), gx + 8, gy + ui_px(16), fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
	if (tl = null || !instance_exists(tl))
	{
		draw_label(text_get("v28graphselect"), gx + 8, gy + ui_px(40), fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_value)
		return 0
	}
	if (chanw > 0)
	{
	draw_label(string_limit(tl.display_name, chanw - 16), gx + 8, gy + ui_px(36), fa_left, fa_middle, c_text_main, a_text_main, font_value)

	var cy = gy + ui_px(52);
	for (var g = 0; g < 4; g++)
	{
		draw_label(text_get(groups[g][0]), gx + 8, cy, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
		cy += ui_px(16)
		for (var a = 0; a < 3; a++)
		{
			var ci = g * 3 + a;
			draw_box(gx + 16, cy - 4, 8, 8, false, axiscolors[a], timeline_graph_channel[ci] ? 1 : .25)
			draw_label(axisnames[a], gx + 30, cy, fa_left, fa_middle, c_text_main, timeline_graph_channel[ci] ? a_text_main : a_text_tertiary, font_value)
			if (draw_button_icon("grapheye" + string(ci), gx + chanw - ui_px(24), cy - ui_px(8), 16, 16, !timeline_graph_channel[ci], timeline_graph_channel[ci] ? icons.VISIBLE_SMALL : icons.HIDDEN_SMALL, null, false))
				timeline_graph_channel[ci] = !timeline_graph_channel[ci]
			cy += ui_px(16)
		}
		cy += ui_px(4)
	}

	}

	// Value range over visible channels (normalize = per-channel range)
	var vmin = 0, vmax = 1, first = true;
	var chanmin = array_create(12, 0), chanmax = array_create(12, 1);
	for (var g2 = 0; g2 < 4; g2++)
		for (var a2 = 0; a2 < 3; a2++)
		{
			var ci2 = g2 * 3 + a2;
			if (!timeline_graph_channel[ci2])
				continue
			var vid = groups[g2][1] + a2;
			var lo = null, hi = null;
			for (var k = 0; k < ds_list_size(tl.keyframe_list); k++)
			{
				var v = tl.keyframe_list[|k].value[vid];
				if (!is_real(v))
					continue
				if (lo = null || v < lo) lo = v
				if (hi = null || v > hi) hi = v
			}
			if (lo = null) { lo = 0; hi = 1 }
			if (hi - lo < 0.001) { hi += 0.5; lo -= 0.5 }
			chanmin[ci2] = lo
			chanmax[ci2] = hi
			if (first || lo < vmin) vmin = lo
			if (first || hi > vmax) vmax = hi
			first = false
		}
	if (vmax - vmin < 0.001) { vmax += 0.5; vmin -= 0.5 }

	// Grid + frame ruler labels
	var framestep = (timeline_zoom < 3) ? 10 : 5;
	for (var fr = 0; fr * timeline_zoom - timeline.hor_scroll.value < plotw; fr += framestep)
	{
		var fx = plotx + fr * timeline_zoom - timeline.hor_scroll.value;
		if (fx < plotx)
			continue
		draw_line_ext(fx, ploty, fx, ploty + ploth, c_border, .35)
		draw_label(string(fr), fx + 2, gy + ui_px(12), fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_caption)
	}
	for (var gyi = 1; gyi < 4; gyi++)
		draw_line_ext(plotx, ploty + ploth * gyi / 4, plotx + plotw, ploty + ploth * gyi / 4, c_border, .35)
	if (!timeline_graph_normalize)
	{
		draw_label(string(round(vmax * 100) / 100), plotx + 4, ploty + 8, fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_caption)
		draw_label(string(round(vmin * 100) / 100), plotx + 4, ploty + ploth - 8, fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_caption)
	}

	// Curves: sample each keyframe segment through stock ease()
	var dragkf = null, dragvid = null, dragci = -1;
	for (var g3 = 0; g3 < 4; g3++)
		for (var a3 = 0; a3 < 3; a3++)
		{
			var ci3 = g3 * 3 + a3;
			if (!timeline_graph_channel[ci3])
				continue
			var vid3 = groups[g3][1] + a3;
			var lo3 = timeline_graph_normalize ? chanmin[ci3] : vmin;
			var hi3 = timeline_graph_normalize ? chanmax[ci3] : vmax;
			var prevx = null, prevy = null;
			for (var k3 = 0; k3 < ds_list_size(tl.keyframe_list); k3++)
			{
				var kf = tl.keyframe_list[|k3];
				var v3 = kf.value[vid3];
				if (!is_real(v3))
					continue
				var px = plotx + kf.position * timeline_zoom - timeline.hor_scroll.value;
				var py = ploty + ploth - (v3 - lo3) / (hi3 - lo3) * ploth;
				if (prevx != null)
				{
					// Segment curve from previous keyframe using its transition
					var pkf = tl.keyframe_list[|k3 - 1];
					var pv = pkf.value[vid3];
					var trans = pkf.value[e_value.TRANSITION]; if (!is_string(trans)) trans = "linear"
					var steps = max(2, min(32, floor(abs(px - prevx) / 4)));
					var sx = prevx, sy = prevy;
					for (var s = 1; s <= steps; s++)
					{
						var t = s / steps;
						var e = (trans = "bezier" && is_real(pkf.value[e_value.EASE_IN_X]) && is_real(pkf.value[e_value.EASE_IN_Y]) && is_real(pkf.value[e_value.EASE_OUT_X]) && is_real(pkf.value[e_value.EASE_OUT_Y])) ? ease_bezier_curve([0, 0], [pkf.value[e_value.EASE_IN_X], pkf.value[e_value.EASE_IN_Y]], [pkf.value[e_value.EASE_OUT_X], pkf.value[e_value.EASE_OUT_Y]], [1, 1], t) : ease(trans, t);
						var cv = pv + (v3 - pv) * e;
						var cx2 = prevx + (px - prevx) * t;
						var cy2 = ploty + ploth - (cv - lo3) / (hi3 - lo3) * ploth;
						if (cx2 >= plotx - 32 && sx <= plotx + plotw + 32)
							draw_line_ext(sx, sy, cx2, cy2, axiscolors[a3], 1)
						sx = cx2; sy = cy2
					}
				}
				// Point (draggable)
				if (px >= plotx - 8 && px <= plotx + plotw + 8)
				{
					draw_box(px - 3, py - 3, 6, 6, false, kf.selected ? c_accent : axiscolors[a3], 1)
					if (app_mouse_box(px - 6, py - 6, 12, 12, "place") && mouse_left_pressed && timeline_graph_drag_kf = null)
					{
						dragkf = kf; dragvid = vid3; dragci = ci3
					}
				}
				prevx = px; prevy = py
			}
		}

	// Drag point: writes the normal keyframe value (exportable)
	if (dragkf != null)
	{
		timeline_graph_drag_kf = dragkf
		timeline_graph_drag_vid = dragvid
		timeline_graph_drag_ci = dragci
		action_tl_keyframe_select_single(tl, dragkf)
	}
	if (timeline_graph_drag_kf != null)
	{
		mouse_cursor = cr_size_ns
		if (mouse_left && instance_exists(timeline_graph_drag_kf))
		{
			var dlo = timeline_graph_normalize ? chanmin[timeline_graph_drag_ci] : vmin;
			var dhi = timeline_graph_normalize ? chanmax[timeline_graph_drag_ci] : vmax;
			var nv = dlo + (ploty + ploth - mouse_y) / ploth * (dhi - dlo);
			timeline_graph_drag_kf.value[timeline_graph_drag_vid] = nv
			project_changed = true
			render_samples = -1
			with (tl)
				tl_update_values()
		}
		else
			timeline_graph_drag_kf = null
	}

	// Playhead + click ruler area to move marker
	var mx = plotx + timeline_marker * timeline_zoom - timeline.hor_scroll.value;
	if (mx >= plotx && mx <= plotx + plotw)
		draw_box(mx, ploty, 2, ploth, false, c_accent, 1)
	if (app_mouse_box(plotx, gy, plotw - ui_px(110), ui_px(24), "place") && mouse_left_pressed)
	{
		timeline_marker = max(0, round((mouse_x - plotx + timeline.hor_scroll.value) / timeline_zoom))
		action_tl_play_jump()
	}
	return 0
}
