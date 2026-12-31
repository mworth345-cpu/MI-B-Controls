/// action_setting_video_player()
/// @desc Shows or hides the Video Player (View menu). Hiding pauses the video.

function action_setting_video_player()
{
	if (!video_player.show)
		tab_show(video_player)
	else if (window_exists(e_window.VIDEO_PLAYER))
		window_close(e_window.VIDEO_PLAYER)
	else
		tab_close(video_player)
}
