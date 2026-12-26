/// action_setting_interface_scale(value)
function action_setting_interface_scale(argument0) {

	setting_interface_scale = clamp(argument0, 0.7, 1.25)
	setting_interface_scale_auto = false
	// v9 metrics scaling: applies live - fonts re-rasterise at the new
	// size and every central metric (panels, rows, padding, headers)
	// rescales next frame. No surface/coordinate transform, no restart.
	ui_metrics_apply(setting_interface_scale)
	interface_scale_set(setting_interface_scale)
	with (obj_panel) // no stale animated panel sizes after scale change
	{
		size_ani = 1
		size_real_ani = size_real
	}

}
