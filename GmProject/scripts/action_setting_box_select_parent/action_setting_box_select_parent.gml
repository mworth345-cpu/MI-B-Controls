/// action_setting_box_select_parent(value, add)
/// @arg value
/// @arg add
/// @desc v91 (Brooks): "Viewport box-selects parent" slider,
/// 1-100%. Stored as a fraction (0.01-1, default 0.7 = the
/// old fixed 70% rule). Same draw_meter value/add shape as the
/// watermark sliders. 1% steps: the threshold is only compared
/// once when a Shift+B box is released, so there is no lag or
/// instability to snap away.

function action_setting_box_select_parent(val, add)
{
	setting_box_select_parent = clamp(round((setting_box_select_parent * add + val / 100) * 100) / 100, 0.01, 1)
}
