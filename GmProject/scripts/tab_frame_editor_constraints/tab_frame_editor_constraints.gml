/// tab_frame_editor_constraints()

function tab_frame_editor_constraints()
{
	// Follow path
	tab_frame_editor_path()
	
	// Copy Transform constraints (v19)
	tab_frame_editor_copy_constraint()
	
	// Bend inverse kinematics (v23, MICB-style)
	tab_frame_editor_bend_ik()
	
	// Drivers (v23, Blender/HCl-style)
	tab_frame_editor_drivers()
	
	// Inverse kinematics
	tab_frame_editor_ik()
}
