/// action_setting_gizmo_bend(value)
/// @arg value
/// @desc v14: bend gizmo appearance. 0 = follow tool mode (default),
/// 1 = always on, 2 = hidden. Viewport overlays toggle still hides all.

function action_setting_gizmo_bend(value)
{
	setting_gizmo_bend = clamp(value, 0, 2)
}
