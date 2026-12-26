/// trial_startup()

function trial_startup()
{
	globalvar trial_version;
	// v11: full version by default, no upgrade code. trial_version stays
	// false so no upgrade popup/gate can trigger (advanced mode, custom
	// watermark/render settings, export watermark defaults all unlocked).
	trial_version = false
}
