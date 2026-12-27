/// tab_collapse_start()

function tab_collapse_start()
{
	collapse_groups++
	draw_box(content_x, dy, content_width, content_height, false, c_level_bottom, .5 * collapse_groups)
	
	dx += ui_px(16) // v23: scaled, matches tab_next/tab_collapse_end
	dw -= ui_px(16)
	
	dy += -8 + (collapse_ani * 8)
	dy += 8
}
