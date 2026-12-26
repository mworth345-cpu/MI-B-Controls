/// action_setting_interface_scale(value)
/// @arg value
function action_setting_interface_scale_auto(enabled) {

	setting_interface_scale_auto = enabled
	if (enabled)
	{
		setting_interface_scale = clamp(interface_scale_default_get(), 0.7, 1.25)
		ui_metrics_apply(setting_interface_scale)
		interface_scale_set(setting_interface_scale)
	}

}
