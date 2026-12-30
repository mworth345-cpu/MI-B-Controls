/// tl_value_is_string(valueid)
/// @arg valueid

function tl_value_is_string(vid)
{
	return (vid = e_value.ITEM_NAME ||
			vid = e_value.TEXT ||
			vid = e_value.TEXT_HALIGN ||
			vid = e_value.TEXT_VALIGN ||
			vid = e_value.TRANSITION ||
			vid = e_value.BG_BIOME ||
			(vid >= e_value.GRAPH_POS_X_TRANSITION && vid <= e_value.GRAPH_BEND_Z_TRANSITION))
}