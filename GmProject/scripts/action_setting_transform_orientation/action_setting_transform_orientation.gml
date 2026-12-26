/// action_setting_transform_orientation()
/// Modal controls (Blender-style): cycle setting from Settings > Controls.

function action_setting_transform_orientation()
{
	setting_transform_orientation = (setting_transform_orientation + 1) mod 4
}
