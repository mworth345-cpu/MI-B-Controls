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
	chanw = timeline_graph_fullscreen ? 0 : min(282, max(210, floor(gw * 0.205))) // HCl video panel width
	plotx = gx + chanw
	ploty = gy + 24
	plotw = gw - chanw
	ploth = gh - 24
	if (plotw < 40 || ploth < 40)
		return 0

	content_mouseon = app_mouse_box(gx, gy, gw, gh, "place") && !popup_mouseon && !toast_mouseon && !context_menu_mouseon

	// HCl look: near-black channel panel, black plot, teal accents
	var hclpanel = make_color_rgb(16, 18, 20);
	var hclplot = make_color_rgb(5, 6, 7);
	var hclruler = make_color_rgb(10, 12, 13);
	var hclgrid = make_color_rgb(36, 40, 42);
	var hclselect = make_color_rgb(13, 47, 44);
	var hclaccent = make_color_rgb(24, 224, 208);
	var hcltext = make_color_rgb(222, 225, 226);
	var hcldim = make_color_rgb(138, 143, 145);
	draw_box(gx, gy, gw, gh, false, hclpanel, 1)
	draw_box(plotx, gy, plotw, 24, false, hclruler, 1)
	draw_box(plotx, ploty, plotw, ploth, false, hclplot, 1)
	if (chanw > 0)
		draw_box(plotx - 1, gy, 1, gh, false, hclgrid, 1)

	// Top-right icons, HCl order: help, normalize, auto, fit, panel
	var ix = gx + gw - 130;
	draw_button_icon("timelinegraphhelp", ix, gy, 24, 24, false, icons.HELP_CIRCLE, null, false, "timelinegraphhelptip")
	ix += 26
	if (draw_button_icon("timelinegraphnormalize", ix, gy, 24, 24, timeline_graph_normalize, icons.EASE_IN_OUT, null, false, "timelinegraphnormalizetip"))
		timeline_graph_normalize = !timeline_graph_normalize
	ix += 26
	if (draw_button_icon("timelinegraphauto", ix, gy, 24, 24, false, icons.EASE_CUSTOM, null, false, "timelinegraphautotip"))
		timeline_graph_auto_pending = true
	ix += 26
	if (draw_button_icon("timelinegraphfit", ix, gy, 24, 24, false, icons.MAXIMIZE, null, false, "timelinegraphfittip"))
	{
		timeline_graph_pan_v = 0
		timeline_graph_chan_scroll = 0
		timeline_graph_chan_scroll_goal = 0
		timeline.hor_scroll.value = 0
		timeline.hor_scroll.value_goal = 0
		if (timeline_length > 0)
			timeline_zoom_goal = clamp(plotw / max(1, timeline_length), 0.25, 32)
	}
	ix += 26
	if (draw_button_icon("timelinegraphfullscreen", ix, gy, 24, 24, timeline_graph_fullscreen, icons.EXTERNAL, null, false, "timelinegraphfullscreentip"))
		timeline_graph_fullscreen = !timeline_graph_fullscreen

	var groupkeys = ["timelinegraphposition", "timelinegraphrotation", "timelinegraphscale", "timelinegraphbend"];
	var groupbase = [e_value.POS_X, e_value.ROT_X, e_value.SCA_X, e_value.BEND_ANGLE_X];
	var axisnames = ["X", "Y", "Z"];
	var axiscolors = [make_color_rgb(236, 0, 110), make_color_rgb(0, 230, 140), make_color_rgb(40, 140, 255)];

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
		// pinned curves stay in the graph while collapsed (HCl pin);
		// with nothing pinned, collapsed objects cost no keyframe scan
		if (!oopen && ds_map_size(timeline_graph_channel_pinned) = 0)
			continue
		for (var g = 0; g < 4; g++)
		{
			var gkey = okey + ":" + string(g);
			var gopen = ds_map_exists(timeline_graph_group_open, gkey) ? timeline_graph_group_open[?gkey] : true;
			var gvis = ds_map_exists(timeline_graph_group_visible, gkey) ? timeline_graph_group_visible[?gkey] : true;
			// HCl shows only animated channels (video: Position X/Y, no Z)
			var animated = [false, false, false];
			var anyanimated = false;
			for (var a2 = 0; a2 < 3; a2++)
			{
				var firstv = null;
				for (var k3 = 0; k3 < ds_list_size(otl.keyframe_list); k3++)
				{
					var vv = otl.keyframe_list[|k3].value[groupbase[g] + a2];
					if (!is_real(vv)) continue
					if (firstv = null) firstv = vv
					else if (vv != firstv) { animated[a2] = true; anyanimated = true }
				}
				if (ds_map_exists(timeline_graph_channel_selected, gkey + ":" + string(a2)) && timeline_graph_channel_selected[?(gkey + ":" + string(a2))])
				{ animated[a2] = true; anyanimated = true }
			}
			if (!anyanimated)
				continue
			if (oopen)
				rows[array_length(rows)] = [1, otl, g, -1]
			if (!gopen && ds_map_size(timeline_graph_channel_pinned) = 0)
				continue
			for (var a = 0; a < 3; a++)
			{
				if (!animated[a])
					continue
				var ckey = gkey + ":" + string(a);
				var cvis = ds_map_exists(timeline_graph_channel_visible, ckey) ? timeline_graph_channel_visible[?ckey] : true;
				if (oopen && gopen)
					rows[array_length(rows)] = [2, otl, g, a]
				var cpinned = ds_map_exists(timeline_graph_channel_pinned, ckey) && timeline_graph_channel_pinned[?ckey];
				if ((ovis && gvis && cvis) || cpinned)
					channels[array_length(channels)] = [otl, g, a, groupbase[g] + a]
			}
		}
	}

	// Channels panel (rows culled to the panel, wheel/middle-drag scroll)
	var rowh = 20;
	var chancontent = 24 + array_length(rows) * rowh;
	if (chanw > 0)
	{
		draw_image(spr_icons, icons.LIST_BULLETED_SMALL, gx + 14, gy + 12, 1, 1, hcldim, 1)
		draw_label(text_get("timelinegraphchannels"), gx + 28, gy + 12, fa_left, fa_middle, hcltext, 1, font_value)
		draw_box(gx, gy + 23, chanw, 1, false, hclgrid, 1)
		if (array_length(rows) = 0)
			draw_label(text_get("timelinegraphselect"), gx + 8, gy + 40, fa_left, fa_middle, hcldim, 1, font_value)
		timeline_graph_chan_scroll = clamp(timeline_graph_chan_scroll, 0, max(0, chancontent - gh))
		for (var r = 0; r < array_length(rows); r++)
		{
			var ry = gy + 24 + r * rowh - timeline_graph_chan_scroll;
			if (ry + rowh < gy + 24 || ry >= gy + gh)
				continue
			var row = rows[r];
			var rtl = row[1];
			var indentx = gx + (row[0] = 0 ? 8 + min(rtl.indent_level, 4) * 12 : (row[0] = 1 ? 8 : 24));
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

			var rselected = (row[0] = 2 && ds_map_exists(timeline_graph_channel_selected, rkey) && timeline_graph_channel_selected[?rkey]);
			if (rselected)
				draw_box(gx, ry, chanw, rowh, false, hclselect, 1)

			// Dropdown chevron (category rows; object label click toggles)
			if (row[0] = 1)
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
				draw_box(indentx, ry + 7, 7, 7, false, axiscolors[row[3]], rvis ? 1 : .25)

			// Label (click: toggle dropdown, object rows also select)
			var labelx = indentx + (row[0] = 0 ? 0 : 16);
			var label = (row[0] = 0) ? rtl.display_name : ((row[0] = 1) ? text_get(groupkeys[row[2]]) : axisnames[row[3]]);
			draw_set_font(font_value)
			draw_label(string_limit(label, max(20, gx + chanw - 46 - labelx)), labelx, ry + rowh / 2, fa_left, fa_middle, rvis ? hcltext : hcldim, 1, row[0] = 0 ? font_label : font_value)
			if (content_mouseon && mouse_left_pressed && app_mouse_box(labelx, ry, max(10, gx + chanw - 46 - labelx), rowh, "place"))
			{
				if (row[0] = 0)
				{
					timeline_graph_object_open[?rkey] = !ropen
					action_tl_select_single(rtl)
				}
				else if (row[0] = 1)
					timeline_graph_group_open[?rkey] = !ropen
				else
				{
					if (!keyboard_check(vk_control))
						ds_map_clear(timeline_graph_channel_selected)
					timeline_graph_channel_selected[?rkey] = true
					action_tl_select_single(rtl)
				}
			}

			if (row[0] = 2)
			{
				var rpinned = ds_map_exists(timeline_graph_channel_pinned, rkey) ? timeline_graph_channel_pinned[?rkey] : false;
				if (draw_button_icon("timelinegraphpin" + rkey, gx + chanw - 42, ry + 2, 16, 16, rpinned, icons.PIN_SMALL, null, false, rpinned ? "timelinegraphunpintip" : "timelinegraphpintip"))
					timeline_graph_channel_pinned[?rkey] = !rpinned
			}
			// Hide (eye) on the right side of every row
			if (draw_button_icon("timelinegrapheye" + rkey, gx + chanw - 24, ry + 2, 16, 16, !rvis, rvis ? icons.VISIBLE_SMALL : icons.HIDDEN_SMALL, null, false))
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
	// minor frame ticks on the ruler, like HCl
	for (var tf = floor(timeline.hor_scroll.value / timeline_zoom); tf * timeline_zoom - timeline.hor_scroll.value < plotw; tf++)
	{
		var tx = plotx + tf * timeline_zoom - timeline.hor_scroll.value;
		if (tx >= plotx && tx < plotx + plotw - 130)
			draw_box(tx, gy + 19, 1, 4, false, hcldim, .8)
	}
	var framefirst = max(0, floor(timeline.hor_scroll.value / timeline_zoom / framestep) * framestep);
	for (var fr = framefirst; fr * timeline_zoom - timeline.hor_scroll.value < plotw; fr += framestep)
	{
		var fx = plotx + fr * timeline_zoom - timeline.hor_scroll.value;
		if (fx < plotx)
			continue
		draw_line_ext(fx, ploty, fx, ploty + ploth, hclgrid, .45)
		draw_label(string(fr), fx + 2, gy + 10, fa_left, fa_middle, hcldim, 1, font_caption)
	}
	// Value grid with labels down the left of the plot (HCl)
	if (!timeline_graph_normalize && vmax > vmin)
	{
		var vrange = max(0.001, vmax - vmin);
		var vstep = 1;
		while (vstep * 10 <= vrange) vstep *= 10;
		while (vstep > vrange) vstep /= 10;
		if ((vmax - vmin) / vstep > 8) vstep *= 2;
		if ((vmax - vmin) / vstep < 3) vstep /= 2;
		for (var gv = ceil(vmin / vstep) * vstep; gv <= vmax; gv += vstep)
		{
			var gyy = ploty + ploth - (gv - vmin) / (vmax - vmin) * ploth;
			draw_line_ext(plotx, gyy, plotx + plotw, gyy, hclgrid, .8)
			draw_label(string(round(gv * 100) / 100), plotx + 4, gyy - 7, fa_left, fa_middle, hcldim, 1, font_caption)
		}
	}
	else
		for (var gyi = 1; gyi < 4; gyi++)
			draw_line_ext(plotx, ploty + ploth * gyi / 4, plotx + plotw, ploty + ploth * gyi / 4, hclgrid, .8)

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
		var chankey = string(tl) + ":" + string(channels[ci2][1]) + ":" + string(axis);
		var chansel = ds_map_exists(timeline_graph_channel_selected, chankey) && timeline_graph_channel_selected[?chankey];
		var anychansel = ds_map_size(timeline_graph_channel_selected) > 0;
		var alpha = (!anychansel || chansel) ? 1 : .35;
		var prevx = null, prevy = null, prevkf = null, prevv = 0;
		var firstx = null, firsty = null, lastx = null, lasty = null;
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
				if ((prevkf.selected || trans = "bezier") && (!anychansel || chansel))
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
					draw_box(h1x - 2, h1y - 2, 5, 5, false, hcltext, trans = "bezier" ? alpha : .6 * alpha)
					draw_box(h2x - 2, h2y - 2, 5, 5, false, hcltext, trans = "bezier" ? alpha : .6 * alpha)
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
				draw_box(px - 2, py - 2, 5, 5, false, kf.selected ? hclaccent : col, alpha)
				if (mouse_left_pressed && timeline_graph_drag_kf = null && grabkf = null && content_mouseon && mouse_x >= plotx && app_mouse_box(px - 6, py - 6, 12, 12, "place"))
				{
					grabkf = kf; grabtl = tl; grabvid = vid; grabci = ci2; grabhandle = -1
				}
			}
			if (firstx = null) { firstx = px; firsty = py }
			lastx = px; lasty = py
			prevx = px; prevy = py; prevkf = kf; prevv = v2
		}
		// HCl curves run flat past the first/last key to the plot edge
		if (firstx != null && firstx > plotx)
			draw_line_ext(plotx, firsty, min(firstx, plotx + plotw), firsty, col, alpha)
		if (lastx != null && lastx < plotx + plotw)
			draw_line_ext(max(lastx, plotx), lasty, plotx + plotw, lasty, col, alpha)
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
		// keep channel selection in sync with grabbed point/handle
		for (var sci = 0; sci < array_length(channels); sci++)
			if (channels[sci][0] = grabtl && channels[sci][3] = grabvid)
			{
				ds_map_clear(timeline_graph_channel_selected)
				timeline_graph_channel_selected[?(string(grabtl) + ":" + string(channels[sci][1]) + ":" + string(channels[sci][2]))] = true
			}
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

	if (timeline_graph_auto_pending)
	{
		timeline_graph_auto_pending = false
		for (var aci = 0; aci < array_length(channels); aci++)
		{
			var atl = channels[aci][0];
			var avid = channels[aci][3];
			var akey = string(atl) + ":" + string(channels[aci][1]) + ":" + string(channels[aci][2]);
			if (!(ds_map_exists(timeline_graph_channel_selected, akey) && timeline_graph_channel_selected[?akey]))
				continue
			var nk = ds_list_size(atl.keyframe_list);
			for (var ak = 0; ak < nk - 1; ak++)
			{
				var akf = atl.keyframe_list[|ak];
				var akf1 = atl.keyframe_list[|ak + 1];
				if (!is_real(akf.value[avid]) || !is_real(akf1.value[avid]))
					continue
				var dv = akf1.value[avid] - akf.value[avid];
				akf.value[e_value.TRANSITION] = "bezier"
				akf.value[e_value.EASE_IN_X] = 1 / 3
				akf.value[e_value.EASE_OUT_X] = 2 / 3
				// Auto clamped: flat ends when direction reverses
				var slopein = 1;
				var slopeout = 1;
				if (ak > 0 && is_real(atl.keyframe_list[|ak - 1].value[avid]))
					slopein = sign(dv) = sign(akf.value[avid] - atl.keyframe_list[|ak - 1].value[avid]) ? 1 : 0;
				if (ak + 2 < nk && is_real(atl.keyframe_list[|ak + 2].value[avid]))
					slopeout = sign(dv) = sign(atl.keyframe_list[|ak + 2].value[avid] - akf1.value[avid]) ? 1 : 0;
				akf.value[e_value.EASE_IN_Y] = slopein / 3
				akf.value[e_value.EASE_OUT_Y] = 1 - slopeout / 3
			}
			with (atl) tl_update_values()
		}
		project_changed = true
		render_samples = -1
	}

	// Playhead + click ruler to move marker
	var mx = plotx + timeline_marker * timeline_zoom - timeline.hor_scroll.value;
	if (mx >= plotx && mx <= plotx + plotw)
	{
		draw_box(mx, gy + 16, 2, gh - 16, false, hclaccent, 1)
		draw_box(mx - 3, gy + 12, 8, 6, false, hclaccent, 1)
	}
	// Cyan timeline range bar along the bottom (HCl)
	var rangew = timeline_length > 0 ? clamp(timeline_length * timeline_zoom, 0, plotw) : plotw;
	draw_box(plotx, gy + gh - 5, rangew, 5, false, hclaccent, .9)
	if (content_mouseon && mouse_left_pressed && timeline_graph_drag_kf = null && app_mouse_box(plotx, gy, max(10, plotw - 110), 24, "place"))
	{
		timeline_marker = max(0, round((mouse_x - plotx + timeline.hor_scroll.value) / timeline_zoom))
		action_tl_play_jump()
	}
	return 0
}
