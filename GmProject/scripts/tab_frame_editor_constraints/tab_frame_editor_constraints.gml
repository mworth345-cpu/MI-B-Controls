/// tab_frame_editor_constraints()

function tab_frame_editor_constraints()
{
	// Follow path
	tab_frame_editor_path()
	
	// Copy Transform constraints (v19)
	tab_frame_editor_copy_constraint()
	
	// Bend inverse kinematics (v23, MICB-style)
	tab_frame_editor_bend_ik()
	
	// IK Chain (v71, Brooks): multi-joint chain
	tab_frame_editor_ik_chain()
	
	// Drivers (v23, Blender/HCl-style)
	tab_frame_editor_drivers()

	// Limit constraint (v23, evaluated last)
	tab_frame_editor_limit()
	
	// Look-at constraint (v24)
	tab_frame_editor_look_at()
	
	// Inverse kinematics
	tab_frame_editor_ik()
	}
