/// action_setting_gizmo_scale(value)
/// @arg value
/// @desc v11: scale gizmo appearance. 0 = follow tool mode (default),
/// 1 = always on (even when the tool/separate mode hides it),
/// 2 = hidden. The viewport overlays toggle still hides everything.

function action_setting_gizmo_scale(value)
{
	setting_gizmo_scale = clamp(value, 0, 2)
}
