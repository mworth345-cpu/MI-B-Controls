/// action_setting_idle_frame_cap(yes)
/// @arg yes
/// @desc v10 optimization, default OFF. Turning it off also clears any
/// pending idle skip immediately so the next frame always draws/presents.

function action_setting_idle_frame_cap(yes)
{
	setting_idle_frame_cap = yes
	idle_cap_skip_present = false
	idle_cap_last_activity = current_time
}
