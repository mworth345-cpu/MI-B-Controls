/// panel_draw_content()

function panel_draw_content()
{
	var minw, minh, maxh, dividew;
	minw = ui_px(288)
	minh = ui_px(160)
	maxh = 0
	
	dx = content_x + ui_px(12) // v9: scaled content padding
	dy = content_y + ui_px(14)
	dw = content_width - ui_px(24)
	dh = content_height
	tab = content_tab
	dividew = content_width
	
	if (content_direction = e_scroll.VERTICAL)
	{
		if (tab.scroll.needed)
		{
			dividew -= ui_px(12)
			dw -= ui_px(12)
		}
		
		dy -= tab.scroll.value
	}
	else
	{
		dh -= ui_px(30) * tab.scroll.needed
		dx -= tab.scroll.value
	
		// Minimum height
		if (dh < minh)
		{
			if (tab.panel != panel_map[?"bottom"])
				dy -= minh - dh
			dh = minh
		}
	}
	
	if (tab.scroll.needed && content_mouseon && tab != timeline)
		window_scroll_focus = string(tab.scroll)
	
	dx_start = dx
	dy_start = dy
	dw_start = dw
	dh_start = dh
	
	if (!tab.script)
	{
		var columns, cat, catamount, c;
		catamount = 0
		for (c = 0; c < tab.category_amount; c++)
		{
			if (tab.category[c].enabled)
			{
				// Advanced mode only tabs
				if (!setting_advanced_mode && (tab.category[c] = frame_editor.text || tab.category[c] = frame_editor.item ||tab.category[c] = timeline_editor.appearance))
					continue
				
				cat[catamount] = tab.category[c]
				catamount++
			}
		}
		
		columns = 1
		dw = ceil((dw - ui_px(8) * (columns - 1)) / columns)
		c = 0
		
		dy = dy_start
		dh = dh_start
		
		dy -= ui_px(8)
		
		// Content at top of categories
		if (tab.header_script)
		{
			script_execute(tab.header_script)
			maxh = max(dy - dy_start, maxh)
		}
		
		for (var col = 0; col < columns; col++)
		{
			// Number of categories in this column
			var cats = max(1, round(catamount / columns)) 
			if (col = columns - 1)
				cats = catamount - c
			
			repeat (cats)
			{
				tab_control(ui_px(28))
				draw_subheader(cat[c], content_x + ui_px(4), dy, dividew - ui_px(8), ui_px(28))
				tab_next(false)
				
				// Draw contents
				if (cat[c].show && cat[c].script)
				{
					dy += ui_px(8)
					script_execute(cat[c].script)
					dy += ui_px(8)
				}
				
				if (c < catamount - 1 && cat[c].show && cat[c].script)
				{
					draw_divide(content_x, dy, dividew - 1)
					dy += ui_px(8)
				}
				
				maxh = max(dy - dy_start, maxh)
				c++
			}
		}
	}
	else
	{
		script_execute(tab.script)
		maxh = dy - dy_start
	}
	
	if (tab != timeline && tab != video_player && tab != image_preview)
	{
		// Scrollbar
		if (content_direction = e_scroll.VERTICAL)
			scrollbar_draw(tab.scroll, e_scroll.VERTICAL, content_x + dividew, content_y, content_height, maxh + ui_px(32))
		else
			scrollbar_draw(tab.scroll, e_scroll.HORIZONTAL, content_x, content_y + content_height - ui_px(35), content_width, dx + dw - content_x + tab.scroll.value + ui_px(15))
	}
}
