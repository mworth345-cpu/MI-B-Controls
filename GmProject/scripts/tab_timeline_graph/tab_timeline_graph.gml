/// tab_timeline_graph(x, y, w, h)
/// @desc Graph editor (fresh build on stock Mine-imator 2.0.2).
/// Blender/HCl-style: channel tree on the left lists every object;
/// each object expands to Position/Rotation/Scale/Bend dropdowns,
/// each category expands to X/Y/Z channels, and every object,
/// category and channel row has a hide (eye) toggle on its right.
/// Every channel is an independent graph: with Normalize on (the
/// default) each channel fits its own value range to the plot
/// height, so a small rotation curve is not flattened by a large
/// position curve. Curves sample the stock ease() transitions and
/// dragging a point writes the normal keyframe value; dragging a
/// bezier handle writes the stock TRANSITION="bezier" +
/// EASE_IN/OUT_X/Y values. No custom curve data is saved, so
/// edits open in stock Mine-imator/Vexel as-is.
///
/// Performance (the earlier in-fork graph was scrapped as laggy):
/// only expanded + visible channels are ranged or drawn, only
/// segments intersecting the visible frame window are sampled,
/// sample count is capped by segment pixel width, handles are
/// drawn only for the selected keyframe's outgoing segment and
/// segments already set to bezier, and channel-tree rows outside
/// the panel are not drawn. Nothing is sampled while the graph
/// is hidden (tab_timeline returns to the normal body).

function tab_timeline_graph(gx, gy, gw, gh)
{
	var chanw, plotx, ploty, plotw, ploth;
	chanw = timeline_graph_fullscreen ? 0 : min(220, floor(gw / 3))
	plotx = gx + chanw
	ploty = gy + 24
	plotw = gw - chanw
	ploth = gh - 24
	if (plotw < 40 || ploth < 40)
		return 0

	content_mouseon = app_mouse_box(gx, gy, gw, gh, "place") && !popup_mouseon && !toast_mouseon && !context_menu_mouseon

	// Background
	draw_box(gx, gy, gw, gh, false, c_level_bottom, 1)
	draw_box(plotx, ploty, plotw, ploth, false, c_black, .35)
	if (chanw > 0)
		draw_divide_vertical(plotx, gy, gh)

	// Top-right icons: help, normalize, fit, expand plot
	var ix = gx + gw - 24;
	if (draw_button_icon("timelinegraphfullscreen", ix, gy, 24, 24, timeline_graph_fullscreen, icons.EXTERNAL, null, false, "timelinegraphfullscreentip"))
		timeline_graph_fullscreen = !timeline_graph_fullscreen
	ix -= 26
	if (draw_button_icon("timelinegraphfit", ix, gy, 24, 24, false, icons.CHEVRON_UP, null, false, "timelinegraphfittip"))
	{
		timeline_graph_pan_v = 0
		timeline_graph_chan_scroll = 0
		timeline_graph_chan_scroll_goal = 0
		timeline.hor_scroll.value = 0
		timeline.hor_scroll.value_goal = 0
		if (timeline_length > 0)
			timeline_zoom_goal = clamp(plotw / max(1, timeline_length), 0.25, 32)
	}
	ix -= 26
	if (draw_button_icon("timelinegraphnormalize", ix, gy, 24, 24, timeline_graph_normalize, icons.BEND, null, false, "timelinegraphnormalizetip"))
		timeline_graph_normalize = !timeline_graph_normalize
	ix -= 26
	draw_button_icon("timelinegraphhelp", ix, gy, 24, 24, false, icons.HELP_CIRCLE, null, false, "timelinegraphhelptip")

	var groupkeys = ["timelinegraphposition", "timelinegraphrotation", "timelinegraphscale", "timelinegraphbend"];
	var groupbase = [e_value.POS_X, e_value.ROT_X, e_value.SCA_X, e_value.BEND_ANGLE_X];
	var axisnames = ["X", "Y", "Z"];
	var axiscolors = [make_color_rgb(244, 63, 94), make_color_rgb(34, 197, 94), make_color_rgb(59, 130, 246)];

	// Build channel-tree rows + visible channel list.
	// Row: [kind, tl, group, axis]  kind 0=object 1=category 2=channel
	// Channel: [tl, group, axis, vid]
	var rows = [];
	var channels = [];
	for (var t = 0; t < ds_list_size(tree_visible_list); t++)
	{
		var otl = tree_visible_list[|t];
		if (!instance_exists(otl))
			continue
		var okey = string(otl);
		var oopen = ds_map_exists(timeline_graph_object_open, okey) ? timeline_graph_object_open[?okey] : (otl.selected || otl = tl_edit);
		var ovis = ds_map_exists(timeline_graph_object_visible, okey) ? timeline_graph_object_visible[?okey] : true;
		rows[array_length(rows)] = [0, otl, -1, -1]
		if (!oopen)
			continue
		for (var g = 0; g < 4; g++)
		{
			var gkey = okey + ":" + string(g);
			var gopen = ds_map_exists(timeline_graph_group_open, gkey) ? timeline_graph_group_open[?gkey] : true;
			var gvis = ds_map_exists(timeline_graph_group_visible, gkey) ? timeline_graph_group_visible[?gkey] : true;
			rows[array_length(rows)] = [1, otl, g, -1]
			if (!gopen)
				continue
			for (var a = 0; a < 3; a++)
			{
				var ckey = gkey + ":" + string(a);
				var cvis = ds_map_exists(timeline_graph_channel_visible, ckey) ? timeline_graph_channel_visible[?ckey] : true;
				rows[array_length(rows)] = [2, otl, g, a]
				if (ovis && gvis && cvis)
					channels[array_length(channels)] = [otl, g, a, groupbase[g] + a]
			}
		}
	}

	// Channels panel (rows culled to the panel, wheel/middle-drag scroll)
	var rowh = 18;
	var chancontent = 28 + array_length(rows) * rowh;
	if (chanw > 0)
	{
		draw_label(text_get("timelinegraphchannels"), gx + 8, gy + 14, fa_left, fa_middle, c_text_secondary, a_text_secondary, font_label)
		if (array_length(rows) = 0)
			draw_label(text_get("timelinegraphselect"), gx + 8, gy + 40, fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_value)
		timeline_graph_chan_scroll = clamp(timeline_graph_chan_scroll, 0, max(0, chancontent - gh))
		for (var r = 0; r < array_length(rows); r++)
		{
			var ry = gy + 28 + r * rowh - timeline_graph_chan_scroll;
			if (ry + rowh < gy + 24 || ry > gy + gh)
				continue
			var row = rows[r];
			var rtl = row[1];
			var indentx = gx + 4 + (row[0] = 0 ? min(rtl.indent_level, 4) * 10 : (row[0] = 1 ? 18 : 36));
			var rkey = string(rtl) + (row[0] > 0 ? ":" + string(row[2]) : "") + (row[0] > 1 ? ":" + string(row[3]) : "");
			var ropen = true, rvis = true;
			if (row[0] = 0)
			{
				ropen = ds_map_exists(timeline_graph_object_open, rkey) ? timeline_graph_object_open[?rkey] : (rtl.selected || rtl = tl_edit)
				rvis = ds_map_exists(timeline_graph_object_visible, rkey) ? timeline_graph_object_visible[?rkey] : true
			}
			else if (row[0] = 1)
			{
				ropen = ds_map_exists(timeline_graph_group_open, rkey) ? timeline_graph_group_open[?rkey] : true
				rvis = ds_map_exists(timeline_graph_group_visible, rkey) ? timeline_graph_group_visible[?rkey] : true
			}
			else
				rvis = ds_map_exists(timeline_graph_channel_visible, rkey) ? timeline_graph_channel_visible[?rkey] : true

			if (row[0] = 0 && rtl.selected)
				draw_box(gx, ry, chanw, rowh, false, c_accent_overlay, a_accent_overlay)

			// Dropdown chevron (object/category rows)
			if (row[0] < 2)
			{
				if (draw_button_icon("timelinegraphrow" + rkey, indentx, ry + 1, 16, 16, false, ropen ? icons.CHEVRON_DOWN_TINY : icons.CHEVRON_RIGHT_TINY, null, false))
				{
					if (row[0] = 0)
						timeline_graph_object_open[?rkey] = !ropen
					else
						timeline_graph_group_open[?rkey] = !ropen
				}
			}
			else
				draw_box(indentx + 4, ry + 5, 8, 8, false, axiscolors[row[3]], rvis ? 1 : .25)

			// Label (click: toggle dropdown, object rows also select)
			var labelx = indentx + 18;
			var label = (row[0] = 0) ? rtl.display_name : ((row[0] = 1) ? text_get(groupkeys[row[2]]) : axisnames[row[3]]);
			draw_set_font(font_value)
			draw_label(string_limit(label, max(20, gx + chanw - 28 - labelx)), labelx, ry + rowh / 2, fa_left, fa_middle, rvis ? c_text_main : c_text_tertiary, rvis ? a_text_main : a_text_tertiary, font_value)
			if (content_mouseon && mouse_left_pressed && app_mouse_box(labelx, ry, max(10, gx + chanw - 28 - labelx), rowh, "place"))
			{
				if (row[0] = 0)
				{
					timeline_graph_object_open[?rkey] = !ropen
					action_tl_select_single(rtl)
				}
				else if (row[0] = 1)
					timeline_graph_group_open[?rkey] = !ropen
			}

			// Hide (eye) on the right side of every row
			if (draw_button_icon("timelinegrapheye" + rkey, gx + chanw - 24, ry + 1, 16, 16, !rvis, rvis ? icons.VISIBLE_SMALL : icons.HIDDEN_SMALL, null, false))
			{
				if (row[0] = 0)
					timeline_graph_object_visible[?rkey] = !rvis
				else if (row[0] = 1)
					timeline_graph_group_visible[?rkey] = !rvis
				else
					timeline_graph_channel_visible[?rkey] = !rvis
			}
		}
		if (chancontent > gh)
		{
			var thumbh = max(16, gh * gh / chancontent);
			var thumby = gy + (gh - thumbh) * timeline_graph_chan_scroll / max(1, chancontent - gh);
			draw_box(gx + chanw - 5, thumby, 3, thumbh, false, c_accent, .7)
		}
	}

	// Per-channel independent ranges (visible channels only)
	var chanlo = array_create(array_length(channels), 0);
	var chanhi = array_create(array_length(channels), 1);
	var vmin = 0, vmax = 1, vfirst = true;
	for (var ci = 0; ci < array_length(channels); ci++)
	{
		var ctl = channels[ci][0];
		var cvid = channels[ci][3];
		var lo = null, hi = null;
		for (var k = 0; k < ds_list_size(ctl.keyframe_list); k++)
		{
			var v = ctl.keyframe_list[|k].value[cvid];
			if (!is_real(v))
				continue
			if (lo = null || v < lo) lo = v
			if (hi = null || v > hi) hi = v
		}
		if (lo = null) { lo = 0; hi = 1 }
		var pad = max(0.05, (hi - lo) * 0.1);
		lo -= pad; hi += pad
		chanlo[ci] = lo
		chanhi[ci] = hi
		if (vfirst || lo < vmin) vmin = lo
		if (vfirst || hi > vmax) vmax = hi
		vfirst = false
	}
	if (vmax - vmin < 0.001) { vmax += 0.5; vmin -= 0.5 }

	// Navigation mirrors the timeline: Ctrl+wheel zoom at cursor,
	// Shift+wheel horizontal, plain wheel vertical (channel list
	// over the panel, value pan over the plot), middle-drag pan.
	var graphmouseon = content_mouseon;
	var mouseinchannels = (chanw > 0 && mouse_x < plotx && graphmouseon);
	if (mouse_wheel != 0 && graphmouseon && window_busy = "")
	{
		if (keyboard_check(vk_control))
		{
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
			if (timeline.hor_scroll.snap_value = 0)
				timeline.hor_scroll.value_goal += mouse_wheel * 120
			else
				timeline.hor_scroll.value_goal += (mouse_wheel * timeline.hor_scroll.snap_value) * 4
		}
		else if (mouseinchannels)
			timeline_graph_chan_scroll_goal = clamp(timeline_graph_chan_scroll_goal + mouse_wheel * 48, 0, 100000)
		else
			timeline_graph_pan_v += mouse_wheel * 0.1
	}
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
				timeline_graph_pan_v += mouse_dy / max(1, ploth)
		}
		else
		{
			timeline.hor_scroll.value = snap(timeline.hor_scroll.value, timeline.hor_scroll.snap_value)
			window_busy = ""
			timeline_graph_panning = false
		}
		timeline.hor_scroll.value_goal = timeline.hor_scroll.value
	}

	// Vertical pan as a fraction of each channel's own range, so
	// independent graphs pan together without sharing a scale.
	for (var pci = 0; pci < array_length(channels); pci++)
	{
		var prange = chanhi[pci] - chanlo[pci];
		chanlo[pci] += timeline_graph_pan_v * prange
		chanhi[pci] += timeline_graph_pan_v * prange
	}
	vmin += timeline_graph_pan_v * (vmax - vmin)
	vmax += timeline_graph_pan_v * (vmax - vmin)

	// Grid + frame ruler
	var framestep = (timeline_zoom < 3) ? 10 : 5;
	var framefirst = max(0, floor(timeline.hor_scroll.value / timeline_zoom / framestep) * framestep);
	for (var fr = framefirst; fr * timeline_zoom - timeline.hor_scroll.value < plotw; fr += framestep)
	{
		var fx = plotx + fr * timeline_zoom - timeline.hor_scroll.value;
		if (fx < plotx)
			continue
		draw_line_ext(fx, ploty, fx, ploty + ploth, c_border, .35)
		draw_label(string(fr), fx + 2, gy + 12, fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_caption)
	}
	for (var gyi = 1; gyi < 4; gyi++)
		draw_line_ext(plotx, ploty + ploth * gyi / 4, plotx + plotw, ploty + ploth * gyi / 4, c_border, .35)
	if (!timeline_graph_normalize)
	{
		draw_label(string(round(vmax * 100) / 100), plotx + 4, ploty + 8, fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_caption)
		draw_label(string(round(vmin * 100) / 100), plotx + 4, ploty + ploth - 8, fa_left, fa_middle, c_text_tertiary, a_text_tertiary, font_caption)
	}

	// Visible frame window: segments outside it are never sampled
	var viewframe0 = timeline.hor_scroll.value / timeline_zoom;
	var viewframe1 = (timeline.hor_scroll.value + plotw) / timeline_zoom;

	// Curves + points + handles
	var grabkf = null, grabtl = null, grabvid = null, grabci = -1, grabhandle = -2;
	var grabx0 = 0, grabx1 = 1, grabv0 = 0, grabv1 = 1;
	for (var ci2 = 0; ci2 < array_length(channels); ci2++)
	{
		var tl = channels[ci2][0];
		var axis = channels[ci2][2];
		var vid = channels[ci2][3];
		var lo2 = timeline_graph_normalize ? chanlo[ci2] : vmin;
		var hi2 = timeline_graph_normalize ? chanhi[ci2] : vmax;
		var col = axiscolors[axis];
		var alpha = tl.selected ? 1 : .45;
		var prevx = null, prevy = null, prevkf = null, prevv = 0;
		for (var k2 = 0; k2 < ds_list_size(tl.keyframe_list); k2++)
		{
			var kf = tl.keyframe_list[|k2];
			var v2 = kf.value[vid];
			if (!is_real(v2))
				continue
			var px = plotx + kf.position * timeline_zoom - timeline.hor_scroll.value;
			var py = ploty + ploth - (v2 - lo2) / (hi2 - lo2) * ploth;
			if (prevkf != null && kf.position >= viewframe0 && prevkf.position <= viewframe1)
			{
				var trans = prevkf.value[e_value.TRANSITION];
				if (!is_string(trans)) trans = "linear"
				var isbez = (trans = "bezier" && is_real(prevkf.value[e_value.EASE_IN_X]) && is_real(prevkf.value[e_value.EASE_IN_Y]) && is_real(prevkf.value[e_value.EASE_OUT_X]) && is_real(prevkf.value[e_value.EASE_OUT_Y]));
				var steps = clamp(floor(abs(px - prevx) / 10), 2, 20);
				var sx = prevx, sy = prevy;
				for (var s = 1; s <= steps; s++)
				{
					var tt = s / steps;
					var e = isbez ? ease_bezier_curve([0, 0], [prevkf.value[e_value.EASE_IN_X], prevkf.value[e_value.EASE_IN_Y]], [prevkf.value[e_value.EASE_OUT_X], prevkf.value[e_value.EASE_OUT_Y]], [1, 1], tt) : ease(trans, tt);
					var cv = prevv + (v2 - prevv) * e;
					var cx2 = prevx + (px - prevx) * tt;
					var cy2 = ploty + ploth - (cv - lo2) / (hi2 - lo2) * ploth;
					draw_line_ext(max(sx, plotx), sy, min(cx2, plotx + plotw), cy2, col, alpha)
					sx = cx2; sy = cy2
				}
				// Bezier handles: selected keyframe's outgoing segment
				// (ghost handles seed linear 1/3, 2/3) + bezier segments
				if (prevkf.selected || trans = "bezier")
				{
					var eix = isbez ? prevkf.value[e_value.EASE_IN_X] : 1 / 3;
					var eiy = isbez ? prevkf.value[e_value.EASE_IN_Y] : 1 / 3;
					var eox = isbez ? prevkf.value[e_value.EASE_OUT_X] : 2 / 3;
					var eoy = isbez ? prevkf.value[e_value.EASE_OUT_Y] : 2 / 3;
					var h1x = prevx + (px - prevx) * eix;
					var h1y = ploty + ploth - ((prevv + (v2 - prevv) * eiy) - lo2) / (hi2 - lo2) * ploth;
					var h2x = prevx + (px - prevx) * eox;
					var h2y = ploty + ploth - ((prevv + (v2 - prevv) * eoy) - lo2) / (hi2 - lo2) * ploth;
					draw_line_ext(prevx, prevy, h1x, h1y, col, .55 * alpha)
					draw_line_ext(px, py, h2x, h2y, col, .55 * alpha)
					draw_box(h1x - 3, h1y - 3, 6, 6, false, c_white, trans = "bezier" ? alpha : .6 * alpha)
					draw_box(h2x - 3, h2y - 3, 6, 6, false, c_white, trans = "bezier" ? alpha : .6 * alpha)
					if (mouse_left_pressed && timeline_graph_drag_kf = null && grabkf = null && content_mouseon && mouse_x >= plotx)
					{
						if (app_mouse_box(h1x - 6, h1y - 6, 12, 12, "place"))
						{
							grabkf = prevkf; grabtl = tl; grabvid = vid; grabci = ci2; grabhandle = 0
							grabx0 = prevkf.position; grabx1 = kf.position; grabv0 = prevv; grabv1 = v2
						}
						else if (app_mouse_box(h2x - 6, h2y - 6, 12, 12, "place"))
						{
							grabkf = prevkf; grabtl = tl; grabvid = vid; grabci = ci2; grabhandle = 1
							grabx0 = prevkf.position; grabx1 = kf.position; grabv0 = prevv; grabv1 = v2
						}
					}
				}
			}
			if (px >= plotx - 8 && px <= plotx + plotw + 8)
			{
				draw_box(px - 3, py - 3, 6, 6, false, kf.selected ? c_accent : col, alpha)
				if (mouse_left_pressed && timeline_graph_drag_kf = null && grabkf = null && content_mouseon && mouse_x >= plotx && app_mouse_box(px - 6, py - 6, 12, 12, "place"))
				{
					grabkf = kf; grabtl = tl; grabvid = vid; grabci = ci2; grabhandle = -1
				}
			}
			prevx = px; prevy = py; prevkf = kf; prevv = v2
		}
	}

	// Start a drag: snapshot old values for one undo entry, freeze
	// the channel range so the point tracks the mouse exactly.
	if (grabkf != null)
	{
		timeline_graph_drag_kf = grabkf
		timeline_graph_drag_tl = grabtl
		timeline_graph_drag_vid = grabvid
		timeline_graph_drag_handle = grabhandle
		timeline_graph_drag_x0 = grabx0
		timeline_graph_drag_x1 = grabx1
		timeline_graph_drag_v0 = grabv0
		timeline_graph_drag_v1 = grabv1
		timeline_graph_drag_lo = timeline_graph_normalize ? chanlo[grabci] : vmin
		timeline_graph_drag_hi = timeline_graph_normalize ? chanhi[grabci] : vmax
		timeline_graph_drag_old = [
			[grabvid, grabkf.value[grabvid]],
			[e_value.TRANSITION, grabkf.value[e_value.TRANSITION]],
			[e_value.EASE_IN_X, grabkf.value[e_value.EASE_IN_X]],
			[e_value.EASE_IN_Y, grabkf.value[e_value.EASE_IN_Y]],
			[e_value.EASE_OUT_X, grabkf.value[e_value.EASE_OUT_X]],
			[e_value.EASE_OUT_Y, grabkf.value[e_value.EASE_OUT_Y]]
		]
		action_tl_keyframe_select_single(grabtl, grabkf)
		if (grabhandle >= 0 && grabkf.value[e_value.TRANSITION] != "bezier")
		{
			grabkf.value[e_value.TRANSITION] = "bezier"
			grabkf.value[e_value.EASE_IN_X] = 1 / 3
			grabkf.value[e_value.EASE_IN_Y] = 1 / 3
			grabkf.value[e_value.EASE_OUT_X] = 2 / 3
			grabkf.value[e_value.EASE_OUT_Y] = 2 / 3
		}
	}

	// Dragging: point edits value, handle edits bezier ease
	if (timeline_graph_drag_kf != null)
	{
		mouse_cursor = (timeline_graph_drag_handle >= 0) ? cr_handpoint : cr_size_ns
		if (mouse_left && instance_exists(timeline_graph_drag_kf) && instance_exists(timeline_graph_drag_tl))
		{
			var dlo = timeline_graph_drag_lo;
			var dhi = timeline_graph_drag_hi;
			var mval = dlo + (ploty + ploth - mouse_y) / ploth * (dhi - dlo);
			if (timeline_graph_drag_handle = -1)
				timeline_graph_drag_kf.value[timeline_graph_drag_vid] = mval
			else
			{
				var hframe = (mouse_x - plotx + timeline.hor_scroll.value) / max(0.001, timeline_zoom);
				var hex = clamp((hframe - timeline_graph_drag_x0) / max(0.001, timeline_graph_drag_x1 - timeline_graph_drag_x0), 0, 1);
				var hdv = timeline_graph_drag_v1 - timeline_graph_drag_v0;
				if (timeline_graph_drag_handle = 0)
				{
					timeline_graph_drag_kf.value[e_value.EASE_IN_X] = hex
					if (abs(hdv) > 0.0001)
						timeline_graph_drag_kf.value[e_value.EASE_IN_Y] = clamp((mval - timeline_graph_drag_v0) / hdv, -3, 4)
				}
				else
				{
					timeline_graph_drag_kf.value[e_value.EASE_OUT_X] = hex
					if (abs(hdv) > 0.0001)
						timeline_graph_drag_kf.value[e_value.EASE_OUT_Y] = clamp((mval - timeline_graph_drag_v0) / hdv, -3, 4)
				}
			}
			project_changed = true
			render_samples = -1
			with (timeline_graph_drag_tl)
				tl_update_values()
		}
		else
		{
			// Release: one undo entry if anything actually changed
			if (instance_exists(timeline_graph_drag_kf) && instance_exists(timeline_graph_drag_tl))
			{
				var changed = false;
				for (var oi = 0; oi < array_length(timeline_graph_drag_old); oi++)
					if (timeline_graph_drag_kf.value[timeline_graph_drag_old[oi][0]] != timeline_graph_drag_old[oi][1])
						changed = true
				if (changed)
					action_graph_kf_edit(timeline_graph_drag_tl, timeline_graph_drag_kf, timeline_graph_drag_old)
			}
			timeline_graph_drag_kf = null
			timeline_graph_drag_tl = null
		}
	}

	// Playhead + click ruler to move marker
	var mx = plotx + timeline_marker * timeline_zoom - timeline.hor_scroll.value;
	if (mx >= plotx && mx <= plotx + plotw)
		draw_box(mx, ploty, 2, ploth, false, c_accent, 1)
	if (content_mouseon && mouse_left_pressed && timeline_graph_drag_kf = null && app_mouse_box(plotx, gy, max(10, plotw - 110), 24, "place"))
	{
		timeline_marker = max(0, round((mouse_x - plotx + timeline.hor_scroll.value) / timeline_zoom))
		action_tl_play_jump()
	}
	return 0
}
