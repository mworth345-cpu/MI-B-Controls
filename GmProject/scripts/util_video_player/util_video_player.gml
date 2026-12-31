/// video_player_open_file()
/// @desc Asks for a video and shows its first picture, replacing the current one.

function video_player_open_file()
{
	var fn, err;
	video_player_set_playing(false)
	
	fn = file_dialog_open(text_get("filedialogopenvideo") + " (*.mp4)|*.mp4;", "", "", text_get("filedialogopenvideocaption"))
	if (fn = "")
		return 0
	
	err = video_player_open(fn)
	if (err != "")
	{
		video_player_name = ""
		toast_new(e_toast.NEGATIVE, text_get(err))
		return 0
	}
	
	video_player_name = filename_name(fn)
	video_player_set_loop(setting_video_player_loop)
	video_player_set_volume(setting_video_player_muted ? 0 : setting_video_player_volume)
	video_player_set_playing(true)
}

/// video_player_update()
/// @desc Runs once per step. Pauses when hidden, and stops decoding while the
/// tab is covered, its window is not drawn or an animation is being exported.
function video_player_update()
{
	// Open in a new window, not done while the panel is being drawn
	if (video_player_popout != null)
	{
		panel_tab_list_remove(video_player.panel, video_player)
		window_create(e_window.VIDEO_PLAYER, video_player_popout[0], video_player_popout[1], video_player_popout[2], video_player_popout[3])
		video_player_popout = null
	}
	
	if (!video_player.show && video_player_get_playing())
		video_player_set_playing(false)
	
	video_player_set_active(video_player_drawn > 0 && window_state = "")
	video_player_drawn = max(0, video_player_drawn - 1)
}

/// video_player_time(seconds)
/// @desc Returns the time as M:SS or H:MM:SS.
function video_player_time(seconds)
{
	var s, m, h;
	s = floor(seconds)
	h = s div 3600
	m = (s div 60) mod 60
	s = s mod 60
	return (h > 0 ? string(h) + ":" + (m < 10 ? "0" : "") : "") + string(m) + ":" + (s < 10 ? "0" : "") + string(s)
}

/// CppSeparate StringType video_player_open(StringType)
/// Opens an MP4 file (H.264 + AAC), paused. Returns "" or the text key of an error.
function video_player_open(filename)
{
	return "videoplayererroropen"
}

/// CppSeparate void video_player_close()
function video_player_close()
{
}

/// CppSeparate BoolType video_player_is_open()
function video_player_is_open()
{
	return false
}

/// CppSeparate void video_player_set_playing(BoolType)
function video_player_set_playing(playing)
{
}

/// CppSeparate BoolType video_player_get_playing()
function video_player_get_playing()
{
	return false
}

/// CppSeparate void video_player_set_active(BoolType)
/// Suspends decoding and sound without changing whether the video is playing.
function video_player_set_active(active)
{
}

/// CppSeparate void video_player_set_loop(BoolType)
function video_player_set_loop(loop)
{
}

/// CppSeparate void video_player_set_volume(RealType)
function video_player_set_volume(volume)
{
}

/// CppSeparate void video_player_seek(RealType)
function video_player_seek(seconds)
{
}

/// CppSeparate RealType video_player_get_position()
function video_player_get_position()
{
	return 0
}

/// CppSeparate RealType video_player_get_duration()
function video_player_get_duration()
{
	return 0
}

/// CppSeparate void video_player_draw(RealType, RealType, RealType, RealType)
/// Draws the current picture centered in an area.
function video_player_draw(xx, yy, width, height)
{
}

/// CppSeparate void window_set_topmost(IntType, BoolType)
/// Sets whether a window stays above all other windows.
function window_set_topmost(window, topmost)
{
}
