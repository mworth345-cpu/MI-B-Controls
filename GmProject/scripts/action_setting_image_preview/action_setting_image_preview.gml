/// action_setting_image_preview()
/// @desc Shows or hides the Image Previewer (View menu). Hiding frees the image.

function action_setting_image_preview()
{
	if (!image_preview.show)
		tab_show(image_preview)
	else if (window_exists(e_window.IMAGE_PREVIEW))
		window_close(e_window.IMAGE_PREVIEW)
	else
		tab_close(image_preview)
}
