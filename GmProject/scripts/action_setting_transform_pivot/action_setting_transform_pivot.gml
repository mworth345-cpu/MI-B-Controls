/// action_setting_transform_pivot()
/// Modal controls (Blender-style): cycle setting from Settings > Controls.

function action_setting_transform_pivot()
{
	setting_transform_pivot = (setting_transform_pivot + 1) mod 3
}
