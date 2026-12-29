/// action_setting_graph_curve_thickness(value, add)
/// @arg value
/// @arg add
/// @desc Curve thickness in pixels, clamped here as well
/// as in the dragger (unlimited values cannot exceed it).

function action_setting_graph_curve_thickness(val, add)
{
	setting_graph_curve_thickness = clamp(round(setting_graph_curve_thickness * add + val), 1, 6)
}
