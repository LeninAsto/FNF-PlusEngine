package options;

import objects.Note;
import objects.StrumNote;
import objects.NoteSplash;

class VisualsSettingsSubState extends BaseOptionsMenu
{
	var noteOptionID:Int = -1;
	var noteSkinOption:Option = null;
	var splashSkinOption:Option = null;
	var themeModeOption:Option = null;
	var accentColorOption:Option = null;
	var nfRatingOption:Option = null;
	var comboStackingOption:Option = null;
	var notes:FlxTypedGroup<StrumNote>;
	var splashes:FlxTypedGroup<NoteSplash>;
	var noteY:Float = 90;
	var lastNonCustomAccent:String = 'Purple';

	public function new()
	{
		title = Language.getPhrase('options.menus.visuals.title', Language.getPhrase('visuals_menu', 'Visuals Settings'));
		rpcTitle = Language.getPhrase('options.menus.visuals.presence', 'Visuals Settings Menu'); // for Discord Rich Presence
		lastNonCustomAccent = OptionsMenuTheme.normalizeAccent(ClientPrefs.data.menuAccentColor);
		if (lastNonCustomAccent == 'Custom')
			lastNonCustomAccent = 'Purple';

		// for note skins and splash skins
		notes = new FlxTypedGroup<StrumNote>();
		splashes = new FlxTypedGroup<NoteSplash>();
		for (i in 0...Note.colArray.length)
		{
			var note:StrumNote = new StrumNote(370 + (560 / Note.colArray.length) * i, -200, i, 0);
			changeNoteSkin(note);
			notes.add(note);

			var splash:NoteSplash = new NoteSplash(0, 0, NoteSplash.resolveNoteSplashPath(null, PlayState.isPixelStage));
			splash.inEditor = true;
			splash.babyArrow = note;
			splash.ID = i;
			splash.kill();
			splashes.add(splash);
		}

		var noteSkins:Array<String> = getNoteSkinsList();
		if (noteSkins.length > 0)
		{
			ClientPrefs.data.noteSkin = resolveStringOptionValue(noteSkins, ClientPrefs.data.noteSkin, ClientPrefs.defaultData.noteSkin);
			var option:Option = new Option('Note Skins:', "Select your prefered Note skin.", 'noteSkin', STRING, noteSkins);
			addOption(option);
			option.onChange = onChangeNoteSkin;
			noteSkinOption = option;
			noteOptionID = optionsArray.length - 1;
		}

		var noteSplashes:Array<String> = getSplashSkinsList();
		if (noteSplashes.length > 0)
		{
			ClientPrefs.data.splashSkin = resolveStringOptionValue(noteSplashes, ClientPrefs.data.splashSkin, ClientPrefs.defaultData.splashSkin);
			var option:Option = new Option('Note Splashes:', "Select your prefered Note Splash variation.", 'splashSkin', STRING, noteSplashes);
			addOption(option);
			option.onChange = onChangeSplashSkin;
			splashSkinOption = option;
		}

		var option:Option = new Option('Note Splash Opacity', 'How much transparent should the Note Splashes be.', 'splashAlpha', PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);
		option.onChange = playNoteSplashes;

		var option:Option = new Option('RGB Notes', 'If unchecked, uses Classic Psych 0.6.3-style note colors and root note assets.', 'noteRGB', BOOL);
		addOption(option);
		option.onChange = function()
		{
			syncSkinOptions();
			onChangeNoteSkin();
			onChangeSplashSkin();
		};

		var option:Option = new Option('Hide HUD', 'If checked, hides most HUD elements.', 'hideHud', BOOL);
		addOption(option);

		var option:Option = new Option('Hide Sustain Splash', 'If checked, hides Sustain Splash', 'hideSustainSplash', BOOL);
		addOption(option);

		var option:Option = new Option('Judgement Counter', 'Shows a counter for each judgement and misses during gameplay.', 'showJudgementCounter', BOOL, null, 'judgement_counter');
		addOption(option);
		option.onChange = function()
		{
			if (PlayState.instance != null) PlayState.instance.refreshJudgementCounter();
		};

		var option:Option = new Option('Show Key Viewer', 'If checked, shows a key viewer displaying which keys are being pressed.', 'showKeyViewer', BOOL);
		addOption(option);

		var option:Option = new Option('Key Viewer Color:', 'Select the color for the key viewer buttons.', 'keyViewerColor', STRING, [
			'Gray', 'Red', 'Blue', 'Green', 'Purple', 'Orange', 'Pink', 'Cyan', 'White', 'Black'
		]);
		addOption(option);
		option.onChange = onChangeKeyViewerColor;

		var option:Option = new Option('Accent Color:', 'Choose a preset accent color or open the custom color picker.', 'menuAccentColor', STRING,
			OptionsMenuTheme.ACCENT_CHOICES.copy(), 'accent_color');
		addOption(option);
		option.onChange = onChangeAccentColor;
		accentColorOption = option;

		var option:Option = new Option('Time Bar:', "What should the Time Bar display?", 'timeBarType', STRING,
			['Time Left', 'Time Elapsed', 'Song Name', 'Disabled']);
		addOption(option);

		var option:Option = new Option('Gradient Time Bar', "If checked, the time bar will be shaded according to the color of the character icon.",
			'shadedTimeBar', BOOL);
		addOption(option);

		var option:Option = new Option('Flashing Lights', "Uncheck this if you're sensitive to flashing lights!", 'flashing', BOOL);
		addOption(option);

		#if VIDEOS_ALLOWED
		var option:Option = new Option('Title Intro Video', 'If checked, plays the intro video before the title intro once per launch.',
			'titleIntroVideo', BOOL);
		addOption(option);
		#end

		var option:Option = new Option('Camera Zooms', "If unchecked, the camera won't zoom in on a beat hit.", 'camZooms', BOOL);
		addOption(option);

		var option:Option = new Option('Score Text Grow on Hit', "If unchecked, disables the Score text growing\neverytime you hit a note.", 'scoreZoom', BOOL);
		addOption(option);

		var option:Option = new Option('Icon Bounce Type', "Changes the way the health icons bounce.", 'iconBounceType', STRING,
			['Old', 'Kade', 'D&B', 'NF', 'Codename', 'Default']);
		addOption(option);

		var option:Option = new Option('Time Text Bump', 'If unchecked, disables the time text bump animation on beat.', 'timeBump', BOOL);
		addOption(option);

		var option:Option = new Option('Show Version Text on Gameplay', 'If checked, shows the version text during gameplay.', 'showVersionText', BOOL);
		addOption(option);

		var option:Option = new Option('Abbreviate Score', 'If enabled, the score will be abbreviated (e.g. 10.00K, 1.00M).', 'abbreviateScore', BOOL);
		addOption(option);

		var option:Option = new Option('Dynamic Combo Digits',
			'If checked, the combo will appear with two digits in first combo, and only\nwhen it reaches 100 combo will it become three digits.',
			'dynamicCombo', BOOL);
		addOption(option);

		var option:Option = new Option('NF Rating Style', 'If checked, ratings and combo numbers bop in place instead of flying/fading.', 'nfRatingStyle',
			BOOL);
		nfRatingOption = option;
		option.selectableCondition = () -> !ClientPrefs.data.runOnLightVisual;
		option.onChange = syncPerformanceHitEffects;
		addOption(option);

		var option:Option = new Option('Health Bar Opacity', 'How much transparent should the health bar and icons be.', 'healthBarAlpha', PERCENT);
		option.scrollSpeed = 1.6;
		option.minValue = 0.0;
		option.maxValue = 1;
		option.changeValue = 0.1;
		option.decimals = 1;
		addOption(option);

		var option:Option = new Option('Smooth Health Bar', 'If checked, the health bar will move smoothly instead of instantly.', 'smoothHealthBar', BOOL);
		addOption(option);

		var option:Option = new Option('Smooth Health Bug', 'Allows health icons to move beyond the bar when health briefly exceeds its bounds, then smoothly return.', 'smoothHealthBug', BOOL);
		addOption(option);

		var option:Option = new Option('Show Watermark', 'If checked, shows the watermark on screen.', 'showWatermark', BOOL);
		addOption(option);
		option.onChange = onChangeWatermark;

		var option:Option = new Option('Pause Music:', "What song do you prefer for the Pause Screen?", 'pauseMusic', STRING,
			['None', 'Tea Time', 'Breakfast', 'Breakfast (Pico)']);
		addOption(option);
		option.onChange = onChangePauseMusic;

		#if CHECK_FOR_UPDATES
		var option:Option = new Option('Check for Updates', 'On Release builds, turn this on to check for updates when you start the game.',
			'checkForUpdates', BOOL);
		addOption(option);
		#end

		#if DISCORD_ALLOWED
		var option:Option = new Option('Discord Rich Presence',
			'Select full activity, game only, or disabled.', 'discordRPCMode', STRING, ['Normal', 'Game Only', 'Disabled']);
		addOption(option);
		option.onChange = DiscordClient.check;
		#end

		var option:Option = new Option('Unfriendly Results State',
		    "Uncheck this to show friendly version of PERFECT result instead of unfriendly version on ResultsState", 'naughtynessResults', BOOL);
		addOption(option);

		var option:Option = new Option('Combo Stacking',
			"If unchecked, Ratings and Combo won't stack, saving on System Memory and making them easier to read", 'comboStacking', BOOL);
		comboStackingOption = option;
		option.selectableCondition = () -> !ClientPrefs.data.runOnLightVisual && !ClientPrefs.data.nfRatingStyle;
		option.onChange = syncPerformanceHitEffects;
		addOption(option);

		var option:Option = new Option('Show Rating Sprite', 'If unchecked, hides the rating sprite popup when hitting notes.', 'showRating', BOOL);
		addOption(option);
		option.onChange = syncPopupVisibility;

		var option:Option = new Option('Show Combo Sprite', 'If unchecked, hides the COMBO sprite popup when hitting notes.', 'showCombo', BOOL);
		addOption(option);
		option.onChange = syncPopupVisibility;

		var option:Option = new Option('Show Combo Numbers', 'If unchecked, hides combo number popups when hitting notes.', 'showComboNum', BOOL);
		addOption(option);
		option.onChange = syncPopupVisibility;

		var option:Option = new Option('Show Early/Late Sprites',
			'Shows Early or Late tags on the top corners of the rating sprite depending on hit timing.', 'showTimingTags', BOOL);
		addOption(option);
		option.onChange = syncPopupVisibility;

		var option:Option = new Option('Show Minus, Dot, K and M Sprites',
		    'Shows Minus, Dot, K and M at the rating sprite.', 'showMinusDotKM', BOOL);
		addOption(option);
		option.onChange = syncPopupVisibility;

		var option:Option = new Option('Show Hit MS', 'Shows the millisecond timing error next to judgement popups.', 'showHitMs', BOOL);
		addOption(option);
		option.onChange = syncPopupVisibility;

		var option:Option = new Option('Performance Hit Effects', 'Uses pooled hit effects for smoother gameplay on mobile. NF Rating Style and Combo Stacking are unavailable while it is enabled.', 'runOnLightVisual', BOOL);
		option.selectableCondition = () -> !ClientPrefs.data.nfRatingStyle && !ClientPrefs.data.comboStacking;
		option.onChange = function()
		{
			syncPerformanceHitEffects();
		};
		addOption(option);
		// The base menu has not built its checkbox groups yet, so this constructor
		// path must normalize data only; visual refresh belongs to onChange.
		normalizePerformanceHitEffects();

		var option:Option = new Option('Combo and Rating in camGame',
			'If enabled, Combo and Ratings will be rendered in the camGame layer instead of camHUD.', 'comboInGame', BOOL);
		addOption(option);
		option.onChange = function()
		{
			if (PlayState.instance != null && PlayState.instance.comboGroup != null)
			{
				PlayState.instance.comboGroup.cameras = [
					ClientPrefs.data.comboInGame ? PlayState.instance.camGame : PlayState.instance.camHUD
				];
			}
		};

		var option:Option = new Option('Show End Countdown', 'If checked, shows a countdown in the last seconds of the song.', 'endCountdown', BOOL);
		addOption(option);

		var option:Option = new Option('End Countdown Seconds', 'How many seconds before the song ends the countdown appears (10-30).', 'endCountSecs',
			INT);
		option.displayFormat = '%vs';
		option.scrollSpeed = 1;
		option.minValue = 10;
		option.maxValue = 30;
		option.changeValue = 1;
		option.decimals = 0;
		addOption(option);

		var option:Option = new Option('Pause Countdown', 'If checked, resuming from pause plays a countdown similar to the intro countdown.',
			'pauseCountdown', BOOL);
		addOption(option);

		var option:Option = new Option('Hey Intro', 'If checked, BF and GF automatically do the Hey! animation when the countdown says Go!', 'heyIntro', BOOL);
		addOption(option);

		var option:Option = new Option('Break Timer', 'If checked, a timer appears when the next notes are still far away.', 'breakTimer', BOOL);
		addOption(option);

		#if windows
		var option:Option = new Option('Change Window Border Color With Note Hit',
			'Can change the color of the window border when you hit a note.\\n(Only for Windows 11, sry)', 'changeWindowBorderColorWithNoteHit', BOOL);
		addOption(option);
		#end

		super();
		add(notes);
		add(splashes);
		syncSkinOptions();
		for (note in notes)
			if (note != null)
			{
				FlxTween.cancelTweensOf(note);
				note.y = noteY;
			}
		notesShown = true;
		setPreviewActive(true);
	}

	var notesShown:Bool = false;
	var lastPreviewVariable:String = null;

	override function changeSelection(change:Int = 0)
	{
		super.changeSelection(change);

		var previewVariable:String = curOption != null ? curOption.variable : null;
		var shouldShowPreview:Bool = previewVariable == 'noteSkin' || previewVariable == 'splashSkin' || previewVariable == 'splashAlpha';

		if (shouldShowPreview)
		{
			setPreviewActive(true);
			if (!notesShown)
			{
				for (note in notes.members)
				{
					if (note == null)
						continue;
					FlxTween.cancelTweensOf(note);
					FlxTween.tween(note, {y: noteY}, Math.abs(note.y / (200 + noteY)) / 3, {ease: FlxEase.quadInOut});
				}
			}
			notesShown = true;
			if (previewVariable != lastPreviewVariable && previewVariable.startsWith('splash') && notes.members[0] != null && Math.abs(notes.members[0].y - noteY) < 25)
				playNoteSplashes();
		}
		else
		{
			if (notesShown)
			{
				for (note in notes.members)
				{
					if (note == null)
						continue;
					FlxTween.cancelTweensOf(note);
					FlxTween.tween(note, {y: -200}, Math.abs(note.y / (200 + noteY)) / 3, {ease: FlxEase.quadInOut});
				}
				hideNoteSplashes();
			}
			notesShown = false;
		}

		lastPreviewVariable = previewVariable;
	}

	var changedMusic:Bool = false;

	function onChangePauseMusic()
	{
		if (ClientPrefs.data.pauseMusic == 'None')
			FlxG.sound.music.volume = 0;
		else
			FlxG.sound.playMusic(Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic)));

		changedMusic = true;
	}

	function onChangeNoteSkin()
	{
		notes.forEachAlive(function(note:StrumNote)
		{
			changeNoteSkin(note);
			note.centerOffsets();
			note.centerOrigin();
		});
	}

	function syncSkinOptions():Void
	{
		refreshNoteSkinOptionList();
		refreshSplashSkinOptionList();
		refreshOptionAlphas();
	}

	function changeNoteSkin(note:StrumNote)
	{
		var skin:String = Note.resolveNoteSkinPath(null, PlayState.isPixelStage);

		note.texture = skin; // Load texture and anims (setter calls reloadNote automatically)
		note.playAnim('static');
	}

	function getNoteSkinsList():Array<String>
	{
		return buildSkinOptionList('images/noteSkins/list.txt', ClientPrefs.defaultData.noteSkin);
	}

	function getSplashSkinsList():Array<String>
	{
		return buildSkinOptionList('images/noteSplashes/list.txt', ClientPrefs.defaultData.splashSkin);
	}

	function buildSkinOptionList(preferredPath:String, defaultValue:String):Array<String>
	{
		var list:Array<String> = [];
		addSkinOption(list, defaultValue);

		var preferred:Array<String> = Mods.mergeAllTextsNamed(preferredPath);
		for (value in preferred)
			addSkinOption(list, value);
		return list;
	}

	function addSkinOption(list:Array<String>, value:String):Void
	{
		if (value == null)
			return;
		value = value.trim();
		if (value.length > 0 && !list.contains(value))
			list.push(value);
	}

	function resolveStringOptionValue(list:Array<String>, current:String, defaultValue:String):String
	{
		if (list.contains(current))
			return current;
		if (list.contains(defaultValue))
			return defaultValue;
		return list.length > 0 ? list[0] : defaultValue;
	}

	function refreshStringOptionVisual(option:Option)
	{
		if (option == null || option.child == null)
			return;
		option.text = option.displayFormat.replace('%v', option.getValue()).replace('%d', option.defaultValue);
	}

	function refreshNoteSkinOptionList()
	{
		if (noteSkinOption == null)
			return;
		var noteSkins:Array<String> = getNoteSkinsList();
		if (noteSkins.length <= 0)
			return;
		noteSkinOption.options = noteSkins;
		var resolved:String = resolveStringOptionValue(noteSkins, ClientPrefs.data.noteSkin, ClientPrefs.defaultData.noteSkin);
		noteSkinOption.curOption = noteSkins.indexOf(resolved);
		if (noteSkinOption.curOption < 0)
			noteSkinOption.curOption = 0;
		noteSkinOption.setValue(resolved);
		refreshStringOptionVisual(noteSkinOption);
	}

	function refreshSplashSkinOptionList()
	{
		if (splashSkinOption == null)
			return;
		var splashSkins:Array<String> = getSplashSkinsList();
		if (splashSkins.length <= 0)
			return;
		splashSkinOption.options = splashSkins;
		var resolved:String = resolveStringOptionValue(splashSkins, ClientPrefs.data.splashSkin, ClientPrefs.defaultData.splashSkin);
		splashSkinOption.curOption = splashSkins.indexOf(resolved);
		if (splashSkinOption.curOption < 0)
			splashSkinOption.curOption = 0;
		splashSkinOption.setValue(resolved);
		refreshStringOptionVisual(splashSkinOption);
	}

	function onChangeSplashSkin()
	{
		if (NoteSplash.splashesDisabled())
		{
			hideNoteSplashes();
			return;
		}

		var skin:String = NoteSplash.resolveNoteSplashPath(null, PlayState.isPixelStage);
		for (splash in splashes)
			splash.loadSplash(skin);

		playNoteSplashes();
	}

	function playNoteSplashes()
	{
		if (!notesShown || NoteSplash.splashesDisabled())
		{
			hideNoteSplashes();
			return;
		}

		splashes.visible = true;
		splashes.active = true;
		var rand:Int = 0;
		if (splashes.members[0] != null && splashes.members[0].maxAnims > 1)
			rand = FlxG.random.int(0, splashes.members[0].maxAnims - 1); // For playing the same random animation on all 4 splashes

		for (splash in splashes)
		{
			splash.revive();

			splash.spawnSplashNote(0, 0, splash.ID, null, false);
			if (splash.maxAnims > 1)
				splash.noteData = splash.noteData % Note.colArray.length + (rand * Note.colArray.length);

			var anim:String = splash.playDefaultAnim();
			var conf = splash.config.animations.get(anim);
			var offsets:Array<Float> = [0, 0];

			var minFps:Int = 22;
			var maxFps:Int = 26;
			if (conf != null)
			{
				offsets = conf.offsets;

				minFps = conf.fps[0];
				if (minFps < 0)
					minFps = 0;

				maxFps = conf.fps[1];
				if (maxFps < 0)
					maxFps = 0;
			}

			splash.offset.set(10, 10);
			if (offsets != null)
			{
				splash.offset.x += offsets[0];
				splash.offset.y += offsets[1];
			}

			if (splash.animation.curAnim != null)
				splash.animation.curAnim.frameRate = FlxG.random.int(minFps, maxFps);
		}
	}

	function hideNoteSplashes():Void
	{
		for (splash in splashes)
		{
			if (splash == null)
				continue;
			FlxTween.cancelTweensOf(splash);
			splash.kill();
		}
		splashes.visible = false;
		splashes.active = false;
	}

	function setPreviewActive(value:Bool):Void
	{
		if (notes != null)
		{
			notes.visible = value;
			notes.active = value;
		}
		if (splashes != null)
		{
			splashes.visible = value;
			splashes.active = value;
		}
	}

	function syncPopupVisibility()
	{
		if (PlayState.instance != null)
		{
			PlayState.instance.showRating = ClientPrefs.data.showRating;
			PlayState.instance.showCombo = ClientPrefs.data.showCombo;
			PlayState.instance.showComboNum = ClientPrefs.data.showComboNum;
		}
		ClientPrefs.saveSettings();
	}

	override function destroy()
	{
		if (changedMusic && !OptionsState.onPlayState)
			FlxG.sound.playMusic(Paths.music('freakyMenu'), 1, true);
		Note.globalRgbShaders = [];
		super.destroy();
	}


	function onChangeWatermark()
	{
		Main.refreshWatermark();
	}

	function syncPerformanceHitEffects():Void
	{
		normalizePerformanceHitEffects();
		reloadCheckboxes();
		refreshOptionAlphas();
		ClientPrefs.saveSettings();
	}

	inline function normalizePerformanceHitEffects():Void
	{
		if (ClientPrefs.data.runOnLightVisual)
		{
			ClientPrefs.data.nfRatingStyle = false;
			ClientPrefs.data.comboStacking = false;
		}
		else if (ClientPrefs.data.nfRatingStyle)
			ClientPrefs.data.comboStacking = false;
	}

	function onChangeKeyViewerColor()
	{
		if (PlayState.instance != null && PlayState.instance.keyViewer != null)
		{
			PlayState.instance.keyViewer.updateKeyColors();
		}
	}

	function onChangeThemeMode()
	{
		ClientPrefs.syncThemeModeFlags();
		OptionsMenuTheme.syncAccent();
		ClientPrefs.saveSettings();
	}

	function onChangeAccentColor()
	{
		ClientPrefs.data.menuAccentColor = OptionsMenuTheme.normalizeAccent(ClientPrefs.data.menuAccentColor);
		if (ClientPrefs.data.menuAccentColor != 'Custom')
		{
			lastNonCustomAccent = ClientPrefs.data.menuAccentColor;
			OptionsMenuTheme.syncAccent();
			ClientPrefs.saveSettings();
			return;
		}

		var previousAccentChoice = lastNonCustomAccent;
		var previousCustomColor = ClientPrefs.data.menuAccentColorCustom;
		openSubState(backend.ScriptableSubstate.tryCreate('ThemeAccentColorSubState',
			new ThemeAccentColorSubState(ClientPrefs.data.menuAccentColorCustom, function(color:Int)
			{
				ClientPrefs.data.menuAccentColor = 'Custom';
				ClientPrefs.data.menuAccentColorCustom = color;
				OptionsMenuTheme.syncAccent();
			}, function()
			{
				ClientPrefs.data.menuAccentColor = 'Custom';
				OptionsMenuTheme.syncAccent();
				ClientPrefs.saveSettings();
				refreshAccentOptionVisual();
			}, function()
			{
				ClientPrefs.data.menuAccentColor = previousAccentChoice;
				ClientPrefs.data.menuAccentColorCustom = previousCustomColor;
				OptionsMenuTheme.syncAccent();
				refreshAccentOptionVisual();
				ClientPrefs.saveSettings();
			})));
	}

	function refreshAccentOptionVisual():Void
	{
		if (accentColorOption == null)
			return;
		accentColorOption.curOption = accentColorOption.options.indexOf(ClientPrefs.data.menuAccentColor);
		if (accentColorOption.curOption < 0)
			accentColorOption.curOption = 0;
		refreshStringOptionVisual(accentColorOption);
	}
}

