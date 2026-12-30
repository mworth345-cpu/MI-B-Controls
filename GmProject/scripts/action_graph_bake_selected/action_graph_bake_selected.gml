/// action_graph_bake_selected(selectedval)
/// @desc Bake dropdown toggle: on (default) bakes only
/// the selected timeline, off bakes every timeline with
/// graph curves. All channels bake either way.

function action_graph_bake_selected(selectedval)
{
	timeline_graph_bake_selected = selectedval
}
