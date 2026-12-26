/// app_update_interface()

function app_update_interface()
{
	if (update_interface_wait)
	{
		interface_update_instant()
		update_interface_wait = false
	}

	// v9 metrics scaling: row heights scale with ui_scale. Compact is
	// decided by the physical window height (768 on Brooks's laptop is
	// compact at every scale; the scale then shrinks the compact rows:
	// 80% -> large 19px, small 16px, fonts 7.2pt).
	if (window_height <= 900 || setting_interface_compact)
	{
		ui_large_height = ui_px(24)
		ui_small_height = ui_px(20)
		window_compact = true
	}
	else
	{
		ui_large_height = ui_px(32)
		ui_small_height = ui_px(24)
		window_compact = false
	}
}
