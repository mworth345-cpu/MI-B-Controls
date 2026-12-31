/// image_preview_set_file(filename)
/// @arg filename
/// @desc Changes the image and remembers it in the project. It is loaded when the tab is drawn.

function image_preview_set_file(fn)
{
	if (fn = "")
		return 0
	
	image_preview_file = string_replace_all(fn, "\\", "/")
	image_preview_loaded = ""
	project_changed = true
}

/// image_preview_open_dialog()
/// @desc Asks for an image to show.
function image_preview_open_dialog()
{
	image_preview_set_file(file_dialog_open(text_get("filedialogopenimage") + " (" + string_replace_all(image_preview_exts, ";", " ") + ")|" + image_preview_exts, "", "", text_get("filedialogopenimagepreviewcaption")))
}

/// image_preview_update()
/// @desc Runs once per step. Frees the image when hidden, and stops animated
/// images while the tab is covered or an animation is being exported.
function image_preview_update()
{
	// Open in a new window, not done while the panel is being drawn
	if (image_preview_popout != null)
	{
		panel_tab_list_remove(image_preview.panel, image_preview)
		window_create(e_window.IMAGE_PREVIEW, image_preview_popout[0], image_preview_popout[1], image_preview_popout[2], image_preview_popout[3])
		image_preview_popout = null
	}
	
	if (image_preview_loaded != "" && (!image_preview.show || image_preview_file = ""))
	{
		image_preview_close()
		image_preview_loaded = ""
	}
	
	image_preview_set_active(image_preview_drawn > 0 && window_state = "")
	image_preview_drawn = max(0, image_preview_drawn - 1)
}

/// image_preview_drop_accept(filename)
/// @arg filename
/// @desc Returns whether an image is being dropped on the Image Previewer.
function image_preview_drop_accept(fn)
{
	if (image_preview_drawn = 0 || !window_mouse_is_active(image_preview_window))
		return false
	
	var xx, yy;
	xx = mouse_x - image_preview_rect[0]
	yy = mouse_y - image_preview_rect[1]
	if (xx < 0 || yy < 0 || xx >= image_preview_rect[2] || yy >= image_preview_rect[3])
		return false
	
	return string_contains(image_preview_exts, "*" + string_lower(filename_ext(fn)) + ";")
}

/// image_preview_set_zoom(zoom, x, y)
/// @arg zoom
/// @arg x
/// @arg y
/// @desc Zooms while keeping the image still at a position, relative to the center of the view.
function image_preview_set_zoom(zoom, xx, yy)
{
	image_preview_pan_x += xx / image_preview_zoom - xx / zoom
	image_preview_pan_y += yy / image_preview_zoom - yy / zoom
	image_preview_zoom = zoom
	image_preview_mode = 0
}

/// image_preview_zoom_step(direction)
/// @arg direction
/// @desc Returns the next zoom level, whole numbers when enlarging keep all pixels equally big.
function image_preview_zoom_step(dir)
{
	var levels, num;
	levels = [0.02, 0.03, 0.05, 0.07, 0.1, 0.15, 0.2, 0.25, 0.33, 0.5, 0.67, 0.8, 1, 1.5, 2, 3, 4, 5, 6, 8, 10, 12, 16, 20, 24, 32, 40, 48, 64]
	num = array_length(levels)
	
	if (dir > 0)
	{
		for (var i = 0; i < num; i++)
			if (levels[i] > image_preview_zoom * 1.001)
				return levels[i]
	}
	else
	{
		for (var i = num - 1; i >= 0; i--)
			if (levels[i] < image_preview_zoom * 0.999)
				return levels[i]
	}
	
	return image_preview_zoom
}

/// CppSeparate void image_preview_open(StringType)
/// Starts loading a PNG, JPG, WebP, BMP or GIF in the background.
function image_preview_open(filename)
{
}

/// CppSeparate void image_preview_close()
function image_preview_close()
{
}

/// CppSeparate void image_preview_free()
/// Closes the image and waits for all loading to stop, before the program ends.
function image_preview_free()
{
}

/// CppSeparate IntType image_preview_poll()
/// Shows what has been loaded. Returns 0 if there is no image, 1 if there is one or 2 if it is a new one.
function image_preview_poll()
{
	return 0
}

/// CppSeparate StringType image_preview_get_error()
/// Returns "" or the text key of an error.
function image_preview_get_error()
{
	return ""
}

/// CppSeparate IntType image_preview_get_width()
function image_preview_get_width()
{
	return 1
}

/// CppSeparate IntType image_preview_get_height()
function image_preview_get_height()
{
	return 1
}

/// CppSeparate BoolType image_preview_is_animated()
function image_preview_is_animated()
{
	return false
}

/// CppSeparate void image_preview_set_active(BoolType)
function image_preview_set_active(active)
{
}

/// CppSeparate StringType image_preview_find_file(StringType, IntType)
/// Returns the next (1) or previous (-1) image in the folder of a file.
function image_preview_find_file(filename, dir)
{
	return ""
}

/// CppSeparate void image_preview_draw(RealType, RealType, RealType, RealType, RealType, RealType, RealType)
/// Draws the image inside an area, with the given image position at its center.
function image_preview_draw(xx, yy, width, height, zoom, panx, pany)
{
}
