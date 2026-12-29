/// action_setting_graph_curve_resolution(value, add)
/// @arg value
/// @arg add
/// @desc Curve resolution: most samples drawn between two
/// keys. Clamped here as well as in the dragger, so the
/// unlimited-values setting cannot push it past the limit
/// and slow the graph down on a weak laptop.

function action_setting_graph_curve_resolution(val, add)
{
	setting_graph_curve_resolution = clamp(round(setting_graph_curve_resolution * add + val), 4, 64)
}
