/// action_setting_interface_scale(value)
function action_setting_interface_scale(argument0) {

	setting_interface_scale = argument0
	setting_interface_scale_auto = false
	interface_scale_set(setting_interface_scale) // Modal controls (Blender-style) build: actually apply it (upstream only set the variable)

}
