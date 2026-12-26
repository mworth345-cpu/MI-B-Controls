/// panel_area_draw()

function panel_area_draw()
{
	// Calculate area
	panel_area_x = 0
	panel_area_y = toolbar_size
	panel_area_width = window_width
	panel_area_height = window_height - toolbar_size

	tab_move_mouseon_panel = null
	tab_move_mouseon_position = 0

	// Shortcut bar
	panel_area_height -= (ui_px(28) * setting_show_shortcuts_bar) // v9: scaled shortcut bar

	// v8 deterministic layout engine, v9 metrics scaling. ONE physical
	// coordinate space: window_width/height, mouse and the window
	// surface (see AppHandler BeginUse) are physical pixels at every
	// UI scale. panel.size stays saved in 100% units; the desired
	// size below is ui_px(size), so at 80% a saved 300px panel is
	// 240 physical px and the viewport gains the difference.
	// Every rect is computed once here, in integers, from the window
	// size; panel_draw/view_area_draw only consume layout_* rects.
	// No animated size participates in layout (size_real_ani is kept
	// only as a mirror of the allocated size for legacy readers), and
	// panel.size (the user's saved size) is never mutated by layout,
	// so returning to 100% restores the exact previous layout.
	// Rects exactly partition the panel area: left/right columns full
	// height, top/bottom strips between them, secondaries + view in
	// the middle row. Proof: tools/ui_layout_sim.py (same math).
	var lay_left, lay_left2, lay_right2, lay_right, lay_top, lay_bottom;
	lay_left = panel_map[?"left"]
	lay_left2 = panel_map[?"left_secondary"]
	lay_right2 = panel_map[?"right_secondary"]
	lay_right = panel_map[?"right"]
	lay_top = panel_map[?"top"]
	lay_bottom = panel_map[?"bottom"]

	var desired_side, alloc_side, desired_vert, alloc_vert;
	desired_side = [0, 0, 0, 0] // left, left_secondary, right_secondary, right
	if (lay_left.tab_list_amount > 0)
		desired_side[0] = clamp(ui_px(lay_left.size), ui_px(200), ui_px(640))
	if (lay_left2.tab_list_amount > 0)
		desired_side[1] = clamp(ui_px(lay_left2.size), ui_px(200), ui_px(640))
	if (lay_right2.tab_list_amount > 0)
		desired_side[2] = clamp(ui_px(lay_right2.size), ui_px(200), ui_px(640))
	if (lay_right.tab_list_amount > 0)
		desired_side[3] = clamp(ui_px(lay_right.size), ui_px(200), ui_px(640))
	alloc_side = layout_allocate(desired_side, max(0, panel_area_width - min(ui_px(320), floor(panel_area_width * 0.25))), [3, 2, 0, 1])

	desired_vert = [0, 0] // top, bottom
	if (lay_top.tab_list_amount > 0)
		desired_vert[0] = clamp(ui_px(lay_top.size), ui_px(50), ui_px(480))
	if (lay_bottom.tab_list_amount > 0)
		desired_vert[1] = clamp(ui_px(lay_bottom.size), ui_px(32), ui_px(640))
	alloc_vert = layout_allocate(desired_vert, max(0, panel_area_height - min(ui_px(200), floor(panel_area_height * 0.3))), [1, 0])

	var lw, l2w, r2w, rw, th, bh, midw;
	lw = alloc_side[0]
	l2w = alloc_side[1]
	r2w = alloc_side[2]
	rw = alloc_side[3]
	th = alloc_vert[0]
	bh = alloc_vert[1]
	midw = panel_area_width - lw - rw

	lay_left.layout_x = panel_area_x
	lay_left.layout_y = panel_area_y
	lay_left.layout_w = lw
	lay_left.layout_h = panel_area_height
	lay_left2.layout_x = panel_area_x + lw
	lay_left2.layout_y = panel_area_y + th
	lay_left2.layout_w = l2w
	lay_left2.layout_h = panel_area_height - th - bh
	lay_right2.layout_x = panel_area_x + panel_area_width - rw - r2w
	lay_right2.layout_y = panel_area_y + th
	lay_right2.layout_w = r2w
	lay_right2.layout_h = panel_area_height - th - bh
	lay_right.layout_x = panel_area_x + panel_area_width - rw
	lay_right.layout_y = panel_area_y
	lay_right.layout_w = rw
	lay_right.layout_h = panel_area_height
	lay_top.layout_x = panel_area_x + lw
	lay_top.layout_y = panel_area_y
	lay_top.layout_w = midw
	lay_top.layout_h = th
	lay_bottom.layout_x = panel_area_x + lw
	lay_bottom.layout_y = panel_area_y + panel_area_height - bh
	lay_bottom.layout_w = midw
	lay_bottom.layout_h = bh

	view_area_x = panel_area_x + lw + l2w
	view_area_y = panel_area_y + th
	view_area_width = panel_area_width - lw - l2w - r2w - rw
	view_area_height = panel_area_height - th - bh

	// Mirror allocated size into legacy fields; glow animation only
	// affects the tab-move glow overlay, never layout.
	with (obj_panel)
	{
		glow_ani += test_reduced_motion(1, 0.035 * delta)
		glow_ani = clamp(glow_ani, 0, 1)
		size_glow = (ui_px(size) - ui_px(16)) + (ui_px(16) * ease("easeoutcirc", glow_ani))
	}
	lay_left.size_real = lw
	lay_left2.size_real = l2w
	lay_right2.size_real = r2w
	lay_right.size_real = rw
	lay_top.size_real = th
	lay_bottom.size_real = bh
	with (obj_panel)
		size_real_ani = size_real

	// Draw views
	view_area_draw()

	// Draw panels
	panel_draw(panel_map[?"left_secondary"])
	panel_draw(panel_map[?"right_secondary"])
	panel_draw(panel_map[?"bottom"])
	panel_draw(panel_map[?"top"])
	panel_draw(panel_map[?"left"])
	panel_draw(panel_map[?"right"])

	// Resizing
	if (window_busy = "panelresize")
	{
		if (panel_resize = panel_map[?"left"] || panel_resize = panel_map[?"left_secondary"])
		{
			mouse_cursor = cr_size_we
			panel_resize.size = clamp(panel_resize_size + (mouse_x - mouse_click_x) / ui_scale, 200, 640)
		}
		else if (panel_resize = panel_map[?"right"] || panel_resize = panel_map[?"right_secondary"])
		{
			mouse_cursor = cr_size_we
			panel_resize.size = clamp(panel_resize_size - (mouse_x - mouse_click_x) / ui_scale, 200, 640)
		}
		else if (panel_resize = panel_map[?"bottom"])
		{
			mouse_cursor = cr_size_ns
			panel_resize.size = clamp(panel_resize_size - (mouse_y - mouse_click_y) / ui_scale, 32, 640)
		}
		else if (panel_resize = panel_map[?"top"])
		{
			mouse_cursor = cr_size_ns
			panel_resize.size = clamp(panel_resize_size + (mouse_y - mouse_click_y) / ui_scale, 50, 480)
		}

		if (!mouse_left)
		{
			panel_resize = null
			window_busy = ""
		}
	}

	// Moving
	if (window_busy = "tabmove")
	{
		panel_move_draw()

		// Find panel
		if (tab_move_mouseon_panel = null)
		{
			// Calculate sizes of the boxes to check
			var toph, bottomh, lefttopw, leftbottomw, righttopw
			toph = view_area_height
			bottomh = view_area_height
			lefttopw = view_area_width
			leftbottomw = view_area_width
			righttopw = view_area_width

			// Top panel
			if (!panel_map[?"left"].size_real || !panel_map[?"left_secondary"].size_real || !panel_map[?"right"].size_real || !panel_map[?"right_secondary"].size_real)
				toph *= 0.33
			else if (!panel_map[?"bottom"].size_real)
				toph *= 0.5

			// Bottom panel
			if (!panel_map[?"left"].size_real || !panel_map[?"left_secondary"].size_real || !panel_map[?"right"].size_real || !panel_map[?"right_secondary"].size_real)
				bottomh *= 0.33
			else if (!panel_map[?"top"].size_real)
				bottomh *= 0.5

			// Left top
			if (!panel_map[?"right"].size_real || !panel_map[?"right_secondary"].size_real)
				lefttopw *= 0.5
			if (!panel_map[?"left_secondary"].size_real)
				lefttopw *= 0.5

			// Left bottom
			if (!panel_map[?"right"].size_real || !panel_map[?"right_secondary"].size_real)
				leftbottomw *= 0.5

			// Right top
			if (!panel_map[?"left"].size_real || !panel_map[?"left_secondary"].size_real)
				righttopw *= 0.5
			if (!panel_map[?"right_secondary"].size_real)
				righttopw *= 0.5

			/*
			if (mouse_y <= view_area_y + toph && !panel_map[?"top"].size_real)
				tab_move_mouseon_panel = panel_map[?"top"]
			else
			*/

			if (mouse_y >= view_area_y + view_area_height - bottomh && !panel_map[?"bottom"].size_real)
				tab_move_mouseon_panel = panel_map[?"bottom"]
			else if (mouse_x <= view_area_x + lefttopw && !panel_map[?"left"].size_real)
				tab_move_mouseon_panel = panel_map[?"left"]
			else if (mouse_x <= view_area_x + leftbottomw && !panel_map[?"left_secondary"].size_real)
				tab_move_mouseon_panel = panel_map[?"left_secondary"]
			else if (mouse_x >= view_area_x + view_area_width - righttopw && !panel_map[?"right"].size_real)
				tab_move_mouseon_panel = panel_map[?"right"]
			else
				tab_move_mouseon_panel = panel_map[?"right_secondary"]

			if (tab_move_mouseon_panel_prev != tab_move_mouseon_panel)
			{
				if (tab_move_mouseon_panel_prev != null)
				{
					tab_move_mouseon_panel_prev.glow = false
					tab_move_mouseon_panel_prev.glow_ani = 0	
				}

				if (tab_move_mouseon_panel != null)
				{
					tab_move_mouseon_panel.glow_ani = 0
					tab_move_mouseon_panel.glow = true
				}
			}

			tab_move_mouseon_panel_prev = tab_move_mouseon_panel
		}

		// Let it go
		if (!mouse_left)
		{
			// Create new window or reset to last panel
			if (tab_move_mouseon_panel = null)
			{
				if (tab_move.window != e_window.MAIN)
					window_create(tab_move.window, mouse_x + tab_move_box_x, mouse_y + tab_move_box_y, tab_move_box_width, tab_move_box_height)
				else
					tab_move_mouseon_panel = tab_move.panel_last
			}

			panel_tab_list_add(tab_move_mouseon_panel, tab_move_mouseon_position, tab_move)
			window_busy = ""
			tab_move_mouseon_panel_prev = null

			// Play 'open' animation
			if (tab_move_mouseon_panel.tab_list_amount = 1)
				tab_move_mouseon_panel.size_ani = 0

			with (obj_tab)
				glow = 0

			with (obj_panel)
			{
				list_glow = 0
				glow = false
			}
		}
	}

	panel_compact = false
}

/// layout_allocate(desired, budget, order)
/// Proportional shrink to budget with deterministic remainder
/// distribution; exact total, never negative, never above desired.
function layout_allocate(desired, budget, order)
{
	var alloc, total, rem, i, k;
	alloc = [0, 0, 0, 0]
	for (i = 0; i < array_length(desired); i++)
		alloc[i] = desired[i]
	total = 0
	for (i = 0; i < array_length(desired); i++)
		total += desired[i]
	if (total > budget && total > 0)
	{
		rem = budget
		for (i = 0; i < array_length(desired); i++)
		{
			alloc[i] = floor(desired[i] * budget / total)
			rem -= alloc[i]
		}
		i = 0
		while (rem > 0 && i < 10000)
		{
			k = order[i mod array_length(order)]
			if (alloc[k] < desired[k])
			{
				alloc[k] += 1
				rem -= 1
			}
			i += 1
		}
	}
	return alloc
}
