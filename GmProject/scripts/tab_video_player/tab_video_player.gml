/// tab_video_player()
/// @desc Video reference player, drawn docked in a panel or in its own window.

function tab_video_player()
{
	var floating, isopen, playing, pad, btn, barh, boxx, boxy, boxw, boxh, xx, yy, rightx, val, pos, len, str, wid;
	video_player_drawn = 3
	
	floating = (window_get_current() = e_window.VIDEO_PLAYER)
	isopen = video_player_is_open()
	playing = video_player_get_playing()
	pad = ui_px(8)
	btn = ui_px(24)
	barh = btn * 2 + pad * 2
	
	// Video
	boxx = content_x
	boxy = content_y + 1
	boxw = content_width - !floating
	boxh = max(0, content_height - 1 - barh)
	draw_box(boxx, boxy, boxw, boxh, false, c_black, 1)
	
	if (isopen)
		video_player_draw(boxx, boxy, boxw, boxh)
	else if (boxh > ui_px(40))
	{
		if (draw_button_label("videoplayeropen", floor(boxx + boxw / 2), floor(boxy + boxh / 2 - ui_px(16)), null, icons.FOLDER, e_button.PRIMARY, null, e_anchor.CENTER))
			video_player_open_file()
	}
	
	// Seek bar
	xx = content_x + pad
	yy = boxy + boxh + floor(pad / 2)
	wid = content_width - pad * 2
	pos = video_player_get_position()
	len = video_player_get_duration()
	val = draw_video_player_slider("videoplayerseek", xx, yy, wid, (len > 0 ? pos / len : 0), !isopen)
	if (val >= 0)
		video_player_seek(val * len)
	
	// Left buttons
	yy += btn + floor(pad / 2)
	
	if (draw_button_icon("videoplayerplay", xx, yy, 24, 24, false, (playing ? icons.PAUSE : icons.PLAY), null, !isopen, (playing ? "tooltipvideoplayerpause" : "tooltipvideoplayerplay")))
		video_player_set_playing(!playing)
	xx += btn + 4
	
	if (draw_button_icon("videoplayerloop", xx, yy, 24, 24, setting_video_player_loop, icons.REPEAT, null, false, "tooltipvideoplayerloop"))
	{
		setting_video_player_loop = !setting_video_player_loop
		video_player_set_loop(setting_video_player_loop)
	}
	xx += btn + 4
	
	if (draw_button_icon("videoplayeropenfile", xx, yy, 24, 24, false, icons.FOLDER, null, false, "tooltipvideoplayeropen"))
		video_player_open_file()
	xx += btn + 4
	
	// Right buttons
	rightx = content_x + content_width - pad - btn
	if (!floating)
	{
		if (draw_button_icon("videoplayerpopout", rightx, yy, 24, 24, false, icons.EXTERNAL, null, false, "tooltipvideoplayerpopout"))
			video_player_popout = [content_x, content_y, max(content_width, ui_px(480)), min(content_height, max(content_width, ui_px(480)) * 0.75)]
	}
	else
	{
		if (draw_button_icon("videoplayerpopin", rightx, yy, 24, 24, false, icons.PIN, null, false, "tooltipvideoplayerpopin"))
		{
			window_close(e_window.VIDEO_PLAYER)
			tab_show(video_player)
			return 0
		}
		rightx -= btn + 4
		
		if (draw_button_icon("videoplayertopmost", rightx, yy, 24, 24, video_player_topmost, icons.ARROW_UP, null, false, "tooltipvideoplayertopmost"))
		{
			video_player_topmost = !video_player_topmost
			window_set_topmost(e_window.VIDEO_PLAYER, video_player_topmost)
		}
	}
	
	// Volume, the slider makes room for the time and is left out of narrow panels
	draw_set_font(font_label)
	str = video_player_time(pos) + " / " + video_player_time(len)
	wid = rightx - xx - btn - pad - 4
	if (wid - string_width(str) - pad * 2 >= ui_px(32))
		wid -= string_width(str) + pad * 2
	wid = min(ui_px(80), wid)
	if (wid >= ui_px(32))
	{
		rightx -= wid + pad
		val = draw_video_player_slider("videoplayervolume", rightx, yy, wid, (setting_video_player_muted ? 0 : setting_video_player_volume), false)
		if (val >= 0)
		{
			setting_video_player_volume = val
			setting_video_player_muted = false
			video_player_set_volume(val)
		}
	}
	rightx -= btn + 4
	
	if (rightx >= xx)
	{
		if (draw_button_icon("videoplayermute", rightx, yy, 24, 24, false, (setting_video_player_muted ? icons.MUTE : icons.VOLUME), null, false, (setting_video_player_muted ? "tooltipvideoplayerunmute" : "tooltipvideoplayermute")))
		{
			setting_video_player_muted = !setting_video_player_muted
			video_player_set_volume(setting_video_player_muted ? 0 : setting_video_player_volume)
		}
	}
	
	// Time and name
	if (isopen)
	{
		draw_set_font(font_label)
		wid = rightx - xx - pad
		if (string_width(str) <= wid)
		{
			draw_label(str, xx + 4, yy + btn / 2, fa_left, fa_middle, c_text_secondary, a_text_secondary)
			xx += string_width(str) + ui_px(16)
			wid = rightx - xx - pad
			if (wid > ui_px(60))
				draw_label(string_limit(video_player_name, wid), xx, yy + btn / 2, fa_left, fa_middle, c_text_tertiary, a_text_tertiary)
		}
	}
}

/// draw_video_player_slider(name, x, y, width, value, disabled)
/// @desc Draws a slider from 0 to 1, returns the new value while it is dragged or -1.
function draw_video_player_slider(name, xx, yy, wid, value, disabled)
{
	var hei, res, mouseon, thumbx, liney;
	hei = ui_px(24)
	res = -1
	mouseon = (!disabled && content_mouseon && app_mouse_box(xx, yy, wid, hei))
	
	if (mouseon)
	{
		mouse_cursor = cr_handpoint
		if (mouse_left_pressed)
		{
			window_busy = name
			window_focus = name
			video_player_drag_value = -1
		}
	}
	
	if (window_busy = name)
	{
		mouse_cursor = cr_handpoint
		if (window_mouse_is_active(window_get_current()))
		{
			value = clamp((mouse_x - xx) / max(1, wid), 0, 1)
			if (value != video_player_drag_value)
			{
				video_player_drag_value = value
				res = value
			}
		}
		
		if (!mouse_left)
		{
			window_busy = ""
			app_mouse_clear()
		}
	}
	
	thumbx = floor(clamp(value, 0, 1) * wid)
	liney = yy + floor(hei / 2)
	draw_box(xx, liney - 1, wid, 2, false, c_text_tertiary, a_text_tertiary)
	if (!disabled)
	{
		draw_box(xx, liney - 1, thumbx, 2, false, c_accent, 1)
		draw_box(xx + clamp(thumbx - ui_px(4), 0, wid - ui_px(8)), liney - ui_px(7), ui_px(8), ui_px(14), false, (mouseon || window_busy = name ? c_accent_hover : c_accent), 1)
	}
	
	return res
}
