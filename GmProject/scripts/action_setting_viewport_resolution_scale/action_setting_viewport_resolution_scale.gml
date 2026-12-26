/// action_setting_viewport_resolution_scale(value)
/// @arg value
/// @desc v10 optimization: internal viewport render scale. Only 1 / 0.75 /
/// 0.5 are valid; anything else falls back to 1 (100%, off). Applies next
/// frame: surfaces resize via surface_require, no restart, no state to reset
/// (render_samples resets itself on target-size change in render_update_samples).

function action_setting_viewport_resolution_scale(value)
{
	if (value = 0.75 || value = 0.5)
		setting_viewport_resolution_scale = value
	else
		setting_viewport_resolution_scale = 1
}
