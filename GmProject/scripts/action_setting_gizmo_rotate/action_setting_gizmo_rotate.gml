/// action_setting_gizmo_rotate(value)
/// @arg value
/// @desc v11: rotate gizmo appearance. 0 = follow tool mode (default),
/// 1 = always on (even when the tool/separate mode hides it),
/// 2 = hidden. The viewport overlays toggle still hides everything.

function action_setting_gizmo_rotate(value)
{
	setting_gizmo_rotate = clamp(value, 0, 2)
}
