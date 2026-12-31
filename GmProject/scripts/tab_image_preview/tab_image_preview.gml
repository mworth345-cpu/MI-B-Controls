/// tab_image_preview()
/// @desc Image reference viewer, drawn docked in a panel or in its own window.

function tab_image_preview()
{
	var floating, state, hasimage, pad, btn, barh, boxx, boxy, boxw, boxh, midx, midy, imgw, imgh, fitzoom, mouseon, xx, yy, rightx, str, wid, err;
	image_preview_drawn = 3
	image_preview_window = window_get_current()
	image_preview_rect = [content_x, content_y, content_width, content_height]
	
	// Load, also after opening a project or showing the tab again
	if (image_preview_file != "" && image_preview_loaded != image_preview_file)
	{
		image_preview_open(image_preview_file)
		image_preview_loaded = image_preview_file
	}
	
	state = image_preview_poll()
	hasimage = (state > 0)
	if (state = 2)
		image_preview_mode = 2
	
	floating = (window_get_current() = e_window.IMAGE_PREVIEW)
	pad = ui_px(8)
	btn = ui_px(24)
	barh = btn * 2 + pad * 2 + 4
	
	// View area
	boxx = content_x
	boxy = content_y + 1
	boxw = content_width - !floating
	boxh = max(0, content_height - 1 - barh)
	midx = boxx + boxw / 2
	midy = boxy + boxh / 2
	draw_box(boxx, boxy, boxw, boxh, false, c_level_bottom, 1)
	
	if (hasimage)
	{
		imgw = max(1, image_preview_get_width())
		imgh = max(1, image_preview_get_height())
		
		// Fit, or the original size when that is smaller
		if (image_preview_mode > 0)
		{
			fitzoom = clamp(min(boxw / imgw, boxh / imgh), 0.001, 64)
			image_preview_zoom = (image_preview_mode = 1 ? fitzoom : min(1, fitzoom))
			image_preview_pan_x = imgw / 2
			image_preview_pan_y = imgh / 2
		}
		
		mouseon = (content_mouseon && app_mouse_box(boxx, boxy, boxw, boxh))
		
		// Zoom at the cursor
		if (mouseon && mouse_wheel != 0 && keyboard_check(vk_control))
			image_preview_set_zoom(image_preview_zoom_step(-mouse_wheel), mouse_x - midx, mouse_y - midy)
		
		// Pan
		if (mouseon && mouse_left_pressed)
		{
			window_busy = "imagepreviewpan"
			window_focus = "imagepreviewpan"
			image_preview_drag_x = mouse_x
			image_preview_drag_y = mouse_y
		}
		
		if (window_busy = "imagepreviewpan")
		{
			mouse_cursor = cr_size_all
			if (window_mouse_is_active(window_get_current()) && (mouse_x != image_preview_drag_x || mouse_y != image_preview_drag_y))
			{
				image_preview_mode = 0
				image_preview_pan_x -= (mouse_x - image_preview_drag_x) / image_preview_zoom
				image_preview_pan_y -= (mouse_y - image_preview_drag_y) / image_preview_zoom
				image_preview_drag_x = mouse_x
				image_preview_drag_y = mouse_y
			}
			
			if (!mouse_left)
			{
				window_busy = ""
				app_mouse_clear()
			}
		}
		
		image_preview_pan_x = clamp(image_preview_pan_x, 0, imgw)
		image_preview_pan_y = clamp(image_preview_pan_y, 0, imgh)
		image_preview_draw(boxx, boxy, boxw, boxh, image_preview_zoom, image_preview_pan_x, image_preview_pan_y)
	}
	else if (boxh > ui_px(80))
	{
		err = image_preview_get_error()
		if (image_preview_file != "" && err != "")
			draw_label(string_limit(text_get(err), boxw - pad * 2), midx, midy - ui_px(32), fa_center, fa_middle, c_text_secondary, a_text_secondary, font_label)
		
		if (image_preview_file = "" || err != "")
			if (draw_button_label("imagepreviewopen", floor(midx), floor(midy - ui_px(16)), null, icons.FOLDER, e_button.PRIMARY, null, e_anchor.CENTER))
				image_preview_open_dialog()
	}
	
	// Window buttons
	xx = content_x + pad
	yy = boxy + boxh + pad
	rightx = content_x + content_width - pad - btn
	if (!floating)
	{
		if (draw_button_icon("imagepreviewpopout", rightx, yy, 24, 24, false, icons.EXTERNAL, null, false, "tooltipimagepreviewpopout"))
			image_preview_popout = [content_x, content_y, max(content_width, ui_px(480)), min(content_height, max(content_width, ui_px(480)) * 0.75)]
	}
	else
	{
		if (draw_button_icon("imagepreviewpopin", rightx, yy, 24, 24, false, icons.PIN, null, false, "tooltipimagepreviewpopin"))
		{
			window_close(e_window.IMAGE_PREVIEW)
			tab_show(image_preview)
			return 0
		}
		rightx -= btn + 4
		
		if (draw_button_icon("imagepreviewtopmost", rightx, yy, 24, 24, image_preview_topmost, icons.ARROW_UP, null, false, "tooltipimagepreviewtopmost"))
		{
			image_preview_topmost = !image_preview_topmost
			window_set_topmost(e_window.IMAGE_PREVIEW, image_preview_topmost)
		}
	}
	
	// Zoom buttons, the last ones are left out of narrow panels
	if (draw_image_preview_button("imagepreviewzoomout", "-", xx, yy, btn, false, !hasimage, "tooltipimagepreviewzoomout"))
		image_preview_set_zoom(image_preview_zoom_step(-1), 0, 0)
	xx += btn
	
	wid = ui_px(42)
	if (hasimage)
		draw_label(string(round(image_preview_zoom * 100)) + "%", xx + floor(wid / 2), yy + btn / 2, fa_center, fa_middle, c_text_secondary, a_text_secondary, font_label)
	xx += wid
	
	if (draw_image_preview_button("imagepreviewzoomin", "+", xx, yy, btn, false, !hasimage, "tooltipimagepreviewzoomin"))
		image_preview_set_zoom(image_preview_zoom_step(1), 0, 0)
	xx += btn + 4
	
	wid = ui_px(30)
	if (xx + wid < rightx && draw_image_preview_button("imagepreviewfit", text_get("imagepreviewfit"), xx, yy, wid, hasimage && image_preview_mode = 1, !hasimage, "tooltipimagepreviewfit"))
		image_preview_mode = 1
	xx += wid + 2
	
	wid = ui_px(44)
	if (xx + wid < rightx && draw_image_preview_button("imagepreviewfull", "100%", xx, yy, wid, false, !hasimage, "tooltipimagepreviewfull"))
		image_preview_set_zoom(1, 0, 0)
	xx += wid + 2
	
	wid = ui_px(46)
	if (xx + wid < rightx && draw_image_preview_button("imagepreviewreset", text_get("imagepreviewreset"), xx, yy, wid, false, !hasimage, "tooltipimagepreviewreset"))
		image_preview_mode = 2
	
	// File buttons
	xx = content_x + pad
	yy += btn + 4
	if (draw_button_icon("imagepreviewopenfile", xx, yy, 24, 24, false, icons.FOLDER, null, false, "tooltipimagepreviewopen"))
		image_preview_open_dialog()
	xx += btn + 4
	
	if (draw_button_icon("imagepreviewprevious", xx, yy, 24, 24, false, icons.CHEVRON_LEFT, null, image_preview_file = "", "tooltipimagepreviewprevious"))
		image_preview_set_file(image_preview_find_file(image_preview_file, -1))
	xx += btn
	
	if (draw_button_icon("imagepreviewnext", xx, yy, 24, 24, false, icons.CHEVRON_RIGHT, null, image_preview_file = "", "tooltipimagepreviewnext"))
		image_preview_set_file(image_preview_find_file(image_preview_file, 1))
	xx += btn + 8
	
	// Size and name
	if (image_preview_file != "")
	{
		rightx = content_x + content_width - pad
		draw_set_font(font_label)
		if (hasimage)
		{
			str = string(image_preview_get_width()) + " x " + string(image_preview_get_height())
			if (string_width(str) < rightx - xx)
			{
				draw_label(str, rightx, yy + btn / 2, fa_right, fa_middle, c_text_tertiary, a_text_tertiary)
				rightx -= string_width(str) + pad
			}
		}
		
		wid = rightx - xx
		if (wid > ui_px(24))
		{
			str = filename_name(image_preview_file)
			if (string_width(str) > wid)
				tip_set(str, xx, yy, wid, btn)
			draw_label(string_limit(str, wid), xx, yy + btn / 2, fa_left, fa_middle, c_text_secondary, a_text_secondary)
		}
	}
}

/// draw_image_preview_button(name, text, x, y, width, value, disabled, tip)
/// @desc Draws a small text button in the style of the icon buttons, returns whether it was clicked.
function draw_image_preview_button(name, text, xx, yy, wid, value, disabled, tip)
{
	var hei, mouseon;
	hei = ui_px(24)
	mouseon = (!disabled && content_mouseon && app_mouse_box(xx, yy, wid, hei))
	tip_set(text_get(tip), xx, yy, wid, hei)
	
	if (mouseon)
	{
		mouse_cursor = cr_handpoint
		draw_box(xx, yy, wid, hei, false, (mouse_left ? c_accent_overlay : c_overlay), (mouse_left ? a_accent_overlay : a_overlay))
	}
	else if (value)
		draw_box(xx, yy, wid, hei, false, c_accent_overlay, a_accent_overlay)
	
	draw_label(text, xx + floor(wid / 2), yy + hei / 2, fa_center, fa_middle, (disabled ? c_text_tertiary : (value ? c_accent : (mouseon ? c_text_main : c_text_secondary))), (disabled ? a_text_tertiary : (value ? 1 : (mouseon ? a_text_main : a_text_secondary))), font_label)
	
	if (mouseon && mouse_left_released)
	{
		app_mouse_clear()
		return true
	}
	
	return false
}
