/// tab_timeline_graph(x, y, w, h)
/// @desc v28: HCl-style graph editor (Brooks). Channels panel on the
/// left (selected timeline, Position/Rotation/Scale/Bend, X/Y/Z
/// coloured pink/green/blue with eye toggles), curves on the right
/// sampled through the stock ease() transitions, teal playhead,
/// normalize / fit / fullscreen icons top-right. Dragging a point
/// edits that keyframe's normal value, so the result is already
/// stock/Vexel-exportable -- no custom curve data is saved, and
/// Bake is only needed for constraint results, not graph edits.
/// v31: Blender-style bezier handles on the selected keyframe's
/// outgoing segment (and on every bezier segment). Handles write
/// the stock TRANSITION="bezier" + EASE_IN/OUT_X/Y values, which
/// stock Mine-imator/Vexel already save and read -- exportable
/// as-is, no Bake needed. Ease is per-keyframe in stock format,
/// so a handle dragged in any channel shapes all channels of
/// that segment. Dragging a ghost handle on a non-bezier segment
/// converts it to bezier seeded linear-equivalent (1/3, 2/3).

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
		timeline_graph_pan_v = 0
		timeline_graph_chan_scroll = 0
		timeline_graph_chan_scroll_goal = 0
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
	var chancontent = gh; // channels content height (fullscreen: no panel)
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

	// v31: each transform is a dropdown (Position/Rotation/Scale/
	// Bend); panel scrolls (wheel over panel) when rows overflow.
	chancontent = ui_px(52);
	for (var gg = 0; gg < 4; gg++)
		chancontent += ui_px(20) + (timeline_graph_group_open[gg] ? ui_px(48) : 0)
	timeline_graph_chan_scroll = clamp(timeline_graph_chan_scroll, 0, max(0, chancontent - gh))
	var cy = gy + ui_px(52) - timeline_graph_chan_scroll;
	for (var g = 0; g < 4; g++)
	{
		if (cy > gy + ui_px(40) && cy < gy + gh)
		{
			if (draw_button_icon("graphgroup" + string(g), gx + 2, cy - ui_px(8), 16, 16, false, timeline_graph_group_open[g] ? icons.CHEVRON_DOWN_TINY : icons.CHEVRON_RIGHT_TINY, null, false))
				timeline_graph_group_open[g] = !timeline_graph_group_open[g]
			draw_label(text_get(groups[g][0]), gx + 22, cy, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
			if (app_mouse_box(gx + 20, cy - ui_px(8), chanw - 24, ui_px(16), "place") && mouse_left_pressed)
				timeline_graph_group_open[g] = !timeline_graph_group_open[g]
		}
		cy += ui_px(16)
		if (timeline_graph_group_open[g])
		{
			for (var a = 0; a < 3; a++)
			{
				var ci = g * 3 + a;
				if (cy > gy + ui_px(40) && cy < gy + gh)
				{
					draw_box(gx + 24, cy - 4, 8, 8, false, axiscolors[a], timeline_graph_channel[ci] ? 1 : .25)
					draw_label(axisnames[a], gx + 38, cy, fa_left, fa_middle, c_text_main, timeline_graph_channel[ci] ? a_text_main : a_text_tertiary, font_value)
					if (draw_button_icon("grapheye" + string(ci), gx + chanw - ui_px(24), cy - ui_px(8), 16, 16, !timeline_graph_channel[ci], timeline_graph_channel[ci] ? icons.VISIBLE_SMALL : icons.HIDDEN_SMALL, null, false))
						timeline_graph_channel[ci] = !timeline_graph_channel[ci]
				}
				cy += ui_px(16)
			}
		}
		cy += ui_px(4)
	}
	// Channels scrollbar thumb when overflowing
	if (chancontent > gh)
	{
		var thumbh = max(16, gh * gh / chancontent);
		var thumby = gy + (gh - thumbh) * timeline_graph_chan_scroll / max(1, chancontent - gh);
		draw_box(gx + chanw - 5, thumby, 3, thumbh, false, c_accent, .7)
		// Drag/click the channels scrollbar strip to scrub the list
		if (mouse_left && app_mouse_box(gx + chanw - ui_px(12), gy, ui_px(12), gh, "place"))
		{
			timeline_graph_chan_scroll = clamp((mouse_y - gy - thumbh / 2) / max(1, gh - thumbh) * (chancontent - gh), 0, chancontent - gh)
			timeline_graph_chan_scroll_goal = timeline_graph_chan_scroll
		}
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

	// v32 navigation = timeline navigation (Brooks): graph mode
	// returns before tab_timeline's own nav, so mirror it exactly.
	// Middle-drag anywhere in the graph body (channels, ruler or
	// plot) enters the same "timelinedrag" busy state: hor_scroll
	// follows mouse_dx 1:1, vertical follows mouse_dy (values on
	// the plot, channel list over the channels panel), snap on
	// release. Wheel: plain = vertical (values / channel list),
	// Shift = horizontal frames, Ctrl = zoom at cursor -- same
	// scroll-goal smoothing and zoom formula/clamp as timeline.
	var vrange = vmax - vmin;
	var graphmouseon = app_mouse_box(gx, gy, gw, gh, "place") && !popup_mouseon && !toast_mouseon && !context_menu_mouseon;
	var mouseinchannels = (chanw > 0 && mouse_x < plotx && graphmouseon);
	if (mouse_wheel != 0 && graphmouseon && window_busy = "")
	{
		if (keyboard_check(vk_control))
		{
			// Identical to tab_timeline zoom (anchor = plot left,
			// goal only so micro-animation smoothing applies)
			var gm = (mouse_wheel = 1 ? .5 : 2);
			timeline_zoom_goal = clamp(timeline_zoom_goal * gm, 0.25, 32)
			if (timeline_zoom_goal > 1)
				timeline_zoom_goal = round(timeline_zoom_goal)
			timeline.hor_scroll.value_goal = min(
				max((timeline_length * timeline_zoom_goal), (timeline_marker * timeline_zoom_goal)),
				round(timeline.hor_scroll.value + ((mouse_x - plotx + timeline.hor_scroll.value) / timeline_zoom - (mouse_x - plotx + timeline.hor_scroll.value) / timeline_zoom_goal) * timeline_zoom_goal))
		}
		else if (keyboard_check(vk_shift))
		{
			// Same step as scrollbar wheel (snap 0 -> 120)
			if (timeline.hor_scroll.snap_value = 0)
				timeline.hor_scroll.value_goal += mouse_wheel * 120
			else
				timeline.hor_scroll.value_goal += (mouse_wheel * timeline.hor_scroll.snap_value) * 4
		}
		else if (mouseinchannels)
			timeline_graph_chan_scroll_goal = clamp(timeline_graph_chan_scroll_goal + mouse_wheel * ui_px(48), 0, 100000)
		else
			timeline_graph_pan_v += mouse_wheel * vrange * 0.1
	}
	// Smooth channel-list scrolling toward its goal
	timeline_graph_chan_scroll_goal = clamp(timeline_graph_chan_scroll_goal, 0, max(0, chancontent - gh))
	timeline_graph_chan_scroll += (timeline_graph_chan_scroll_goal - timeline_graph_chan_scroll) * 0.35
	if (abs(timeline_graph_chan_scroll_goal - timeline_graph_chan_scroll) < 0.5)
		timeline_graph_chan_scroll = timeline_graph_chan_scroll_goal
	if (window_busy = "" && mouse_middle_pressed && graphmouseon)
	{
		window_focus = "timeline"
		window_busy = "timelinedrag"
		timeline_graph_panning = true
		timeline_graph_pan_channels = mouseinchannels
	}
	if (timeline_graph_panning && window_busy = "timelinedrag")
	{
		mouse_cursor = cr_size_all
		if (mouse_middle)
		{
			timeline.hor_scroll.value = max(0, timeline.hor_scroll.value - mouse_dx)
			if (timeline_graph_pan_channels)
			{
				timeline_graph_chan_scroll = clamp(timeline_graph_chan_scroll - mouse_dy, 0, max(0, chancontent - gh))
				timeline_graph_chan_scroll_goal = timeline_graph_chan_scroll
			}
			else
				timeline_graph_pan_v += mouse_dy / max(1, ploth) * vrange
		}
		else
		{
			timeline.hor_scroll.value = snap(timeline.hor_scroll.value, timeline.hor_scroll.snap_value)
			window_busy = ""
			timeline_graph_panning = false
		}
		timeline.hor_scroll.value_goal = timeline.hor_scroll.value
	}
	// Apply vertical pan to every channel range (drag maths below
	// uses the same ranges, so points/handles stay exact)
	vmin += timeline_graph_pan_v
	vmax += timeline_graph_pan_v
	for (var pci = 0; pci < 12; pci++)
	{
		chanmin[pci] += timeline_graph_pan_v
		chanmax[pci] += timeline_graph_pan_v
	}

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
	var handlekf = null, handlewhich = -1, handlevid = null, handleci = -1, handlex0 = 0, handlex1 = 1, handlev0 = 0, handlev1 = 1;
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
				// v31 bezier handles: selected keyframe's outgoing
				// segment, plus any segment already bezier. Ghost
				// handles (non-bezier) seed linear-equivalent.
				if (prevx != null && (pkf.selected || trans = "bezier"))
				{
					var eix = (trans = "bezier" && is_real(pkf.value[e_value.EASE_IN_X])) ? pkf.value[e_value.EASE_IN_X] : 1 / 3;
					var eiy = (trans = "bezier" && is_real(pkf.value[e_value.EASE_IN_Y])) ? pkf.value[e_value.EASE_IN_Y] : 1 / 3;
					var eox = (trans = "bezier" && is_real(pkf.value[e_value.EASE_OUT_X])) ? pkf.value[e_value.EASE_OUT_X] : 2 / 3;
					var eoy = (trans = "bezier" && is_real(pkf.value[e_value.EASE_OUT_Y])) ? pkf.value[e_value.EASE_OUT_Y] : 2 / 3;
					var h1x = prevx + (px - prevx) * eix;
					var h1y = ploty + ploth - ((pv + (v3 - pv) * eiy) - lo3) / (hi3 - lo3) * ploth;
					var h2x = prevx + (px - prevx) * eox;
					var h2y = ploty + ploth - ((pv + (v3 - pv) * eoy) - lo3) / (hi3 - lo3) * ploth;
					draw_line_ext(prevx, prevy, h1x, h1y, axiscolors[a3], .55)
					draw_line_ext(px, py, h2x, h2y, axiscolors[a3], .55)
					draw_box(h1x - 3, h1y - 3, 6, 6, false, c_white, trans = "bezier" ? 1 : .6)
					draw_box(h2x - 3, h2y - 3, 6, 6, false, c_white, trans = "bezier" ? 1 : .6)
					if (mouse_left_pressed && timeline_graph_handle_kf = null && timeline_graph_drag_kf = null && handlekf = null)
					{
						if (app_mouse_box(h1x - 6, h1y - 6, 12, 12, "place"))
						{
							handlekf = pkf; handlewhich = 0; handlevid = vid3; handleci = ci3
							handlex0 = pkf.position; handlex1 = kf.position; handlev0 = pv; handlev1 = v3
						}
						else if (app_mouse_box(h2x - 6, h2y - 6, 12, 12, "place"))
						{
							handlekf = pkf; handlewhich = 1; handlevid = vid3; handleci = ci3
							handlex0 = pkf.position; handlex1 = kf.position; handlev0 = pv; handlev1 = v3
						}
					}
				}
				}
				// Point (draggable)
				if (px >= plotx - 8 && px <= plotx + plotw + 8)
				{
					draw_box(px - 3, py - 3, 6, 6, false, kf.selected ? c_accent : axiscolors[a3], 1)
					if (app_mouse_box(px - 6, py - 6, 12, 12, "place") && mouse_left_pressed && timeline_graph_drag_kf = null && handlekf = null && timeline_graph_handle_kf = null)
					{
						dragkf = kf; dragvid = vid3; dragci = ci3
					}
				}
				prevx = px; prevy = py
			}
		}

	// Drag handle: writes stock bezier ease values (exportable,
	// no Bake). Converts a non-bezier segment on first grab.
	if (handlekf != null)
	{
		timeline_graph_handle_kf = handlekf
		timeline_graph_handle_which = handlewhich
		timeline_graph_handle_vid = handlevid
		timeline_graph_handle_ci = handleci
		timeline_graph_handle_x0 = handlex0
		timeline_graph_handle_x1 = handlex1
		timeline_graph_handle_v0 = handlev0
		timeline_graph_handle_v1 = handlev1
		action_tl_keyframe_select_single(tl, handlekf)
		if (handlekf.value[e_value.TRANSITION] != "bezier")
		{
			handlekf.value[e_value.TRANSITION] = "bezier"
			handlekf.value[e_value.EASE_IN_X] = 1 / 3
			handlekf.value[e_value.EASE_IN_Y] = 1 / 3
			handlekf.value[e_value.EASE_OUT_X] = 2 / 3
			handlekf.value[e_value.EASE_OUT_Y] = 2 / 3
		}
	}
	if (timeline_graph_handle_kf != null)
	{
		mouse_cursor = cr_handpoint
		if (mouse_left && instance_exists(timeline_graph_handle_kf))
		{
			var hlo = timeline_graph_normalize ? chanmin[timeline_graph_handle_ci] : vmin;
			var hhi = timeline_graph_normalize ? chanmax[timeline_graph_handle_ci] : vmax;
			var hframe = (mouse_x - plotx + timeline.hor_scroll.value) / max(0.001, timeline_zoom);
			var hex = clamp((hframe - timeline_graph_handle_x0) / max(0.001, timeline_graph_handle_x1 - timeline_graph_handle_x0), 0, 1);
			var hmval = hlo + (ploty + ploth - mouse_y) / ploth * (hhi - hlo);
			var hdv = timeline_graph_handle_v1 - timeline_graph_handle_v0;
			if (timeline_graph_handle_which = 0)
			{
				timeline_graph_handle_kf.value[e_value.EASE_IN_X] = hex
				if (abs(hdv) > 0.0001)
					timeline_graph_handle_kf.value[e_value.EASE_IN_Y] = clamp((hmval - timeline_graph_handle_v0) / hdv, -3, 4)
			}
			else
			{
				timeline_graph_handle_kf.value[e_value.EASE_OUT_X] = hex
				if (abs(hdv) > 0.0001)
					timeline_graph_handle_kf.value[e_value.EASE_OUT_Y] = clamp((hmval - timeline_graph_handle_v0) / hdv, -3, 4)
			}
			project_changed = true
			render_samples = -1
			with (tl)
				tl_update_values()
		}
		else
			timeline_graph_handle_kf = null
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
