/// tab_control_textfield([toplabel, [size]])
/// @arg [toplabel
/// @arg [size]]

function tab_control_textfield(toplabel = true, size = 24)
{
	tab_control(ui_px(size) + ((label_height + ui_px(8)) * toplabel))
}
