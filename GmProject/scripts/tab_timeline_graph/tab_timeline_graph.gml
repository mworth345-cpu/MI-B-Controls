/// tab_timeline_graph(listx, listy, listw, listh, barx, bary, barw, barh, tlx, tly, tlw, markerh, itemh)
/// @desc Graph editor inside the default Mine-imator timeline.
/// tab_timeline draws the usual header, frame bar, search/filter,
/// marker, markers and horizontal scrollbar, then calls this to
/// swap only two things: the list rows become the channel tree
/// and the keyframe area becomes curves with value numbers down
/// its left side. The icon toolbar (bake, normalize, auto, fit,
/// pop) floats transparent inside the top-right of the curve
/// space, below the frame ruler (the first icon is Bake: a
/// keyframe diamond cut by a
/// diagonal line, normal icon colour when inactive, accent
/// while its Range/Step dropdown is open; baking writes ALL
/// Position/Rotation/Scale/Bend channels to stock keyframes
/// for other Mine-imator builds, see graph_curve_bake), and
/// a vertical value scrollbar sits in a reserved
/// 12px strip at the right of the plot (thumb centred = no
/// pan, drag down = lower values; wheel/middle-drag pan and
/// the thumb stay in sync, pan clamped to one range each way).
/// Alt+wheel scales the Y axis around the cursor value
/// (wheel up = taller graph, wheel down = shorter), Fit
/// resets pan and Y scale.
/// The frame bar ruler keeps its full width again. Pop expands the default layout full width and
/// hides the channel list.
/// Only the selected object (tl_edit) appears in the graph,
/// like HCl: selecting another object replaces the channel
/// tree and curves with that object's. Its row is just a name
/// header, always expanded and visible, with no dropdown
/// chevron and no eye. Under it are Position/Rotation/Scale/
/// Bend dropdowns, each category expanding to X/Y/Z channels;
/// category and channel rows have a hide (eye) toggle on
/// their right; a category eye also closes/opens its X/Y/Z
/// channel eyes, and opening a channel opens its category.
/// Only animated channels list (a selected flat channel
/// still lists). In graph mode, moving/changing the object
/// keys only the affected channels (per-channel keyed
/// flags, see graph_curve_eval), and curves/points here only
/// use keyframes keyed for that channel.
/// Each channel has its own absolute bezier
/// handles (Option B, see graph_curve_eval):
/// dragging a handle changes only that channel, never the
/// others. Channels not customised keep the stock shared
/// transition. Dragging a point moves its keyframe in both
/// X (frame, snapped, clamped between neighbouring keys)
/// and Y (value) at once, in one undo entry.
/// Graph preferences (Settings > Program > Graph
/// preferences): Live curve updates the viewport object in
/// real time while a key/handle is dragged (off = pose
/// updates on release, faster on big rigs), Curve
/// resolution caps samples between two keys, Curve
/// thickness is the curve line width in pixels.
/// Box-select + multi-key drag (v90): left-drag empty plot
/// box-selects points (keyframe+channel pairs, stock
/// timeline gesture; Shift+drag adds, Ctrl+drag removes,
/// Shift+click toggles one point, click empty clears).
/// Grabbing a selected point drags every selected point
/// together in X and Y (spacing kept, group stops at the
/// first unselected neighbour, Normalize points stay
/// together on screen); G with the mouse over the plot
/// grabs the selection, click confirms. Esc/right-click
/// cancels a box or restores a drag. One undo per move.
/// Interpolation is per channel like Blender: picking a
/// transition (Keyframe settings or right-click in the plot)
/// with a channel selected sets that channel's own transition
/// on the selected keyframe only; with no channel selected it
/// sets the stock transition and clears custom modes.
///
/// Performance (the earlier in-fork graph was scrapped as laggy):
/// animated-channel detection and value ranges for all 12
/// channels come from ONE pass over the selected object's
/// keyframes (not one pass per channel per question), the curve
/// loop only visits keyframes in/around the visible frame
/// window (binary search, keyframes are position-sorted),
/// linear and flat segments draw as a single line instead of
/// sampled steps, the shared stock ease of a segment is sampled
/// once and reused by every inherit channel, custom segments
/// fetch their handles once per segment (not per sample) and
/// solve with Newton steps, sample count is capped by segment
/// pixel width, and channel rows outside the list area are not
/// drawn.

function tab_timeline_graph(chanx, listy, chanw, listh, barx, bary, barw, barh, plotx, ploty, plotw, ploth, itemh)
{
	if (plotw < 40 || ploth < 40)
	{
		// Do not strand drag/Bake state when the panel shrinks
		if (timeline_graph_drag_kf != null && !mouse_left)
		{
			timeline_graph_drag_kf = null
			timeline_graph_drag_kf2 = null
			timeline_graph_drag_tl = null
			timeline_graph_drag_detach = false
			timeline_graph_drag_orig_kf = null
			timeline_graph_drag_snapshot = -1
			if (window_busy = "timelinegraphdrag")
				window_busy = ""
		}
		timeline_graph_box_active = false
		if (timeline_graph_drag_multi)
			graph_multi_drag_cleanup()
		if (window_busy = "timelinegraphbox")
			window_busy = ""
		if (timeline_graph_bake_open)
		{
			timeline_graph_bake_open = false
			for (var bfi = 0; bfi < 3; bfi++)
				if (window_focus = string(timeline_graph_bake_tbx[bfi]))
					window_focus = ""
		}
		return 0
	}

	// Mouse over the graph parts only (plot, frame bar, channel
	// list), not the default search/filter above the channels.
	// +12: the right scrollbar strip is part of the graph too
	var mouseinplot = app_mouse_box(plotx, bary, plotw + 12, barh + ploth, "place");
	var mouseinchannels = (chanw > 0 && app_mouse_box(chanx, listy, chanw, listh, "place"));
	// Bake dropdown panel (drawn at the end, over the plot):
	// the mouse over it must not grab points, pan or open the
	// transition menu underneath it
	// Icon toolbar geometry: inside the top-right of the
	// curve space, below the frame ruler, transparent (no
	// black bar), clear of the 12px value-scrollbar strip
	// at plotx + plotw. Drawn after the curves (end of this
	// script) so icons stay clickable above them; mouse
	// over the row is excluded from plot grab/box below.
	var iconbox = ui_px(24);
	var iconstep = iconbox + 2;
	var toolbarw = iconstep * 5 - 2;
	var toolbarx = plotx + plotw - toolbarw - 4;
	var toolbary = ploty + 4;
	var toolbarmouseon = app_mouse_box(toolbarx, toolbary, toolbarw, iconbox, "place");
	var bakepanelw = 264;
	var bakepanelh = 192;
	var bakepanelx = clamp(plotx + plotw - bakepanelw, content_x, max(content_x, content_x + content_width - bakepanelw));
	var bakepanely = clamp(toolbary + iconbox + 4, content_y, max(content_y, content_y + content_height - bakepanelh));
	var bakemouseon = timeline_graph_bake_open && app_mouse_box(bakepanelx, bakepanely, bakepanelw, bakepanelh, "place");
	content_mouseon = (mouseinplot || mouseinchannels) && !popup_mouseon && !toast_mouseon && !context_menu_mouseon && !bakemouseon
	timeline_graph_plot_rect = [plotx, ploty, plotw, ploth]
	graph_points_prune()
	// Clicking anywhere that is not the Bake dropdown (or
	// its toolbar icon, which toggles it on release) closes
	// the dropdown and deselects the icon, like a context
	// menu. The click itself is NOT swallowed: it still
	// selects/grabs whatever was clicked. Clicks on a
	// popup/toast/context menu are theirs, not an outside
	// click. Press (not release) so dragging a value out
	// of the panel does not close it mid-drag.
	var bakeiconx = toolbarx;
	var bakeiconmouseon = app_mouse_box(bakeiconx, toolbary, iconbox, iconbox, "place");
	if (timeline_graph_bake_open && (mouse_left_pressed || mouse_right_pressed) && !bakemouseon && !bakeiconmouseon && !popup_mouseon && !toast_mouseon && !context_menu_mouseon)
	{
		timeline_graph_bake_open = false
		for (var bfi = 0; bfi < 3; bfi++)
			if (window_focus = string(timeline_graph_bake_tbx[bfi]))
				window_focus = ""
	}

	// Graph preferences, clamped again here so a hand-edited
	// settings file can never slow or break the graph
	var graphres = clamp(round(setting_graph_curve_resolution), 4, 64);
	var graphthick = clamp(round(setting_graph_curve_thickness), 1, 6);
	
	// Default timeline theme colours (same vars tab_timeline uses)
	var ggrid = c_border;
	var gselect = c_accent_overlay;
	var gaccent = c_accent;
	var gtext = c_text_main;
	var gdim = c_text_secondary;

	var groupkeys = ["timelinegraphposition", "timelinegraphrotation", "timelinegraphscale", "timelinegraphbend"];
	var groupbase = [e_value.POS_X, e_value.ROT_X, e_value.SCA_X, e_value.BEND_ANGLE_X];
	var axisnames = ["X", "Y", "Z"];
	var axiscolors = [make_color_rgb(230, 60, 60), make_color_rgb(60, 200, 90), make_color_rgb(70, 130, 255)];
	// Brooks: colour squares a darker tint of the channel
	// colour, so they stay visible when curve thickness is
	// turned up (points also draw after every curve, below)
	var axisdark = [merge_color(axiscolors[0], c_black, .45), merge_color(axiscolors[1], c_black, .45), merge_color(axiscolors[2], c_black, .45)];

	// Build channel-tree rows + visible channel list.
	// Row: [kind, tl, group, axis]  kind 0=object 1=category 2=channel
	// Channel: [tl, group, axis, vid, selected]
	var rows = [];
	var channels = [];
	var anychansel = false;
	// HCl behaviour: only the selected object appears. Other
	// objects never enter the rows or channels, even if their
	// channels were pinned or selected earlier; pins only keep
	// a selected-object curve plotted while its category is
	// collapsed or hidden.
	var graphobjects = instance_exists(tl_edit) ? [tl_edit] : [];

	// Visible frame window + keyframe index window. Keyframes
	// are position-sorted, so binary search finds the first key
	// at/after the left edge and the last at/before the right
	// edge; the curve loop then only visits those keys plus one
	// neighbour each side (the segment crossing each edge),
	// however long the animation is.
	var viewframe0 = timeline.hor_scroll.value / timeline_zoom;
	var viewframe1 = (timeline.hor_scroll.value + plotw) / timeline_zoom;
	var graphnkf = (array_length(graphobjects) > 0) ? ds_list_size(graphobjects[0].keyframe_list) : 0;
	var kfstart = 0, kfend = -1;
	if (graphnkf > 0)
	{
		var klo = 0, khi = graphnkf;
		while (klo < khi)
		{
			var kmid = (klo + khi) div 2;
			if (graphobjects[0].keyframe_list[|kmid].position < viewframe0)
				klo = kmid + 1
			else
				khi = kmid
		}
		var firstin = klo;
		klo = 0; khi = graphnkf;
		while (klo < khi)
		{
			var kmid2 = (klo + khi) div 2;
			if (graphobjects[0].keyframe_list[|kmid2].position <= viewframe1)
				klo = kmid2 + 1
			else
				khi = kmid2
		}
		kfstart = max(0, firstin - 1)
		kfend = min(graphnkf - 1, klo)
	}

	// ONE pass over the selected object's keyframes gathers, for
	// all 12 channels: animated or flat, value range (handle
	// heights included), first/last real key, and the last real
	// key before the visible window (so a segment crossing the
	// left edge still draws). This replaces a full keyframe scan
	// per channel for animated detection plus another per visible
	// channel for ranges, every frame.
	var chanvids = [e_value.POS_X, e_value.POS_Y, e_value.POS_Z, e_value.ROT_X, e_value.ROT_Y, e_value.ROT_Z, e_value.SCA_X, e_value.SCA_Y, e_value.SCA_Z, e_value.BEND_ANGLE_X, e_value.BEND_ANGLE_Y, e_value.BEND_ANGLE_Z];
	var chananimated = array_create(12, false);
	var chanfirstv = array_create(12, null);
	var chanmin = array_create(12, null);
	var chanmax = array_create(12, null);
	var chanfirstkf = array_create(12, -1);
	var chanlastkf = array_create(12, -1);
	var chanprevkf = array_create(12, null);
	var chanprevv = array_create(12, 0);
	for (var k3 = 0; k3 < graphnkf; k3++)
	{
		var kf3 = graphobjects[0].keyframe_list[|k3];
		var kval = kf3.value;
		for (var c3 = 0; c3 < 12; c3++)
		{
			// Unkeyed for this channel: not a key on its
			// curve, so it counts for nothing here (no
			// animated/range/first/last/prev contribution)
			if (!graph_curve_is_keyed(kf3, c3))
				continue
			var cbase3 = e_value.GRAPH_POS_X_MODE + c3 * 5;
			if (kval[cbase3] = 1 || kval[cbase3] = 2)
				chananimated[c3] = true
			var vv = kval[chanvids[c3]];
			if (!is_real(vv))
				continue
			if (chanfirstv[c3] = null)
			{
				chanfirstv[c3] = vv
				chanfirstkf[c3] = k3
			}
			else if (vv != chanfirstv[c3])
				chananimated[c3] = true
			if (chanmin[c3] = null || vv < chanmin[c3]) chanmin[c3] = vv
			if (chanmax[c3] = null || vv > chanmax[c3]) chanmax[c3] = vv
			// Absolute handle heights count toward the range,
			// custom segments only (stale handles left by a
			// mode switch must not squash the curve)
			var rdy3 = (kval[cbase3] = 1) ? kval[cbase3 + 2] : null;
			var ldy3 = (kval[cbase3] = 1) ? kval[cbase3 + 4] : null;
			if (is_real(rdy3))
			{
				if (vv + rdy3 < chanmin[c3]) chanmin[c3] = vv + rdy3
				if (vv + rdy3 > chanmax[c3]) chanmax[c3] = vv + rdy3
			}
			if (is_real(ldy3))
			{
				if (vv + ldy3 < chanmin[c3]) chanmin[c3] = vv + ldy3
				if (vv + ldy3 > chanmax[c3]) chanmax[c3] = vv + ldy3
			}
			chanlastkf[c3] = k3
			if (k3 < kfstart)
			{
				chanprevkf[c3] = kf3
				chanprevv[c3] = vv
			}
		}
	}

	for (var t = 0; t < array_length(graphobjects); t++)
	{
		var otl = graphobjects[t];
		var okey = string(otl);
		// Selected object: plain name header, no dropdown/eye,
		// so it is always expanded and its curves always visible
		var oopen = true;
		var ovis = true;
		rows[array_length(rows)] = [0, otl, -1, -1]
		for (var g = 0; g < 4; g++)
		{
			var gkey = okey + ":" + string(g);
			var gopen = ds_map_exists(timeline_graph_group_open, gkey) ? timeline_graph_group_open[?gkey] : true;
			var gvis = ds_map_exists(timeline_graph_group_visible, gkey) ? timeline_graph_group_visible[?gkey] : true;
			// Only animated channels listed (flat Z hidden); a
			// selected channel is listed even when flat.
			var animated = [false, false, false];
			var anyanimated = false;
			for (var a2 = 0; a2 < 3; a2++)
			{
				animated[a2] = chananimated[g * 3 + a2] ||
					(ds_map_exists(timeline_graph_channel_selected, gkey + ":" + string(a2)) && timeline_graph_channel_selected[?(gkey + ":" + string(a2))]);
				if (animated[a2])
					anyanimated = true
			}
			if (!anyanimated)
				continue
			if (oopen)
				rows[array_length(rows)] = [1, otl, g, -1]
			for (var a = 0; a < 3; a++)
			{
				if (!animated[a])
					continue
				var ckey = gkey + ":" + string(a);
				var cvis = ds_map_exists(timeline_graph_channel_visible, ckey) ? timeline_graph_channel_visible[?ckey] : true;
				if (oopen && gopen)
					rows[array_length(rows)] = [2, otl, g, a]
				var cpinned = ds_map_exists(timeline_graph_channel_pinned, ckey) && timeline_graph_channel_pinned[?ckey];
				// Collapsing a category hides its curves too;
				// only that channel's own pin keeps it plotted.
				// (Any pin anywhere used to let every collapsed
				// category's curves back in.)
				if ((ovis && gopen && gvis && cvis) || cpinned)
				{
					var csel = ds_map_exists(timeline_graph_channel_selected, ckey) && timeline_graph_channel_selected[?ckey];
					if (csel)
						anychansel = true
					channels[array_length(channels)] = [otl, g, a, groupbase[g] + a, csel]
				}
			}
		}
	}

	// Channel rows in the default timeline list area, under the
	// usual search/filter bar (rows culled, wheel/middle-drag scroll)
	var rowh = itemh;
	var chancontent = array_length(rows) * rowh;
	if (chanw > 0)
	{
		if (array_length(rows) = 0)
			draw_label(text_get("timelinegraphselect"), chanx + 8, listy + 16, fa_left, fa_middle, gdim, 1, font_value)
		timeline_graph_chan_scroll = clamp(timeline_graph_chan_scroll, 0, max(0, chancontent - listh))
		clip_begin(chanx, listy, chanw, max(1, listh))
		for (var r = 0; r < array_length(rows); r++)
		{
			var ry = listy + r * rowh - timeline_graph_chan_scroll;
			if (ry + rowh < listy || ry >= listy + listh)
				continue
			var row = rows[r];
			var rtl = row[1];
			var indentx = chanx + (row[0] = 2 ? 24 : 8);
			var rkey = string(rtl) + (row[0] > 0 ? ":" + string(row[2]) : "") + (row[0] > 1 ? ":" + string(row[3]) : "");
			var ropen = true, rvis = true;
			// The only object row is the selected object: no
			// dropdown, no hide button, always open and visible
			var rselobj = (row[0] = 0);
			if (row[0] = 1)
			{
				ropen = ds_map_exists(timeline_graph_group_open, rkey) ? timeline_graph_group_open[?rkey] : true
				rvis = ds_map_exists(timeline_graph_group_visible, rkey) ? timeline_graph_group_visible[?rkey] : true
			}
			else if (row[0] = 2)
				rvis = ds_map_exists(timeline_graph_channel_visible, rkey) ? timeline_graph_channel_visible[?rkey] : true

			var rselected = (row[0] = 2 && ds_map_exists(timeline_graph_channel_selected, rkey) && timeline_graph_channel_selected[?rkey]);
			if (rselected)
			{
				draw_box(chanx, ry, chanw, rowh, false, gselect, min(1, a_accent_overlay * 1.8))
				draw_box(chanx, ry, 3, rowh, false, gaccent, 1)
			}

			// Dropdown chevron on category rows only; the
			// selected object has no dropdown. It gets the
			// hierarchy icon left of its name instead, with
			// a gap so the icon and name don't look joined.
			if (rselobj)
				draw_image(spr_icons, icons.HIERARCHY_SMALL, indentx + 8, ry + rowh / 2, 1, 1, c_accent, 1)
			else if (row[0] = 1)
			{
				if (draw_button_icon("timelinegraphrow" + rkey, indentx, ry + 1, 16, 16, false, ropen ? icons.CHEVRON_DOWN_TINY : icons.CHEVRON_RIGHT_TINY, null, false))
					timeline_graph_group_open[?rkey] = !ropen
			}
			else if (row[0] = 2)
			{
				draw_box(indentx, ry + 7, 8, 8, false, axisdark[row[3]], rvis ? 1 : .35)
				draw_box(indentx, ry + 7, 8, 8, true, gtext, rvis ? .55 : .25)
			}

			// Label (click: category toggles its dropdown,
			// channel selects it; selected object label just
			// keeps it selected, with no chevron/eye room)
			var labelx = indentx + (rselobj ? 24 : ui_px(16));
			var labelw = max(20, chanx + chanw - (rselobj ? 8 : (row[0] = 2 ? ui_px(64) : ui_px(46))) - labelx);
			var label = (row[0] = 0) ? rtl.display_name : ((row[0] = 1) ? text_get(groupkeys[row[2]]) : axisnames[row[3]]);
			draw_set_font(font_value)
			draw_label(string_limit(label, labelw), labelx, ry + rowh / 2, fa_left, fa_middle, rselobj ? c_accent : (rvis ? gtext : gdim), 1, (row[0] = 0 || rselected) ? font_label : font_value)
			// Category label clicks start right of the chevron:
			// the chevron is a stock icon button (fires on mouse
			// RELEASE) while this label fires on PRESS, and the
			// old label box covered the chevron, so one chevron
			// click toggled the dropdown twice and it never
			// opened/closed. Object/channel rows keep the wider
			// box so their icon/colour square stays clickable.
			var clickx = (row[0] = 1) ? labelx : indentx;
			var clickw = max(26, labelw + (labelx - indentx)) - (clickx - indentx);
			if (content_mouseon && mouse_left_pressed && app_mouse_box(clickx, ry, clickw, rowh, "place"))
			{
				if (row[0] = 0)
					action_tl_select_single(rtl)
				else if (row[0] = 1)
					timeline_graph_group_open[?rkey] = !ropen
				else
				{
					graph_points_clear()
					if (!keyboard_check(vk_control))
						ds_map_clear(timeline_graph_channel_selected)
					timeline_graph_channel_selected[?rkey] = true
					action_tl_select_single(rtl)
				}
			}

			if (row[0] = 2)
			{
				var rlocked = ds_map_exists(timeline_graph_channel_locked, rkey) && timeline_graph_channel_locked[?rkey];
				if (draw_button_icon("timelinegraphlock" + rkey, chanx + chanw - ui_px(60), ry + 2, 16, 16, rlocked, rlocked ? icons.LOCK_SMALL : icons.UNLOCK_SMALL, null, false, rlocked ? "timelinegraphunlocktip" : "timelinegraphlocktip"))
				{
					timeline_graph_channel_locked[?rkey] = !rlocked
					if (!rlocked)
						graph_points_prune() // locking drops its selected points
				}
				var rpinned = ds_map_exists(timeline_graph_channel_pinned, rkey) ? timeline_graph_channel_pinned[?rkey] : false;
				if (draw_button_icon("timelinegraphpin" + rkey, chanx + chanw - ui_px(42), ry + 2, 16, 16, rpinned, icons.PIN_SMALL, null, false, rpinned ? "timelinegraphunpintip" : "timelinegraphpintip"))
					timeline_graph_channel_pinned[?rkey] = !rpinned
			}
			// Hide (eye) on category and channel rows; the
			// selected object has no hide button. A category
			// eye also closes/opens its X/Y/Z channel eyes,
			// so the rows never show open eyes under a closed
			// category (or the reverse).
			if (!rselobj && draw_button_icon("timelinegrapheye" + rkey, chanx + chanw - ui_px(24), ry + 2, 16, 16, !rvis, rvis ? icons.VISIBLE_SMALL : icons.HIDDEN_SMALL, null, false))
			{
				if (row[0] = 1)
				{
					timeline_graph_group_visible[?rkey] = !rvis
					for (var ea = 0; ea < 3; ea++)
						timeline_graph_channel_visible[?(rkey + ":" + string(ea))] = !rvis
				}
				else
				{
					timeline_graph_channel_visible[?rkey] = !rvis
					// Opening a channel also opens its category
					// eye, so no open eye sits under a closed one
					if (!rvis)
						timeline_graph_group_visible[?(string(rtl) + ":" + string(row[2]))] = true
				}
			}
		}
		clip_end()
		if (chancontent > listh)
		{
			var thumbh = max(16, listh * listh / chancontent);
			var thumby = listy + (listh - thumbh) * timeline_graph_chan_scroll / max(1, chancontent - listh);
			draw_box(chanx + chanw - 5, thumby, 3, thumbh, false, c_accent, .7)
		}
	}

	// Per-channel independent ranges (visible channels only),
	// from the single keyframe pass above
	var chanlo = array_create(array_length(channels), 0);
	var chanhi = array_create(array_length(channels), 1);
	var vmin = 0, vmax = 1, vfirst = true;
	for (var ci = 0; ci < array_length(channels); ci++)
	{
		var cidx = channels[ci][1] * 3 + channels[ci][2];
		var lo = chanmin[cidx];
		var hi = chanmax[cidx];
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

	// Navigation: Ctrl+wheel zooms frames at cursor,
	// Alt+wheel scales the Y axis around the cursor value
	// (up = taller graph, down = shorter), plain wheel pans
	// values (channel list over the panel), middle-drag pans.
	var graphmouseon = content_mouseon;
	if (mouse_wheel != 0 && graphmouseon && window_busy = "" && !keyboard_check(vk_shift))
	{
		// v97: Alt checked before Ctrl so AltGr (right
		// Alt, which also reports Ctrl) stretches Y
		// instead of zooming frames. Ctrl alone zooms.
		if (keyboard_check(vk_alt) || keyboard_check(vk_lalt) || keyboard_check(vk_ralt) || keyboard_check_direct(vk_lalt) || keyboard_check_direct(vk_ralt))
		{
			// Scale Y around the value under the cursor, so
			// that value stays under the mouse while the graph
			// grows/shrinks vertically. mouse_wheel is +1 down,
			// -1 up: up multiplies the shown range by 0.8
			// (taller), down by 1.25 (shorter), exact inverses.
			var oldscale = timeline_graph_scale_v;
			var newscale = clamp(oldscale * (mouse_wheel = 1 ? 1.25 : 0.8), 0.05, 20);
			var cursorfrac = clamp((ploty + ploth - mouse_y) / max(1, ploth), 0, 1);
			timeline_graph_pan_v = clamp((oldscale / newscale) * (timeline_graph_pan_v + cursorfrac - 0.5) - cursorfrac + 0.5, -1, 1)
			timeline_graph_scale_v = newscale
		}
		else if (keyboard_check(vk_control))
		{
			var gm = (mouse_wheel = 1 ? .5 : 2);
			timeline_zoom_goal = clamp(timeline_zoom_goal * gm, 0.25, 32)
			if (timeline_zoom_goal > 1)
				timeline_zoom_goal = round(timeline_zoom_goal)
			timeline.hor_scroll.value_goal = min(
				max((timeline_length * timeline_zoom_goal), (timeline_marker * timeline_zoom_goal)),
				round(timeline.hor_scroll.value + ((mouse_x - plotx + timeline.hor_scroll.value) / timeline_zoom - (mouse_x - plotx + timeline.hor_scroll.value) / timeline_zoom_goal) * timeline_zoom_goal))
		}
		else if (mouseinchannels)
			timeline_graph_chan_scroll_goal = clamp(timeline_graph_chan_scroll_goal + mouse_wheel * 48, 0, 100000)
		else
			timeline_graph_pan_v += mouse_wheel * 0.1
	}
	timeline_graph_chan_scroll_goal = clamp(timeline_graph_chan_scroll_goal, 0, max(0, chancontent - listh))
	timeline_graph_chan_scroll += (timeline_graph_chan_scroll_goal - timeline_graph_chan_scroll) * 0.35
	if (abs(timeline_graph_chan_scroll_goal - timeline_graph_chan_scroll) < 0.5)
		timeline_graph_chan_scroll = timeline_graph_chan_scroll_goal
	if (window_busy = "" && mouse_middle_pressed && graphmouseon && !toolbarmouseon)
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
				timeline_graph_chan_scroll = clamp(timeline_graph_chan_scroll - mouse_dy, 0, max(0, chancontent - listh))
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

	// Right vertical scrollbar for the value axis, in the 12px
	// strip tab_timeline reserves. The virtual content is three
	// plot heights tall: thumb centred = no pan, thumb at the
	// top = panned one full value range up (higher values),
	// thumb at the bottom = one full range down (lower values),
	// so dragging the thumb down reveals lower values like a
	// normal scrollbar. pan_v is clamped to that range and is
	// the source of truth: wheel/middle-drag pan moves the
	// thumb, dragging/page-clicking the thumb moves pan_v.
	// (Wheel over the strip is handled by the graph wheel pan
	// above; tab_timeline keeps scroll focus on the stock
	// scrollbar, so scrollbar_draw does not also wheel it.)
	timeline_graph_pan_v = clamp(timeline_graph_pan_v, -1, 1)
	var gsb = timeline_graph_ver_scroll;
	if (!(window_busy = "scrollbar" && window_focus = string(gsb)))
	{
		gsb.value = (1 - timeline_graph_pan_v) * ploth
		gsb.value_goal = gsb.value
	}
	draw_box(plotx + plotw, ploty, 12, ploth, false, c_level_middle, 1)
	scrollbar_draw(gsb, e_scroll.VERTICAL, plotx + plotw, ploty, ploth, ploth * 3)
	timeline_graph_pan_v = clamp(1 - gsb.value_goal / max(1, ploth), -1, 1)

	// Y scale (Alt+wheel) shrinks/grows every range around
	// its centre; pan is then a fraction of the SCALED range,
	// so the right scrollbar always pans one shown range each
	// way whatever the scale. Plain wheel pan still only
	// moves the graph, never stretches it.
	for (var pci = 0; pci < array_length(channels); pci++)
	{
		var pcentre = (chanlo[pci] + chanhi[pci]) / 2;
		var prange = (chanhi[pci] - chanlo[pci]) * timeline_graph_scale_v;
		chanlo[pci] = pcentre - prange / 2 + timeline_graph_pan_v * prange
		chanhi[pci] = pcentre + prange / 2 + timeline_graph_pan_v * prange
	}
	// Capture the shared range before shifting either end:
	// updating vmin first made the vmax line recompute a
	// smaller range, so plain wheel pan stretched/compressed
	// the graph vertically instead of only moving it.
	var vcentre = (vmin + vmax) / 2;
	var panrange = (vmax - vmin) * timeline_graph_scale_v;
	vmin = vcentre - panrange / 2 + timeline_graph_pan_v * panrange
	vmax = vcentre + panrange / 2 + timeline_graph_pan_v * panrange
	// Frozen per-channel ranges for a multi-drag starting
	// this frame (Normalize: each channel's own range, so
	// points stay together on screen; shared: the shared
	// range). Channels not currently plotted fall back to
	// their raw range with the same pad/scale/pan maths.
	var rangeslo = array_create(12, vmin);
	var rangeshi = array_create(12, vmax);
	if (timeline_graph_normalize)
	{
		for (var rci = 0; rci < 12; rci++)
		{
			var rlo = chanmin[rci];
			var rhi = chanmax[rci];
			if (rlo = null) { rlo = 0; rhi = 1 }
			var rpad = max(0.05, (rhi - rlo) * 0.1);
			rlo -= rpad; rhi += rpad
			var rcentre = (rlo + rhi) / 2;
			var rrange = (rhi - rlo) * timeline_graph_scale_v;
			rangeslo[rci] = rcentre - rrange / 2 + timeline_graph_pan_v * rrange
			rangeshi[rci] = rcentre + rrange / 2 + timeline_graph_pan_v * rrange
		}
		for (var rci2 = 0; rci2 < array_length(channels); rci2++)
		{
			rangeslo[channels[rci2][1] * 3 + channels[rci2][2]] = chanlo[rci2]
			rangeshi[channels[rci2][1] * 3 + channels[rci2][2]] = chanhi[rci2]
		}
	}
	// While dragging, freeze the shown range at grab time:
	// ranges recomputed from live values rescaled the graph
	// under the hand, so the point lagged below the cursor.
	if (timeline_graph_drag_kf != null && timeline_graph_drag_multi)
	{
		// Multi-drag: every channel keeps its grab-time range
		for (var mdci = 0; mdci < array_length(channels); mdci++)
		{
			var mdchan = channels[mdci][1] * 3 + channels[mdci][2];
			for (var mdi = 0; mdi < array_length(timeline_graph_drag_multi_chan); mdi++)
			{
				if (timeline_graph_drag_multi_chan[mdi] = mdchan)
				{
					chanlo[mdci] = timeline_graph_drag_multi_lo[mdi]
					chanhi[mdci] = timeline_graph_drag_multi_hi[mdi]
				}
			}
		}
		if (!timeline_graph_normalize && array_length(timeline_graph_drag_multi_lo) > 0)
		{
			vmin = timeline_graph_drag_multi_lo[0]
			vmax = timeline_graph_drag_multi_hi[0]
		}
	}
	else if (timeline_graph_drag_kf != null)
	{
		if (!timeline_graph_normalize)
		{
			vmin = timeline_graph_drag_lo
			vmax = timeline_graph_drag_hi
		}
		else
		{
			for (var dci = 0; dci < array_length(channels); dci++)
			{
				if (channels[dci][1] * 3 + channels[dci][2] = timeline_graph_drag_chan)
				{
					chanlo[dci] = timeline_graph_drag_lo
					chanhi[dci] = timeline_graph_drag_hi
				}
			}
		}
	}

	// Everything plot-shaped is clipped to the plot rect:
	// curve/handle/point values can exceed the shown range
	// (overshoot, value pan) and must not paint past the
	// timeline over the viewport or panels around it. Lines
	// are also clipped geometrically in graph_draw_line_clipped:
	// a segment starting before the left edge (frame 0 scrolled
	// under the channel list) used to fan across the list
	// because only its x was clamped, not interpolated.
	clip_begin(plotx, ploty, plotw, ploth)

	// Grid in the default keyframe area, faint so curves
	// stand out (low alpha over the plot background). Frame numbers/ticks are
	// already on the default frame bar above; vertical lines use
	// the same frame step as that ruler. Value numbers go down
	// the left of the plot, drawn over the curves at the end.
	var framestep = 5;
	if (timeline_zoom < 5) framestep = 10;
	if (timeline_zoom < 3) framestep = 50;
	if (timeline_zoom < 1) framestep = 100;
	if (timeline_zoom < 0.5) framestep = 200;
	var framefirst = max(0, floor(timeline.hor_scroll.value / timeline_zoom / framestep) * framestep);
	for (var fr = framefirst; fr * timeline_zoom - timeline.hor_scroll.value < plotw; fr += framestep)
	{
		var fx = plotx + fr * timeline_zoom - timeline.hor_scroll.value;
		if (fx < plotx)
			continue
		graph_draw_line_clipped(fx, ploty, fx, ploty + ploth, plotx, ploty, plotw, ploth, ggrid, .16)
	}
	var vallabels = [];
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
			graph_draw_line_clipped(plotx, gyy, plotx + plotw, gyy, plotx, ploty, plotw, ploth, ggrid, .26)
			var vdec = 0;
			var vtmp = vstep;
			while (vtmp < 1 && vdec < 6) { vtmp *= 10; vdec++ }
			var vpow = power(10, vdec);
			vallabels[array_length(vallabels)] = [string(round(gv * vpow) / vpow), gyy]
		}
	}
	else
	{
		// Normalize: every channel is fitted to its own range,
		// so the shared left axis is the normalized 0..1 scale
		// (0 at the bottom, 1 at the top), not raw values.
		// Pan/Y-scale shift/stretch that scale, so each label
		// shows the normalized value at its grid line: at the
		// default pan/scale these read exactly 0, .25, .5, .75, 1.
		for (var gyi = 0; gyi <= 4; gyi++)
		{
			var gyy2 = ploty + ploth - ploth * gyi / 4;
			if (gyi > 0 && gyi < 4)
				graph_draw_line_clipped(plotx, gyy2, plotx + plotw, gyy2, plotx, ploty, plotw, ploth, ggrid, .26)
			var gnorm = 0.5 + (timeline_graph_pan_v + gyi / 4 - 0.5) * timeline_graph_scale_v;
			if (abs(gnorm) < 0.005) gnorm = 0
			vallabels[array_length(vallabels)] = [string(round(gnorm * 100) / 100), gyy2]
		}
	}

	// Visible frame window (viewframe0/1, kfstart/kfend) was
	// worked out with the channel build above: segments and
	// keys outside it are never sampled or visited.

	// Curves + points + handles. Custom segments sample the same
	// graph_curve_eval_segment the animation plays; inherit
	// segments sample the stock shared transition.
	var grabkf = null, grabkf2 = null, grabtl = null, grabvid = null, grabci = -1, grabhandle = -2;
	var grabx0 = 0, grabx1 = 1, grabv0 = 0, grabv1 = 1;
	// Points/handles are small on screen, so grabbing uses a
	// generous 12px radius and the NEAREST candidate wins when
	// channels overlap (first-drawn used to win, which made the
	// wrong X/Y/Z point easy to grab). Handles get a small
	// distance penalty so a point beats its own handle when
	// both are under the mouse.
	var plotmouseon = content_mouseon && !toolbarmouseon && app_mouse_box(plotx, ploty, plotw, ploth, "place");
	var grabdist = 1000000;
	var rclickkf = null, rclickchan = -1, rclickdist = 1000000;
	var grabdx = 0, grabdy = 0;
	var hoverpoint = false;
	// anychansel/chansel were settled while building channels
	// (selected-object only), so no per-frame key rebuild here.
	// Shared-ease sample cache, one entry per segment (by end
	// key index): inherit channels all sample the same stock
	// transition, so it is worked out once and reused by up to
	// 12 channels instead of once per channel.
	var easecache = array_create(max(1, graphnkf), null);
	// Box-select: visible point screen positions are only
	// collected while a box is active or starting this
	// frame, so idle frames pay nothing for it.
	var collectpoints = timeline_graph_box_active || (mouse_left_pressed && plotmouseon && timeline_graph_drag_kf = null);
	var vispointkf = [];
	var vispointchan = [];
	var vispointx = [];
	var vispointy = [];
	// Points draw after every curve (v92), so a thick curve
	// can never cover a point square
	var pdrawx = []; var pdrawy = []; var pdrawsel = [];
	var pdrawcol = []; var pdrawalpha = []; var pdrawhover = [];
	// During a multi-drag the moving carriers are the
	// selected points on screen (originals are unkeyed for
	// detached channels), so highlight those instead
	var pointset = null;
	if (timeline_graph_drag_multi)
	{
		pointset = ds_map_create()
		for (var psi = 0; psi < array_length(timeline_graph_drag_multi_kf); psi++)
			pointset[?(string(timeline_graph_drag_multi_kf[psi]) + ":" + string(timeline_graph_drag_multi_chan[psi]))] = true
	}
	else if (array_length(timeline_graph_points_kf) > 0)
		pointset = graph_point_set()
	var boxx1 = min(timeline_graph_box_x0, mouse_x);
	var boxx2 = max(timeline_graph_box_x0, mouse_x);
	var boxy1 = min(timeline_graph_box_y0, mouse_y);
	var boxy2 = max(timeline_graph_box_y0, mouse_y);
	for (var ci2 = 0; ci2 < array_length(channels); ci2++)
	{
		var tl = channels[ci2][0];
		var axis = channels[ci2][2];
		var vid = channels[ci2][3];
		var chanidx = channels[ci2][1] * 3 + axis;
		var lo2 = timeline_graph_normalize ? chanlo[ci2] : vmin;
		var hi2 = timeline_graph_normalize ? chanhi[ci2] : vmax;
		var col = axiscolors[axis];
		var chansel = channels[ci2][4];
		var chanlocked = graph_channel_locked(tl, chanidx);
		var alpha = (!anychansel || chansel) ? 1 : .35;
		if (chanlocked)
			alpha *= .65
		// Start from the last real key before the window so the
		// segment crossing the left edge draws; flat extensions
		// only from the channel's real first/last key.
		var prevkf = chanprevkf[chanidx];
		var prevv = chanprevv[chanidx];
		var prevx = null, prevy = null;
		if (prevkf != null)
		{
			prevx = plotx + prevkf.position * timeline_zoom - timeline.hor_scroll.value
			prevy = ploty + ploth - (prevv - lo2) / (hi2 - lo2) * ploth
		}
		var firstx = null, firsty = null, lastx = null, lasty = null;
		if (chanfirstkf[chanidx] >= 0)
		{
			var ffkf = tl.keyframe_list[|chanfirstkf[chanidx]];
			firstx = plotx + ffkf.position * timeline_zoom - timeline.hor_scroll.value
			firsty = ploty + ploth - (ffkf.value[vid] - lo2) / (hi2 - lo2) * ploth
		}
		if (chanlastkf[chanidx] >= 0)
		{
			var lfkf = tl.keyframe_list[|chanlastkf[chanidx]];
			lastx = plotx + lfkf.position * timeline_zoom - timeline.hor_scroll.value
			lasty = ploty + ploth - (lfkf.value[vid] - lo2) / (hi2 - lo2) * ploth
		}
		for (var k2 = kfstart; k2 <= kfend; k2++)
		{
			var kf = tl.keyframe_list[|k2];
			// Not keyed for this channel: no point, and the
			// segment spans past it to the next keyed key
			if (!graph_curve_is_keyed(kf, chanidx))
				continue
			var v2 = kf.value[vid];
			if (!is_real(v2))
				continue
			var px = plotx + kf.position * timeline_zoom - timeline.hor_scroll.value;
			var py = ploty + ploth - (v2 - lo2) / (hi2 - lo2) * ploth;
			if (prevkf != null && kf.position >= viewframe0 && prevkf.position <= viewframe1)
			{
				var custom = graph_curve_is_custom(prevkf, chanidx);
				var chanmode = graph_curve_mode(prevkf, chanidx);
				var trans = graph_curve_transition(prevkf, chanidx);
				var seghh = null;
				if (!custom && (trans = "linear" || prevv = v2))
				{
					// Linear (or flat under any ease) is one
					// straight line: no sampling at all.
					graph_draw_line_clipped(prevx, prevy, px, py, plotx, ploty, plotw, ploth, col, alpha, graphthick)
				}
				else
				{
					// Curve resolution: samples scale with segment
					// width, capped at the setting (default 20
					// matches the old width/10, cap 20 exactly)
					var steps = clamp(ceil(abs(px - prevx) * graphres / 200), 2, graphres);
					var sx = prevx, sy = prevy;
					if (custom)
					{
						// Handles fetched once per segment and
						// reused for every sample + handle draw
						seghh = graph_curve_handles(prevkf, kf, vid)
						for (var s = 1; s <= steps; s++)
						{
							var tt = s / steps;
							var cv = graph_curve_eval_handles(prevkf, kf, vid, tt, seghh);
							var cx2 = prevx + (px - prevx) * tt;
							var cy2 = ploty + ploth - (cv - lo2) / (hi2 - lo2) * ploth;
							graph_draw_line_clipped(sx, sy, cx2, cy2, plotx, ploty, plotw, ploth, col, alpha, graphthick)
							sx = cx2; sy = cy2
						}
					}
					else
					{
						// Shared stock ease: sample once per
						// segment, reuse for every channel. Only
						// when this channel's segment really starts
						// at the previous key (a channel with null
						// values can span different keys, whose
						// transition may differ).
						var cached = (chanmode = 0 && k2 > 0 && prevkf = tl.keyframe_list[|k2 - 1]) ? easecache[k2] : null;
						if (cached = null)
						{
							var isbez = (trans = "bezier" && is_real(prevkf.value[e_value.EASE_IN_X]) && is_real(prevkf.value[e_value.EASE_IN_Y]) && is_real(prevkf.value[e_value.EASE_OUT_X]) && is_real(prevkf.value[e_value.EASE_OUT_Y]));
							var eases = array_create(steps + 1, 0);
							for (var es = 1; es <= steps; es++)
							{
								var ett = es / steps;
								eases[es] = isbez ? ease_bezier_curve([0, 0], [prevkf.value[e_value.EASE_IN_X], prevkf.value[e_value.EASE_IN_Y]], [prevkf.value[e_value.EASE_OUT_X], prevkf.value[e_value.EASE_OUT_Y]], [1, 1], ett) : ease(trans, ett)
							}
							cached = [steps, eases]
							if (chanmode = 0 && k2 > 0 && prevkf = tl.keyframe_list[|k2 - 1])
								easecache[k2] = cached
						}
						steps = cached[0]
						for (var s2 = 1; s2 <= steps; s2++)
						{
							var tt2 = s2 / steps;
							var cv2 = prevv + (v2 - prevv) * cached[1][s2];
							var cx3 = prevx + (px - prevx) * tt2;
							var cy3 = ploty + ploth - (cv2 - lo2) / (hi2 - lo2) * ploth;
							graph_draw_line_clipped(sx, sy, cx3, cy3, plotx, ploty, plotw, ploth, col, alpha, graphthick)
							sx = cx3; sy = cy3
						}
					}
				}
				// Absolute handles for THIS channel only: right
				// handle of the start key, left handle of the end
				// key. Ghost handles on inherit segments show the
				// seed positions; grabbing one makes only this
				// channel custom.
				if ((prevkf.selected || kf.selected || custom || (pointset != null && (ds_map_exists(pointset, string(prevkf) + ":" + string(chanidx)) || ds_map_exists(pointset, string(kf) + ":" + string(chanidx))))) && (!anychansel || chansel) && (chanmode != 2 || trans = "bezier"))
				{
					var hh = (seghh != null) ? seghh : graph_curve_handles(prevkf, kf, vid);
					var h1x = plotx + (prevkf.position + hh[0]) * timeline_zoom - timeline.hor_scroll.value;
					var h1y = ploty + ploth - ((prevv + hh[1]) - lo2) / (hi2 - lo2) * ploth;
					var h2x = plotx + (kf.position + hh[2]) * timeline_zoom - timeline.hor_scroll.value;
					var h2y = ploty + ploth - ((v2 + hh[3]) - lo2) / (hi2 - lo2) * ploth;
					graph_draw_line_clipped(prevx, prevy, h1x, h1y, plotx, ploty, plotw, ploth, col, .55 * alpha)
					graph_draw_line_clipped(px, py, h2x, h2y, plotx, ploty, plotw, ploth, col, .55 * alpha)
					var canhover = plotmouseon && timeline_graph_drag_kf = null && !chanlocked;
					var h1dist = canhover ? sqr(mouse_x - h1x) + sqr(mouse_y - h1y) : 1000000;
					var h2dist = canhover ? sqr(mouse_x - h2x) + sqr(mouse_y - h2y) : 1000000;
					var h1hover = canhover && h1dist <= 144 && h1x >= plotx && h1x <= plotx + plotw && h1y >= ploty && h1y <= ploty + ploth;
					var h2hover = canhover && h2dist <= 144 && h2x >= plotx && h2x <= plotx + plotw && h2y >= ploty && h2y <= ploty + ploth;
					if (h1hover || h2hover)
						hoverpoint = true
					if (h1hover)
						draw_box(h1x - 7, h1y - 7, 15, 15, true, gaccent, alpha)
					if (h2hover)
						draw_box(h2x - 7, h2y - 7, 15, 15, true, gaccent, alpha)
					if (h1x >= plotx && h1x <= plotx + plotw && h1y >= ploty && h1y <= ploty + ploth)
						draw_box(h1x - 3, h1y - 3, 7, 7, false, gtext, custom ? alpha : .6 * alpha)
					if (h2x >= plotx && h2x <= plotx + plotw && h2y >= ploty && h2y <= ploty + ploth)
						draw_box(h2x - 3, h2y - 3, 7, 7, false, gtext, custom ? alpha : .6 * alpha)
					if (mouse_left_pressed && timeline_graph_drag_kf = null && plotmouseon)
					{
						if (h1hover && h1dist + 25 < grabdist)
						{
							grabdist = h1dist + 25; grabdx = mouse_x - h1x; grabdy = mouse_y - h1y
							grabkf = prevkf; grabkf2 = kf; grabtl = tl; grabvid = vid; grabci = ci2; grabhandle = 0
							grabx0 = prevkf.position; grabx1 = kf.position; grabv0 = prevv; grabv1 = v2
						}
						if (h2hover && h2dist + 25 < grabdist)
						{
							grabdist = h2dist + 25; grabdx = mouse_x - h2x; grabdy = mouse_y - h2y
							grabkf = prevkf; grabkf2 = kf; grabtl = tl; grabvid = vid; grabci = ci2; grabhandle = 1
							grabx0 = prevkf.position; grabx1 = kf.position; grabv0 = prevv; grabv1 = v2
						}
					}
				}
			}
			if (px >= plotx && px <= plotx + plotw && py >= ploty && py <= ploty + ploth)
			{
				if (collectpoints && !chanlocked)
				{
					vispointkf[array_length(vispointkf)] = kf
					vispointchan[array_length(vispointchan)] = chanidx
					vispointx[array_length(vispointx)] = px
					vispointy[array_length(vispointy)] = py
				}
				var pdist = (plotmouseon && timeline_graph_drag_kf = null && !chanlocked) ? sqr(mouse_x - px) + sqr(mouse_y - py) : 1000000;
				var phover = pdist <= 144;
				if (phover)
					hoverpoint = true
				// Selected point, or live box preview: replace
				// shows only boxed points, Shift adds boxed to
				// the selection, Ctrl removes boxed from it
				var psel = kf.selected || (pointset != null && ds_map_exists(pointset, string(kf) + ":" + string(chanidx)));
				if (timeline_graph_box_active)
				{
					var pinbox = (px >= boxx1 && px <= boxx2 && py >= boxy1 && py <= boxy2);
					if (timeline_graph_box_mode = 0)
						psel = pinbox
					else if (timeline_graph_box_mode = 1)
						psel = psel || pinbox
					else
						psel = psel && !pinbox
				}
				if (chanlocked)
					psel = false
				pdrawx[array_length(pdrawx)] = px
				pdrawy[array_length(pdrawy)] = py
				pdrawsel[array_length(pdrawsel)] = psel
				pdrawcol[array_length(pdrawcol)] = axisdark[axis]
				pdrawalpha[array_length(pdrawalpha)] = alpha
				pdrawhover[array_length(pdrawhover)] = phover
				if (mouse_right_pressed && plotmouseon && pdist <= 144 && pdist < rclickdist)
				{
					rclickdist = pdist; rclickkf = kf; rclickchan = chanidx
				}
				if (mouse_left_pressed && timeline_graph_drag_kf = null && plotmouseon && pdist <= 144 && pdist < grabdist)
				{
					grabdist = pdist; grabdx = mouse_x - px; grabdy = mouse_y - py
					grabkf = kf; grabkf2 = null; grabtl = tl; grabvid = vid; grabci = ci2; grabhandle = -1
				}
			}
			prevx = px; prevy = py; prevkf = kf; prevv = v2
		}
		// Curves run flat past the first/last key to the plot edge
		if (firstx != null && firstx > plotx)
			graph_draw_line_clipped(plotx, firsty, min(firstx, plotx + plotw), firsty, plotx, ploty, plotw, ploth, col, alpha, graphthick)
		if (lastx != null && lastx < plotx + plotw)
			graph_draw_line_clipped(max(lastx, plotx), lasty, plotx + plotw, lasty, plotx, ploty, plotw, ploth, col, alpha, graphthick)
	}
	// Point squares last, over every curve: darker tint fill
	// with a readable border, sized past the curve thickness
	// so thickness can never block them from being visible
	for (var pdi = 0; pdi < array_length(pdrawx); pdi++)
	{
		var pdsize = clamp(max(pdrawsel[pdi] ? 9 : 7, graphthick + 5), 7, 13);
		if (pdrawhover[pdi])
			draw_box(pdrawx[pdi] - 7, pdrawy[pdi] - 7, 15, 15, true, gaccent, pdrawalpha[pdi])
		draw_box(pdrawx[pdi] - floor(pdsize / 2), pdrawy[pdi] - floor(pdsize / 2), pdsize, pdsize, false, pdrawsel[pdi] ? gaccent : pdrawcol[pdi], pdrawalpha[pdi])
		draw_box(pdrawx[pdi] - floor(pdsize / 2), pdrawy[pdi] - floor(pdsize / 2), pdsize, pdsize, true, gtext, .55 * pdrawalpha[pdi])
	}
	clip_end()

	if (hoverpoint && timeline_graph_drag_kf = null)
		mouse_cursor = cr_handpoint

	// Box-select (v90): left-drag empty plot, the stock
	// timeline gesture. Shift+drag adds, Ctrl+drag removes,
	// click empty (tiny box) clears, Esc/right-click cancels
	// without changing the selection. The rectangle uses
	// the timeline box-select look (draw_box_selection).
	if (timeline_graph_box_active)
	{
		var bx1 = clamp(min(timeline_graph_box_x0, mouse_x), plotx, plotx + plotw);
		var bx2 = clamp(max(timeline_graph_box_x0, mouse_x), plotx, plotx + plotw);
		var by1 = clamp(min(timeline_graph_box_y0, mouse_y), ploty, ploty + ploth);
		var by2 = clamp(max(timeline_graph_box_y0, mouse_y), ploty, ploty + ploth);
		if (bx2 > bx1 && by2 > by1)
			draw_box_selection(bx1, by1, bx2 - bx1, by2 - by1)
		if (keyboard_check_pressed(vk_escape) || mouse_right_pressed)
		{
			timeline_graph_box_active = false
			if (mouse_right_pressed)
				timeline_graph_swallow_rclick = true
			else
				app_mouse_clear()
			if (window_busy = "timelinegraphbox")
				window_busy = ""
		}
		else if (!mouse_left)
		{
			timeline_graph_box_active = false
			if (window_busy = "timelinegraphbox")
				window_busy = ""
			if (abs(mouse_x - timeline_graph_box_x0) < 4 && abs(mouse_y - timeline_graph_box_y0) < 4)
			{
				// Click empty plot: clear the point selection
				if (timeline_graph_box_mode = 0)
				{
					graph_points_clear()
					graph_points_sync(true)
				}
			}
			else if (timeline_graph_box_mode = 0)
			{
				graph_points_clear()
				for (var bpi = 0; bpi < array_length(vispointkf); bpi++)
				{
					if (vispointx[bpi] >= bx1 && vispointx[bpi] <= bx2 && vispointy[bpi] >= by1 && vispointy[bpi] <= by2 &&
						graph_point_index(vispointkf[bpi], vispointchan[bpi]) < 0)
					{
						timeline_graph_points_kf[array_length(timeline_graph_points_kf)] = vispointkf[bpi]
						timeline_graph_points_chan[array_length(timeline_graph_points_chan)] = vispointchan[bpi]
					}
				}
				graph_points_sync(true)
			}
			else if (timeline_graph_box_mode = 1)
			{
				for (var bpi2 = 0; bpi2 < array_length(vispointkf); bpi2++)
				{
					if (vispointx[bpi2] >= bx1 && vispointx[bpi2] <= bx2 && vispointy[bpi2] >= by1 && vispointy[bpi2] <= by2 &&
						graph_point_index(vispointkf[bpi2], vispointchan[bpi2]) < 0)
					{
						timeline_graph_points_kf[array_length(timeline_graph_points_kf)] = vispointkf[bpi2]
						timeline_graph_points_chan[array_length(timeline_graph_points_chan)] = vispointchan[bpi2]
					}
				}
				graph_points_sync(false)
			}
			else
			{
				for (var bpi3 = 0; bpi3 < array_length(vispointkf); bpi3++)
				{
					if (vispointx[bpi3] >= bx1 && vispointx[bpi3] <= bx2 && vispointy[bpi3] >= by1 && vispointy[bpi3] <= by2)
					{
						var bridx = graph_point_index(vispointkf[bpi3], vispointchan[bpi3]);
						if (bridx >= 0)
						{
							var bkeptkf = [];
							var bkeptchan = [];
							for (var bki = 0; bki < array_length(timeline_graph_points_kf); bki++)
							{
								if (bki = bridx)
									continue
								bkeptkf[array_length(bkeptkf)] = timeline_graph_points_kf[bki]
								bkeptchan[array_length(bkeptchan)] = timeline_graph_points_chan[bki]
							}
							timeline_graph_points_kf = bkeptkf
							timeline_graph_points_chan = bkeptchan
						}
					}
				}
				graph_points_sync(false)
			}
			app_mouse_clear()
		}
	}
	else if (grabkf = null && timeline_graph_drag_kf = null && mouse_left_pressed && plotmouseon && window_busy = "")
	{
		timeline_graph_box_active = true
		timeline_graph_box_x0 = mouse_x
		timeline_graph_box_y0 = mouse_y
		timeline_graph_box_mode = keyboard_check(vk_shift) ? 1 : (keyboard_check(vk_control) ? 2 : 0)
		window_busy = "timelinegraphbox"
		window_focus = "timeline"
	}

	// G grab (v90): points selected + mouse over the plot,
	// G grabs the whole selection; mouse moves it, click
	// confirms, Esc/right-click restores. The viewport
	// modal move is gated off in app_update_keyboard while
	// this is ready, so G here never moves the object.
	if (grabkf = null && !timeline_graph_box_active && timeline_graph_drag_kf = null &&
		keyboard_check_pressed(ord("G")) && !keyboard_check(vk_control) && !keyboard_check(vk_alt) && !keyboard_check(vk_shift) &&
		graph_points_g_ready() && instance_exists(tl_edit))
	{
		if (graph_multi_drag_start(tl_edit, rangeslo, rangeshi, true))
		{
			window_busy = "timelinegraphdrag"
			window_focus = "timeline"
			timeline_graph_drag_chan = timeline_graph_drag_multi_chan[0]
			timeline_graph_drag_vid = timeline_graph_drag_multi_vid[0]
			timeline_graph_drag_lo = timeline_graph_drag_multi_lo[0]
			timeline_graph_drag_hi = timeline_graph_drag_multi_hi[0]
		}
	}

	// Start a drag: snapshot old values for one undo entry, freeze
	// the channel range so the point tracks the mouse exactly.
	if (grabkf != null && grabhandle = -1 && keyboard_check(vk_shift))
	{
		// Shift+click a point toggles it in/out of the
		// selection without starting a drag
		graph_points_toggle(grabkf, channels[grabci][1] * 3 + channels[grabci][2])
		grabkf = null
		app_mouse_clear()
	}
	else if (grabkf != null && grabhandle = -1 && array_length(timeline_graph_points_kf) > 1 &&
		graph_point_selected(grabkf, channels[grabci][1] * 3 + channels[grabci][2]))
	{
		// Grabbing a selected point drags every selected
		// point together (v90 multi-drag)
		if (graph_multi_drag_start(grabtl, rangeslo, rangeshi, false))
		{
			window_busy = "timelinegraphdrag"
			window_focus = "timeline"
			timeline_graph_drag_chan = channels[grabci][1] * 3 + channels[grabci][2]
			timeline_graph_drag_vid = grabvid
			timeline_graph_drag_lo = rangeslo[timeline_graph_drag_chan]
			timeline_graph_drag_hi = rangeshi[timeline_graph_drag_chan]
			var grabpidx = graph_point_index(grabkf, timeline_graph_drag_chan);
			if (grabpidx >= 0)
				timeline_graph_drag_kf = timeline_graph_drag_multi_kf[grabpidx]
		}
		grabkf = null
	}
	if (grabkf != null)
	{
		window_busy = "timelinegraphdrag" // wheel/toolbar must not fight the drag
		timeline_graph_drag_seeded = false
		timeline_graph_drag_mx = mouse_x
		timeline_graph_drag_my = mouse_y
		timeline_graph_drag_kf = grabkf
		timeline_graph_drag_kf2 = grabkf2
		timeline_graph_drag_tl = grabtl
		timeline_graph_drag_vid = grabvid
		timeline_graph_drag_chan = channels[grabci][1] * 3 + channels[grabci][2]
		timeline_graph_drag_handle = grabhandle
		timeline_graph_drag_x0 = grabx0
		timeline_graph_drag_x1 = grabx1
		timeline_graph_drag_v0 = grabv0
		timeline_graph_drag_v1 = grabv1
		timeline_graph_drag_lo = timeline_graph_normalize ? chanlo[grabci] : vmin
		timeline_graph_drag_dx = grabdx
		timeline_graph_drag_dy = grabdy
		timeline_graph_drag_hi = timeline_graph_normalize ? chanhi[grabci] : vmax
		var gbase = graph_curve_base(timeline_graph_drag_chan);
		var gidx = ds_list_find_index(grabtl.keyframe_list, grabkf);
		if (grabhandle = -1)
		{
			// Point drag moves the key in X and Y together.
			// Mine-imator keyframes are shared by every
			// channel, so moving the whole keyframe in X
			// also moved every other channel's key on the
			// same frame. When other channels are keyed
			// here, detach the grabbed channel onto its own
			// carrier keyframe first: only that channel
			// moves in X, the other keys stay on their
			// frame, and release merges the carrier back
			// if it lands on an existing frame. Bounds are
			// the channel's own neighbouring keys. With no
			// other channel keyed, the whole keyframe moves
			// as before, clamped between its neighbours so
			// list order (and undo index) holds; -1 in the
			// undo snapshot means keyframe position.
			timeline_graph_drag_detach = graph_curve_other_keyed(grabkf, timeline_graph_drag_chan)
			timeline_graph_drag_orig_kf = grabkf
			timeline_graph_drag_orig_pos = grabkf.position
			timeline_graph_drag_orig_val = grabkf.value[grabvid]
			if (timeline_graph_drag_detach)
			{
				timeline_graph_drag_snapshot = graph_curve_snapshot(grabtl)
				timeline_graph_drag_min_pos = 0
				timeline_graph_drag_max_pos = 1000000
				for (var dk = 0; dk < ds_list_size(grabtl.keyframe_list); dk++)
				{
					var dkf = grabtl.keyframe_list[|dk];
					if (dkf = grabkf || !graph_curve_is_keyed(dkf, timeline_graph_drag_chan))
						continue
					if (dkf.position < grabkf.position)
						timeline_graph_drag_min_pos = max(timeline_graph_drag_min_pos, dkf.position + 1)
					else if (dkf.position > grabkf.position)
						timeline_graph_drag_max_pos = min(timeline_graph_drag_max_pos, dkf.position - 1)
				}
				if (timeline_graph_drag_max_pos < timeline_graph_drag_min_pos)
				{
					timeline_graph_drag_min_pos = grabkf.position
					timeline_graph_drag_max_pos = grabkf.position
				}
				timeline_graph_drag_kf = graph_curve_detach_channel(grabtl, grabkf, timeline_graph_drag_chan)
				timeline_graph_drag_old = []
			}
			else
			{
				timeline_graph_drag_snapshot = -1
				timeline_graph_drag_min_pos = (gidx > 0) ? grabtl.keyframe_list[|gidx - 1].position + 1 : 0
				timeline_graph_drag_max_pos = (gidx + 1 < ds_list_size(grabtl.keyframe_list)) ? grabtl.keyframe_list[|gidx + 1].position - 1 : 1000000
				if (timeline_graph_drag_max_pos < timeline_graph_drag_min_pos)
				{
					timeline_graph_drag_min_pos = grabkf.position
					timeline_graph_drag_max_pos = grabkf.position
				}
				timeline_graph_drag_old = [[gidx, -1, grabkf.position], [gidx, grabvid, grabkf.value[grabvid]]]
			}
		}
		else
		{
			var gidx2 = ds_list_find_index(grabtl.keyframe_list, grabkf2);
			timeline_graph_drag_old = [
				[gidx, gbase, grabkf.value[gbase]],
				[gidx, gbase + 1, grabkf.value[gbase + 1]],
				[gidx, gbase + 2, grabkf.value[gbase + 2]],
				[gidx2, gbase + 3, grabkf2.value[gbase + 3]],
				[gidx2, gbase + 4, grabkf2.value[gbase + 4]]
			]
			// Seeding is deferred until the mouse actually
			// moves (drag branch): merely clicking a ghost
			// handle used to convert the easing shape.
		}
		action_tl_keyframe_select_single(grabtl, timeline_graph_drag_kf)
		// keep channel + point selection in sync with the
		// grabbed point/handle (grabbing an unselected point
		// makes it the only selection, as before)
		ds_map_clear(timeline_graph_channel_selected)
		timeline_graph_channel_selected[?(string(grabtl) + ":" + string(channels[grabci][1]) + ":" + string(channels[grabci][2]))] = true
		graph_points_set_single(timeline_graph_drag_detach ? timeline_graph_drag_kf : ((grabhandle = 1 && grabkf2 != null) ? grabkf2 : grabkf), channels[grabci][1] * 3 + channels[grabci][2])
	}

	// Dragging: point moves its keyframe in X (frame) and
	// Y (value) together, handle edits this channel's
	// absolute handle offset (frames, value) from its keyframe.
	if (timeline_graph_drag_kf != null && timeline_graph_drag_multi)
	{
		// Multi-drag / G grab: Esc or right-click restores
		// everything (and must not open the transition
		// menu); mouse drag finishes on release, G grab
		// finishes on click. Live curve / motion path
		// behave exactly like the single-point drag.
		mouse_cursor = cr_size_all
		if (keyboard_check_pressed(vk_escape) || mouse_right_pressed)
		{
			if (mouse_right_pressed)
				timeline_graph_swallow_rclick = true
			graph_multi_drag_cancel()
			if (instance_exists(tl_edit))
			{
				with (tl_edit)
					tl_update_values()
				tl_update_matrix()
				render_samples = -1
			}
			if (!mouse_right_pressed)
				app_mouse_clear()
		}
		else if ((timeline_graph_drag_grab && mouse_left_pressed) || (!timeline_graph_drag_grab && !mouse_left))
		{
			var multidragtl = timeline_graph_drag_tl;
			graph_multi_drag_finish()
			if (instance_exists(multidragtl))
			{
				with (multidragtl)
					tl_update_values()
				tl_update_matrix()
				render_samples = -1
			}
			app_mouse_clear()
		}
		else if (instance_exists(timeline_graph_drag_tl))
		{
			if (timeline_graph_drag_seeded || abs(mouse_x - timeline_graph_drag_mx) + abs(mouse_y - timeline_graph_drag_my) > 3)
			{
				timeline_graph_drag_seeded = true
				graph_multi_drag_apply(ploth, timeline_zoom)
				project_changed = true
				render_samples = -1
				if (setting_graph_live_curve)
				{
					with (timeline_graph_drag_tl)
						tl_update_values()
					tl_update_matrix()
					if (!setting_motion_path_freeze_drag)
						scene_edit_invalidate()
				}
			}
		}
	}
	else if (timeline_graph_drag_kf != null)
	{
		mouse_cursor = (timeline_graph_drag_handle >= 0) ? cr_handpoint : cr_size_all
		if (mouse_left && instance_exists(timeline_graph_drag_kf) && instance_exists(timeline_graph_drag_tl))
		{
		  if (timeline_graph_drag_seeded || abs(mouse_x - timeline_graph_drag_mx) + abs(mouse_y - timeline_graph_drag_my) > 3)
		  {
			if (!timeline_graph_drag_seeded)
			{
				timeline_graph_drag_seeded = true
				if (timeline_graph_drag_handle >= 0 && instance_exists(timeline_graph_drag_kf2))
					graph_curve_seed(timeline_graph_drag_kf, timeline_graph_drag_kf2, timeline_graph_drag_vid)
			}
			var dlo = timeline_graph_drag_lo;
			var dhi = timeline_graph_drag_hi;
			var mval = dlo + (ploty + ploth - (mouse_y - timeline_graph_drag_dy)) / ploth * (dhi - dlo);
			if (timeline_graph_drag_handle = -1)
			{
				var mframe = round((mouse_x - timeline_graph_drag_dx - plotx + timeline.hor_scroll.value) / max(0.001, timeline_zoom));
				timeline_graph_drag_kf.position = clamp(mframe, timeline_graph_drag_min_pos, timeline_graph_drag_max_pos)
				timeline_graph_drag_kf.value[timeline_graph_drag_vid] = mval
				if (timeline_graph_drag_detach)
					graph_curve_sort_keyframes(timeline_graph_drag_tl)
				tl_update_length()
			}
			else if (instance_exists(timeline_graph_drag_kf2))
			{
				var hframe = (mouse_x - timeline_graph_drag_dx - plotx + timeline.hor_scroll.value) / max(0.001, timeline_zoom);
				var seglen = max(0.001, timeline_graph_drag_x1 - timeline_graph_drag_x0);
				var dbase = graph_curve_base(timeline_graph_drag_chan);
				if (timeline_graph_drag_handle = 0)
				{
					timeline_graph_drag_kf.value[dbase + 1] = clamp(hframe - timeline_graph_drag_x0, 0, seglen)
					timeline_graph_drag_kf.value[dbase + 2] = mval - timeline_graph_drag_v0
				}
				else
				{
					timeline_graph_drag_kf2.value[dbase + 3] = clamp(hframe - timeline_graph_drag_x1, -seglen, 0)
					timeline_graph_drag_kf2.value[dbase + 4] = mval - timeline_graph_drag_v1
				}
			}
			project_changed = true
			render_samples = -1
			// Live curve: the viewport object follows the drag
			// in real time (values + matrices, children follow
			// through tl_update_matrix). Off: the curve still
			// tracks the mouse, but the pose only updates on
			// release below, which is faster on big rigs.
			if (setting_graph_live_curve)
			{
				with (timeline_graph_drag_tl)
					tl_update_values()
				tl_update_matrix()
				// Live motion path too: bump the edit revision
				// so the path resamples with the curve, unless
				// Freeze motion path while dragging is on
				// (then view_update_surface defers and the
				// path updates once on release, FPS-safe)
				if (!setting_motion_path_freeze_drag)
					scene_edit_invalidate()
			}
		  }
		}
		else
		{
			// Release: one undo entry if anything actually changed
			if (timeline_graph_drag_detach && instance_exists(timeline_graph_drag_tl) && instance_exists(timeline_graph_drag_kf))
			{
				var dragchanged = (timeline_graph_drag_kf.position != timeline_graph_drag_orig_pos ||
					timeline_graph_drag_kf.value[timeline_graph_drag_vid] != timeline_graph_drag_orig_val);
				var mergedkf = graph_curve_merge_channel(timeline_graph_drag_tl, timeline_graph_drag_kf, timeline_graph_drag_orig_kf, timeline_graph_drag_chan);
				graph_curve_sort_keyframes(timeline_graph_drag_tl)
				with (obj_keyframe)
					selected = false
				timeline_graph_drag_tl.keyframe_select = null
				timeline_graph_drag_tl.keyframe_select_amount = 0
				tl_keyframe_select(mergedkf)
				graph_points_set_single(mergedkf, timeline_graph_drag_chan)
				if (dragchanged)
					action_graph_snapshot_edit(timeline_graph_drag_tl, timeline_graph_drag_snapshot)
				timeline_graph_drag_detach = false
				timeline_graph_drag_orig_kf = null
				timeline_graph_drag_snapshot = -1
			}
			else if (instance_exists(timeline_graph_drag_tl))
			{
				var changed = false;
				for (var oi = 0; oi < array_length(timeline_graph_drag_old); oi++)
				{
					var okf = timeline_graph_drag_tl.keyframe_list[|timeline_graph_drag_old[oi][0]];
					if (instance_exists(okf) && ((timeline_graph_drag_old[oi][1] < 0 && okf.position != timeline_graph_drag_old[oi][2]) ||
						(timeline_graph_drag_old[oi][1] >= 0 && okf.value[timeline_graph_drag_old[oi][1]] != timeline_graph_drag_old[oi][2])))
						changed = true
				}
				if (changed)
					action_graph_kf_edit(timeline_graph_drag_tl, timeline_graph_drag_old)
			}
			// Release applies the pose either way, so Live
			// curve off still lands exactly where it was let go
			if (instance_exists(timeline_graph_drag_tl))
			{
				with (timeline_graph_drag_tl)
					tl_update_values()
				tl_update_matrix()
				render_samples = -1
			}
			// Central cleanup, happy path or not: stale detach
			// state must never leak into the next drag
			timeline_graph_drag_detach = false
			timeline_graph_drag_orig_kf = null
			if (is_real(timeline_graph_drag_snapshot) && timeline_graph_drag_snapshot >= 0 && ds_exists(timeline_graph_drag_snapshot, ds_type_list))
			{
				for (var sdi = 0; sdi < ds_list_size(timeline_graph_drag_snapshot); sdi++)
					ds_list_destroy(timeline_graph_drag_snapshot[|sdi])
				ds_list_destroy(timeline_graph_drag_snapshot)
			}
			timeline_graph_drag_snapshot = -1
			timeline_graph_drag_kf = null
			timeline_graph_drag_kf2 = null
			timeline_graph_drag_tl = null
			if (window_busy = "timelinegraphdrag")
				window_busy = ""
		}
	}

	// Auto (Auto Clamped): absolute handles for the selected
	// channel only, slope from neighbouring keys, flat where
	// direction reverses, clamped so it cannot overshoot.
	if (timeline_graph_auto_pending)
	{
		timeline_graph_auto_pending = false
		var autooldall = [];
		var autotl = null;
		var autochanged = false;
		for (var aci = 0; aci < array_length(channels); aci++)
		{
			var atl = channels[aci][0];
			var avid = channels[aci][3];
			if (!channels[aci][4] || graph_channel_locked(channels[aci][0], channels[aci][1] * 3 + channels[aci][2]))
				continue
			var abase = graph_curve_base(channels[aci][1] * 3 + channels[aci][2]);
			var nk = ds_list_size(atl.keyframe_list);
			// Snapshot for one undo entry
			var aold = [];
			for (var sk = 0; sk < nk; sk++)
			{
				var skf = atl.keyframe_list[|sk];
				for (var sf = 0; sf < 5; sf++)
					aold[array_length(aold)] = [sk, abase + sf, skf.value[abase + sf]]
			}
			// Only this channel's keyed keyframes take part:
			// an unkeyed keyframe (inserted for another
			// channel) is not a key on this curve.
			var achan = channels[aci][1] * 3 + channels[aci][2];
			var akeys = [];
			for (var kk = 0; kk < nk; kk++)
			{
				var kkf = atl.keyframe_list[|kk];
				if (graph_curve_is_keyed(kkf, achan) && is_real(kkf.value[avid]))
					akeys[array_length(akeys)] = kkf
			}
			for (var ak = 0; ak < array_length(akeys) - 1; ak++)
			{
				var akf = akeys[ak];
				var akf1 = akeys[ak + 1];
				var alen = akf1.position - akf.position;
				if (alen <= 0)
					continue
				// Slope at each end key
				var slope0 = (akf1.value[avid] - akf.value[avid]) / alen;
				var slope1 = slope0;
				if (ak > 0 && akf.position > akeys[ak - 1].position)
				{
					var spre = (akf.value[avid] - akeys[ak - 1].value[avid]) / (akf.position - akeys[ak - 1].position);
					slope0 = (spre * slope0 <= 0) ? 0 : sign(slope0) * min((abs(spre) + abs(slope0)) / 2, 3 * min(abs(spre), abs(slope0)))
				}
				if (ak + 2 < array_length(akeys) && akeys[ak + 2].position > akf1.position)
				{
					var spost = (akeys[ak + 2].value[avid] - akf1.value[avid]) / (akeys[ak + 2].position - akf1.position);
					slope1 = (spost * slope1 <= 0) ? 0 : sign(slope1) * min((abs(spost) + abs(slope1)) / 2, 3 * min(abs(spost), abs(slope1)))
				}
				akf.value[abase] = 1
				akf.value[abase + 1] = alen / 3
				akf.value[abase + 2] = slope0 * alen / 3
				akf1.value[abase + 3] = -alen / 3
				akf1.value[abase + 4] = -slope1 * alen / 3
			}
			for (var ao = 0; ao < array_length(aold); ao++)
			{
				autooldall[array_length(autooldall)] = aold[ao]
				if (atl.keyframe_list[|aold[ao][0]].value[aold[ao][1]] != aold[ao][2])
					autochanged = true
			}
			autotl = atl
			with (atl) tl_update_values()
		}
		if (autochanged && autotl != null)
		{
			action_graph_kf_edit(autotl, autooldall) // one undo entry for all channels
			project_changed = true
			render_samples = -1
			tl_update_matrix()
		}
	}

	// Right-click in the plot opens the transition menu for
	// the selected channel on the selected keyframe only
	// (per-channel interpolation, see action_tl_frame_transition).
	// No selected channel/key: no menu, nothing changes.
	if (rclickkf != null && instance_exists(rclickkf) && instance_exists(tl_edit) && !timeline_graph_swallow_rclick)
	{
		// Right-click selects the clicked point/channel first,
		// so the transition menu edits that key, not the old
		// one. Right-clicking a point inside a multi
		// selection keeps the whole selection, and the menu
		// then applies per selected point.
		if (!(array_length(timeline_graph_points_kf) > 1 && graph_point_selected(rclickkf, rclickchan)))
		{
			action_tl_keyframe_select_single(tl_edit, rclickkf)
			ds_map_clear(timeline_graph_channel_selected)
			timeline_graph_channel_selected[?(string(tl_edit) + ":" + string(rclickchan div 3) + ":" + string(rclickchan mod 3))] = true
			graph_points_set_single(rclickkf, rclickchan)
		}
	}
	if (pointset != null)
		ds_map_destroy(pointset)
	if (!timeline_graph_swallow_rclick && mouse_right_released && content_mouseon && !toolbarmouseon && app_mouse_box(plotx, ploty, plotw, ploth, "place") &&
		timeline_settings_keyframes && instance_exists(tl_edit) && tl_edit.keyframe_select != null &&
		array_length(graph_curve_selected_channels()) > 0)
	{
		menu_settings_set(mouse_x, mouse_y, "timelinelkeyframetransitions", 0)
		settings_menu_script = menu_settings_transitions
		settings_menu_w = 244
		settings_menu_h = 438
		settings_menu_quick = true
		if (settings_menu_y + settings_menu_h + 32 > window_height)
			settings_menu_y = (window_height - (settings_menu_h + 32))
	}

	if (mouse_right_released)
		timeline_graph_swallow_rclick = false

	// Drag readout (v92): while dragging a point/handle or
	// G-grabbing, a small label by the dragged point shows
	// frame + channel + real value (Normalize still shows
	// the real value, not 0..1). Only while dragging, so no
	// idle cost. Flips side near plot edges, clamped inside.
	if (timeline_graph_drag_kf != null && instance_exists(timeline_graph_drag_kf) && timeline_graph_drag_chan >= 0)
	{
		var rdframe = timeline_graph_drag_kf.position;
		var rdvalue = timeline_graph_drag_kf.value[timeline_graph_drag_vid];
		if (timeline_graph_drag_handle = 0)
		{
			var rdbase = graph_curve_base(timeline_graph_drag_chan);
			rdframe = timeline_graph_drag_x0 + timeline_graph_drag_kf.value[rdbase + 1]
			rdvalue = timeline_graph_drag_v0 + timeline_graph_drag_kf.value[rdbase + 2]
		}
		else if (timeline_graph_drag_handle = 1 && instance_exists(timeline_graph_drag_kf2))
		{
			var rdbase2 = graph_curve_base(timeline_graph_drag_chan);
			rdframe = timeline_graph_drag_x1 + timeline_graph_drag_kf2.value[rdbase2 + 3]
			rdvalue = timeline_graph_drag_v1 + timeline_graph_drag_kf2.value[rdbase2 + 4]
		}
		if (is_real(rdvalue))
		{
			var rdrange = abs(timeline_graph_drag_hi - timeline_graph_drag_lo);
			var rddec = (rdrange >= 100) ? 0 : ((rdrange >= 10) ? 1 : ((rdrange >= 1) ? 2 : 3));
			var rdtext = text_get("timelineframe", string(round(rdframe))) + "  " +
				text_get(groupkeys[timeline_graph_drag_chan div 3]) + " " + axisnames[timeline_graph_drag_chan mod 3] +
				"  " + string_format(rdvalue, 0, rddec);
			if (timeline_graph_drag_multi && array_length(timeline_graph_drag_multi_kf) > 1)
				rdtext += "  +" + string(array_length(timeline_graph_drag_multi_kf) - 1) + " more"
			var rdpx = plotx + rdframe * timeline_zoom - timeline.hor_scroll.value;
			var rdpy = ploty + ploth - (rdvalue - timeline_graph_drag_lo) / max(0.001, timeline_graph_drag_hi - timeline_graph_drag_lo) * ploth;
			draw_set_font(font_caption)
			var rdw = string_width(rdtext) + 12;
			var rdh = 18;
			var rdx = (rdpx + 12 + rdw <= plotx + plotw) ? rdpx + 12 : rdpx - 12 - rdw;
			var rdy = (rdpy - rdh - 8 >= ploty) ? rdpy - rdh - 8 : rdpy + 12;
			rdx = clamp(rdx, plotx + 2, max(plotx + 2, plotx + plotw - rdw - 2))
			rdy = clamp(rdy, ploty + 2, max(ploty + 2, ploty + ploth - rdh - 2))
			clip_begin(plotx, ploty, plotw, ploth)
			draw_box(rdx, rdy, rdw, rdh, false, c_level_middle, .92)
			draw_box(rdx, rdy, rdw, rdh, true, gaccent, .8)
			draw_label(rdtext, rdx + 6, rdy + rdh / 2, fa_left, fa_middle, gtext, 1, font_caption)
			clip_end()
		}
	}

	// Value numbers down the left of the plot, over the curves
	// so they stay readable. Playhead and ruler clicks are the
	// default timeline marker/bar, already drawn by tab_timeline.
	clip_begin(plotx, ploty, plotw, ploth)
	draw_set_font(font_caption)
	for (var vi = 0; vi < array_length(vallabels); vi++)
	{
		var vtext = vallabels[vi][0];
		var vy = clamp(vallabels[vi][1], ploty + 7, ploty + ploth - 7);
		draw_box(plotx + 2, vy - 7, string_width(vtext) + 6, 14, false, c_level_middle, .85)
		draw_label(vtext, plotx + 5, vy, fa_left, fa_middle, gdim, 1, font_caption)
	}
	clip_end()

	// Icon toolbar inside the top-right of the curve space,
	// below the frame ruler, transparent background:
	// bake, normalize, auto, fit, pop. The Bake icon replaces
	// the old question-mark help icon: a normal keyframe
	// diamond with a diagonal alpha-mask cut across it. Like
	// Normalize it is the normal icon colour when inactive
	// and switches to the accent colour while selected (its
	// Range/Step dropdown open).
	var ix = bakeiconx;
	tip_set(text_get("timelinegraphbaketip"), ix, toolbary, 24, 24)
	var bakehover = content_mouseon && timeline_graph_drag_kf = null && !timeline_graph_box_active && app_mouse_box(ix, toolbary, iconbox, iconbox, "place");
	if (bakehover)
		mouse_cursor = cr_handpoint
	if (timeline_graph_bake_open)
		draw_box(ix, toolbary, iconbox, iconbox, false, c_accent_overlay, a_accent_overlay)
	else if (bakehover)
		draw_box(ix, toolbary, iconbox, iconbox, false, c_overlay, a_overlay)
	var bakeiconcolor = timeline_graph_bake_open ? c_accent : (bakehover ? c_text_main : c_text_secondary);
	// Same alpha the stock draw_button_icon neighbours use:
	// a_text_secondary inactive, a_text_main on hover,
	// a_accent while open. Hardcoding alpha 1 made this
	// custom diamond brighter than Normalize/Auto/Fit/Pop.
	var bakeiconalpha = timeline_graph_bake_open ? a_accent : (bakehover ? a_text_main : a_text_secondary);
	// Centre snapped to whole pixels (v96): iconbox is
	// 19 at 80% UI scale, so the unsnapped centre sits on
	// a half pixel and the native sprite texels land
	// between screen pixels, softening the diamond.
	var bakecx = round(ix + iconbox / 2), bakecy = round(toolbary + iconbox / 2);
	// Stock filled-keyframe sprite through the exact draw
	// path the Normalize/Auto/Fit/Pop neighbours use
	// (draw_button_icon: spr_icons frame at box centre,
	// scale 1), so the diamond has the same native 24x24
	// resolution and filtering as theirs.
	draw_image(spr_icons, icons.KEYFRAME_FILLED, bakecx, bakecy, 1, 1, bakeiconcolor, bakeiconalpha)
	// Diagonal cut (v96): pixel-stepped whole-pixel
	// squares, only inside the diamond. The old cut was
	// one width-3 rotated rectangle in the opaque plot
	// colour: its diagonal edges anti-aliased into a
	// soft fringe, its endpoints were rounded separately
	// from the fractional sprite centre so the line sat
	// half a pixel off the diamond, and since v94 made
	// the toolbar transparent its ends painted an opaque
	// slash over the grid/curves outside the diamond.
	// Stepped 2x2 squares on the snapped centre have
	// axis-aligned integer edges (no fringe), stay aligned
	// with the sprite, and stop at the diamond edge.
	var bakecutcolor = c_level_middle;
	if (timeline_graph_bake_open)
		bakecutcolor = merge_color(c_level_middle, c_accent_overlay, a_accent_overlay)
	else if (bakehover)
		bakecutcolor = merge_color(c_level_middle, c_overlay, a_overlay)
	for (var bakedx = -4; bakedx <= 4; bakedx++)
	{
		var bakedy = round(-bakedx * 5 / 7);
		draw_box(bakecx + bakedx - 1, bakecy + bakedy - 1, 2, 2, false, bakecutcolor, 1)
	}
	if (bakehover && mouse_left_released)
	{
		timeline_graph_bake_open = !timeline_graph_bake_open
		if (!timeline_graph_bake_open)
		{
			for (var bfi = 0; bfi < 3; bfi++)
				if (window_focus = string(timeline_graph_bake_tbx[bfi]))
					window_focus = ""
		}
		app_mouse_clear()
	}
	ix += iconstep
	if (draw_button_icon("timelinegraphnormalize", ix, toolbary, 24, 24, timeline_graph_normalize, icons.EASE_IN_OUT, null, false, "timelinegraphnormalizetip"))
		timeline_graph_normalize = !timeline_graph_normalize
	ix += iconstep
	if (draw_button_icon("timelinegraphauto", ix, toolbary, 24, 24, false, icons.EASE_CUSTOM, null, false, "timelinegraphautotip"))
		timeline_graph_auto_pending = true
	ix += iconstep
	if (draw_button_icon("timelinegraphfit", ix, toolbary, 24, 24, false, icons.MAXIMIZE, null, false, "timelinegraphfittip"))
	{
		timeline_graph_pan_v = 0
		timeline_graph_scale_v = 1
		timeline_graph_chan_scroll = 0
		timeline_graph_chan_scroll_goal = 0
		timeline.hor_scroll.value = 0
		timeline.hor_scroll.value_goal = 0
		if (timeline_length > 0)
			timeline_zoom_goal = clamp(plotw / max(1, timeline_length), 0.25, 32)
	}
	ix += iconstep
	// Expand (Pop): Brooks picked four diagonal arrows out.
	// No stock sprite matches (MAXIMIZE is two arrows, MOVE
	// is cardinal), so clean vector arrows snapped to whole
	// pixels in the same 24px box: crisp at 80% UI scale
	// like the v87 Bake sprite, no half-pixel blur. Colour
	// states mirror the neighbours/Bake exactly: dim
	// secondary inactive, brighter main on hover, accent
	// while expanded; soft hover/active overlay only, the
	// row background stays transparent over the curves.
	// Function unchanged: expand plot full width hiding
	// channels/search, click again to restore.
	tip_set(text_get("timelinegraphpoptip"), ix, toolbary, 24, 24)
	var pophover = content_mouseon && timeline_graph_drag_kf = null && !timeline_graph_box_active && app_mouse_box(ix, toolbary, iconbox, iconbox, "place");
	if (pophover)
		mouse_cursor = cr_handpoint
	if (timeline_graph_fullscreen)
		draw_box(ix, toolbary, iconbox, iconbox, false, c_accent_overlay, a_accent_overlay)
	else if (pophover)
		draw_box(ix, toolbary, iconbox, iconbox, false, c_overlay, a_overlay)
	var popcolor = timeline_graph_fullscreen ? c_accent : (pophover ? c_text_main : c_text_secondary);
	var popalpha = timeline_graph_fullscreen ? a_accent : (pophover ? a_text_main : a_text_secondary);
	var popcx = round(ix + iconbox / 2), popcy = round(toolbary + iconbox / 2);
	var popalphasave = draw_get_alpha();
	draw_set_alpha(popalphasave * popalpha)
	for (var popq = 0; popq < 4; popq++)
	{
		var popsx = (popq = 1 || popq = 2) ? 1 : -1;
		var popsy = (popq >= 2) ? 1 : -1;
		var poptx = popcx + popsx * 7, popty = popcy + popsy * 7;
		draw_line_width_color(popcx + popsx * 3, popcy + popsy * 3, poptx, popty, 2, popcolor, popcolor)
		draw_line_width_color(poptx, popty, poptx - popsx * 4, popty, 2, popcolor, popcolor)
		draw_line_width_color(poptx, popty, poptx, popty - popsy * 4, 2, popcolor, popcolor)
	}
	draw_set_alpha(popalphasave)
	if (pophover && mouse_left_released)
	{
		timeline_graph_fullscreen = !timeline_graph_fullscreen
		app_mouse_clear()
	}

	// Bake dropdown, same look as the constraint Bake panels
	// (Brooks screenshot): Start frame / End frame (-1 = all)
	// / Step rows reusing the stock draw_dragger fields, so
	// values drag sideways and click-to-type like everywhere
	// else in Mine-imator, the Bake selected timeline toggle
	// (on by default: only the selected timeline bakes; off:
	// every timeline with graph curves), then the green
	// primary Bake button. Grey border, no white highlight.
	// All Position/Rotation/Scale/Bend channels bake, no
	// channel/keyframe selection, no remove-curves option:
	// baking itself writes the stock keyframes other
	// Mine-imator builds can play.
	if (timeline_graph_bake_open)
	{
		var bakeendresolved = (timeline_graph_bake_end < 0) ? timeline_length : timeline_graph_bake_end;
		if (bakeendresolved < timeline_graph_bake_start)
			bakeendresolved = timeline_graph_bake_start
		draw_box(bakepanelx, bakepanely, bakepanelw, bakepanelh, false, c_level_middle, 1)
		draw_box(bakepanelx, bakepanely, bakepanelw, bakepanelh, true, c_overlay, a_overlay)
		var bakelabels = ["timelinegraphbakestart", "timelinegraphbakeend", "timelinegraphbakestep"];
		var bakevals = [timeline_graph_bake_start, timeline_graph_bake_end, timeline_graph_bake_step];
		var bakemins = [0, -1, 1];
		var bakedefs = [0, -1, 1];
		// draw_dragger/draw_button_label read the tab content
		// globals; point them at this panel while it draws
		var bakemouseonsave = content_mouseon;
		var bakedwsave = dw;
		var bakecontentsave = [content_x, content_y, content_width, content_height];
		content_mouseon = bakemouseon && !popup_mouseon && !toast_mouseon && !context_menu_mouseon
		content_x = bakepanelx
		content_y = bakepanely
		content_width = bakepanelw
		content_height = bakepanelh
		dw = bakepanelw - 24
		for (var br = 0; br < 3; br++)
		{
			axis_edit = br
			draw_dragger(bakelabels[br], bakepanelx + 12, bakepanely + 12 + br * 32, 90, bakevals[br], 1, bakemins[br], no_limit, bakedefs[br], 1, timeline_graph_bake_tbx[br], action_graph_bake_range, 150)
		}
		draw_switch("timelinegraphbakeselected", bakepanelx + 12, bakepanely + 108, timeline_graph_bake_selected, action_graph_bake_selected, "timelinegraphbakeselectedtip")
		var bakeframes = (bakeendresolved - timeline_graph_bake_start) div max(1, timeline_graph_bake_step) + 1;
		if (draw_button_label("timelinegraphbakebutton", bakepanelx + 12, bakepanely + 148, bakepanelw - 24, null, e_button.PRIMARY, null, e_anchor.LEFT, bakeframes > 5000))
		{
			app_mouse_clear()
			// Brooks: warn before baking replaces the graph
			// curves. Cancel (or closing the window) leaves
			// the project and this dropdown untouched; only
			// the Bake button goes ahead.
			var bakeconfirm = show_message_ext("Mine-imator", text_get("timelinegraphbakewarning"), text_get("timelinegraphbakebutton"), "", text_get("questioncancel"));
			if (bakeconfirm != 0)
			{
				content_mouseon = bakemouseonsave
				content_x = bakecontentsave[0]
				content_y = bakecontentsave[1]
				content_width = bakecontentsave[2]
				content_height = bakecontentsave[3]
				dw = bakedwsave
				return 0
			}
			var bakeresult = graph_curve_bake(timeline_graph_bake_start, bakeendresolved, timeline_graph_bake_step, timeline_graph_bake_selected);
			if (bakeresult > 0)
			{
				toast_new(e_toast.POSITIVE, text_get("timelinegraphbakedone", string(bakeresult)))
				timeline_graph_bake_open = false
			}
			else if (bakeresult = 0)
			{
				toast_new(e_toast.INFO, text_get("timelinegraphbakenothing"))
				timeline_graph_bake_open = false
			}
			else
				toast_new(e_toast.WARNING, text_get("timelinegraphbaketoomany"))
		}
		content_mouseon = bakemouseonsave
		content_x = bakecontentsave[0]
		content_y = bakecontentsave[1]
		content_width = bakecontentsave[2]
		content_height = bakecontentsave[3]
		dw = bakedwsave
	}
	return 0
}
