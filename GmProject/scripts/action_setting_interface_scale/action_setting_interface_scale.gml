/// action_setting_interface_scale(value)
function action_setting_interface_scale(argument0) {

	setting_interface_scale = clamp(argument0, 0.7, 1.5)
	window_width = -1 // force layout reflow at new scale
	with (obj_panel) // v6: no stale animated panel sizes after scale change
	{
		size_ani = 1
		size_real_ani = size_real
	}
	setting_interface_scale_auto = false
	interface_scale_set(setting_interface_scale) // Modal controls (Blender-style) build: actually apply it (upstream only set the variable)

}
