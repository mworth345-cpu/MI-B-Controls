/// tab_control(height)
/// @arg height

function tab_control(height)
{
	tab_control_h = height
	
	if (tab_collumns)
	{
		dw = (tab_collumns_width - ((tab_collumns_count - 1) * ui_px(8))) / tab_collumns_count
		dx = tab_collumns_start_x + ceil(dw * (tab_collumns_index)) + (ui_px(8) * tab_collumns_index)
	}
}
