package options;

class LegacySettingsSubState extends BaseOptionsMenu
{
	public function new()
	{
		title = Language.getPhrase('options.menus.legacy.title', Language.getPhrase('legacy_menu', 'Legacy Settings'));
		rpcTitle = Language.getPhrase('options.menus.legacy.presence', 'Legacy Settings Menu');

		var option:Option = new Option('Legacy Pixel Hold Width', 'Use the older, wider pixel holds instead of the V-Slice width.', 'pixelHoldWidthLegacy', BOOL, null, 'legacy_pixel_hold_width');
		addOption(option);

		var option:Option = new Option('FPS Counter Style', 'Choose the Plus or classic Psych FPS counter.', 'fpsCounterStyle', STRING, ['Plus', 'Psych']);
		option.onChange = function() { if (Main.fpsVar != null) Main.fpsVar.applyPrefs(); };
		addOption(option);

		var option:Option = new Option('FPS Rainbow Color', 'Cycles the FPS counter through rainbow colors.', 'fpsRainbowColor', BOOL);
		option.onChange = function() { if (ClientPrefs.data.fpsRainbowColor) ClientPrefs.data.fpsInterpolateColor = false; };
		addOption(option);

		var option:Option = new Option('FPS Interpolate Color', 'Colors the FPS counter green, orange or red based on performance.', 'fpsInterpolateColor', BOOL);
		option.onChange = function() { if (ClientPrefs.data.fpsInterpolateColor) ClientPrefs.data.fpsRainbowColor = false; };
		addOption(option);

		var option:Option = new Option('Show Rendered Notes', 'Shows the number of visible and active notes during gameplay.', 'showRenderedNotes', BOOL);
		addOption(option);

		var option:Option = new Option('Skip Dense Botplay Scripts', 'Reduce script calls in very dense charts during botplay. Some mod effects may not run.', 'skipDenseBotplayScripts', BOOL);
		addOption(option);

		#if cpp
		var option:Option = new Option('Gameplay Garbage Collection', 'Allow automatic garbage collection during gameplay. Disabling it can increase memory usage; hxcpp may still collect under allocation pressure.', 'enableGameplayGC', BOOL);
		addOption(option);
		#if windows
		var option:Option = new Option('Chart Memory Guard', 'Stop dense charts near the private memory limit or when system RAM is low. Large allocations may briefly exceed the limit.', 'chartMemoryGuard', BOOL);
		addOption(option);
		var option:Option = new Option('Chart Memory Limit', 'Maximum private process memory for the chart guard, in GiB. The guard reserves 128 MiB of headroom.', 'chartMemoryLimitGB', FLOAT);
		option.minValue = 0.5;
		option.maxValue = 128;
		option.changeValue = 0.5;
		option.decimals = 1;
		option.displayFormat = '%v GiB';
		option.selectableCondition = () -> ClientPrefs.data.chartMemoryGuard;
		addOption(option);
		#end
		#end

		var option:Option = new Option('Use Psych Score Text', 'If checked, keeps the original Psych Engine score text format during gameplay.',
			'psychScoreText', BOOL);
		addOption(option);

		var option:Option = new Option('Vanilla Transition', 'If checked, uses the vanilla Psych Engine transition instead of the custom one.',
			'vanillaTransition', BOOL);
		addOption(option);

		var option:Option = new Option('Sticker Transition', 'If unchecked, stickers are won\'t show when exit',
		    'stickerTransition', BOOL);
		addOption(option);


        #if (cpp && windows)
		var option:Option = new Option('Instant Window Close', 'If checked, closing the game exits instantly instead of fading the window out.',
			'instantWindowClose', BOOL);
		addOption(option);
		#end

		var option:Option = new Option('Main Menu Style', 'Selects the standard layout or the Plus layout. Plus is opt-in.',
			'mainMenuStyle', STRING, ['Normal', 'Plus']);
		addOption(option);

		var option:Option = new Option('Freeplay Menu Style', 'Selects the classic Freeplay or the Plus layout. Plus is opt-in.',
			'freeplayMenuStyle', STRING, ['Normal', 'Plus']);
		addOption(option);

		var option:Option = new Option('Options Menu Style', 'Choose the Psych or Kade style for the options menu.',
			'optionsMenuStyle', STRING, ['Psych', 'Kade']);
		addOption(option);

		var option:Option = new Option('Script Deprecation Warnings',
			'If checked, deprecated Lua/HScript compatibility APIs will print warnings to the debug console. Disable to silence noisy mods.',
			'scriptWarns', BOOL);
		addOption(option);

		#if LUA_ALLOWED
		var option:Option = new Option('Legacy Lua Object Returns',
			'Preserves the old Psych Lua behavior when a callback returns an unsupported Haxe object.',
			'legacyLuaUnsupportedReturn', BOOL);
		addOption(option);
		#end

		var option:Option = new Option('Drag Character',
			'If checked, holding a character with mouse/touch screen will move the position, just like in Codename Engine.', 'cneStyleDragCharacter', BOOL);
		option.onChange = function()
		{
			ClientPrefs.saveSettings();
		};
		addOption(option);

		var option:Option = new Option('Drag Stage Camera',
		    'If unchecked, stage camera cannot be dragged with mouse/touch screen.\nUncheck this if you prefer old Psych style.', 'canDragCameraStage', BOOL);
		option.onChange = function()
		{
			ClientPrefs.saveSettings();
		};
		addOption(option);

		var option:Option = new Option('Results State at End', 'If unchecked, endSong will not transition to ResultsState in Freeplay/Story Mode.',
			'resultsStateAtEnd', BOOL);
		addOption(option);

		super();
	}
}

