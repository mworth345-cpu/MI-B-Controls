/// action_setting_motion_path_number_scale(value, add)
/// @desc v51 (Brooks): motion path frame-number display
/// scale in Settings -> Controls. Dragger passes (delta,
/// true), textbox passes (absolute, false), same pattern as
/// action_setting_move_speed. Clamped 0.5 to 3, 1 = normal.

function action_setting_motion_path_number_scale(val, add)
{
	setting_motion_path_number_scale = clamp(setting_motion_path_number_scale * add + val, 0.5, 3)
}
