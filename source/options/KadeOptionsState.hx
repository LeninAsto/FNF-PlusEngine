package options;

import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import states.MainMenuStateSelector;
import backend.StageData;

class KadeOptionsState extends MusicBeatState
{
	final categories:Array<String> = ['Gameplay', 'Appearance', 'Misc', 'Controls'];
	final entries:Array<Array<String>> = [
		['Gameplay', 'Adjust Delay and Combo', #if MODCHART_ALLOWED 'Modchart', #end],
		['Note Colors', 'Graphics', 'Visuals'],
		['Legacy', #if MODS_ALLOWED 'Mod Security', #end #if TRANSLATIONS_ALLOWED 'Language', #end],
		['Controls', #if mobile 'Mobile', #end]
	];
	var gameplayModSettings:Null<options.GameplayModSettings.GameplayModSettingsData>;
	var category:Int = 0;
	var selected:Int = 0;
	var inCategory:Bool = false;
	var tabs:Array<FlxText> = [];
	var tabBackgrounds:Array<FlxSprite> = [];
	var rows:FlxTypedGroup<FlxText>;
	var description:FlxText;
	var opening:Bool = false;

	override function create():Void
	{
		OptionsState.clearSubstateTransition();
		gameplayModSettings = GameplayModSettings.load();
		if (gameplayModSettings != null)
		{
			categories.push('Mod Settings');
			entries.push(['Mod Settings']);
		}
		persistentDraw = true;
		persistentUpdate = false;
		#if DISCORD_ALLOWED
		DiscordClient.changePresence(Language.getPhrase('options.common.presence', 'Options Menu'), null);
		#end
		var background = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		background.screenCenter();
		background.antialiasing = ClientPrefs.data.antialiasing;
		add(background);
		var panel = new FlxSprite(50, 40).makeGraphic(1180, 640, FlxColor.BLACK);
		panel.alpha = 0.5;
		add(panel);
		var tabWidth:Int = Std.int(1180 / categories.length);
		for (i in 0...categories.length)
		{
			var tabBg = new FlxSprite(50 + i * tabWidth, 40).makeGraphic(tabWidth, 64, FlxColor.BLACK);
			tabBg.alpha = 0.3;
			add(tabBg);
			tabBackgrounds.push(tabBg);
			var tab = new FlxText(50 + i * tabWidth, 55, tabWidth, categories[i] == 'Mod Settings' ? displayName(categories[i]) : categories[i], 28);
			tab.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			tab.borderSize = 2;
			add(tab);
			tabs.push(tab);
		}
		rows = new FlxTypedGroup<FlxText>();
		add(rows);
		var descBack = new FlxSprite(50, 632).makeGraphic(1180, 48, FlxColor.BLACK);
		descBack.alpha = 0.5;
		add(descBack);
		description = new FlxText(62, 642, 1156, '', 20);
		description.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		description.borderSize = 2;
		add(description);
		refresh();
		super.create();
		applyTouchPad();
	}

	function applyTouchPad():Void
	{
		if (touchPad != null)
		{
			removeTouchPad();
			touchPad = null;
			touchPadCam = null;
		}
		addTouchPad('LEFT_FULL', 'A_B_C');
		addTouchPadCamera();
	}

	function displayName(label:String):String
	{
		var fallback = switch (label)
		{
			case 'Note Colors': Language.getPhrase('notes', label);
			case 'Controls': Language.getPhrase('controls', label);
			case 'Graphics': Language.getPhrase('graphics_menu', 'Graphics Settings');
			case 'Visuals': Language.getPhrase('visuals_menu', 'Visual Settings');
			case 'Gameplay': Language.getPhrase('gameplay_menu', 'Gameplay Settings');
			case 'Legacy': Language.getPhrase('legacy_menu', 'Legacy Settings');
			case 'Mod Security': Language.getPhrase('mod_security_checks_menu', 'Mod Security Checks');
			case 'Mod Settings': 'Mod Settings';
			case 'Modchart': Language.getPhrase('modchart_menu', 'Modchart Settings');
			case 'Language': Language.getPhrase('language_menu', label);
			case 'Mobile': Language.getPhrase('mobile_settings', 'Mobile Settings');
			default: Language.getPhrase('options_$label', label);
		};
		return Language.getPhrase('options.categories.${label.toLowerCase().replace(' ', '_')}.name', fallback);
	}

	function refresh():Void
	{
		for (i in 0...tabs.length)
		{
			tabBackgrounds[i].color = i == category ? FlxColor.WHITE : FlxColor.BLACK;
			tabBackgrounds[i].alpha = i == category ? 0.2 : 0.3;
			tabs[i].alpha = i == category ? 1 : 0.6;
		}
		while (rows.members.length > 0)
		{
			var row = rows.members[0];
			rows.remove(row, true);
			row.destroy();
		}
		for (i in 0...entries[category].length)
		{
			var label = displayName(entries[category][i]);
			var row = new FlxText(72, 116 + i * 52, 1080, (inCategory && i == selected ? '> ' : '') + label, 30);
			row.setFormat(Paths.font('vcr.ttf'), 30, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			row.borderSize = 2;
			row.alpha = inCategory && i == selected ? 1 : 0.5;
			rows.add(row);
		}
		description.text = inCategory
			? Language.getPhrase('options.kade.choose_setting', 'Select a settings menu. Press Back to choose another category.')
			: Language.getPhrase('options.kade.choose_category', 'Choose a category, then press Accept.');
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (opening) return;
		if (!inCategory)
		{
			if (controls.UI_LEFT_P) changeCategory(-1);
			else if (controls.UI_RIGHT_P) changeCategory(1);
			else if (controls.ACCEPT || controls.UI_DOWN_P)
			{
				inCategory = true;
				selected = 0;
				refresh();
			}
			else if (controls.BACK) exitMenu();
		}
		else
		{
			if (controls.UI_UP_P) changeSelection(-1);
			else if (controls.UI_DOWN_P) changeSelection(1);
			else if (controls.BACK) { inCategory = false; refresh(); }
			else if (controls.ACCEPT) openEntry();
		}
		#if mobile
		if (!opening) handleTouch();
		#end
	}

	function changeCategory(delta:Int):Void
	{
		category = FlxMath.wrap(category + delta, 0, entries.length - 1);
		selected = 0;
		FlxG.sound.play(Paths.sound('scrollMenu'));
		refresh();
	}

	function changeSelection(delta:Int):Void
	{
		selected = FlxMath.wrap(selected + delta, 0, entries[category].length - 1);
		FlxG.sound.play(Paths.sound('scrollMenu'));
		refresh();
	}

	#if mobile
	function handleTouch():Void
	{
		if (opening || FlxG.touches == null || FlxG.touches.list == null) return;
		for (touch in FlxG.touches.list)
		{
			if (touch == null || !touch.justPressed) continue;
			var overPad = false;
			if (touchPad != null && touchPad.members != null && touchPadCam != null)
				for (button in touchPad.members)
					if (button != null && button.visible && touch.overlaps(button, touchPadCam)) { overPad = true; break; }
			if (overPad) continue;
			for (i in 0...tabs.length)
				if (touch.overlaps(tabBackgrounds[i]))
				{
					category = i; selected = 0; inCategory = true; refresh();
					return;
				}
			for (i in 0...rows.members.length)
				if (touch.overlaps(rows.members[i]))
				{
					selected = i; inCategory = true; refresh(); openEntry();
					return;
				}
		}
	}
	#end

	function openEntry():Void
	{
		if (opening) return;
		var label = entries[category][selected];
		if (label == 'Adjust Delay and Combo')
		{
			opening = true;
			MusicBeatState.switchState(ScriptableState.tryCreate('NoteOffsetState', new NoteOffsetState()));
			return;
		}
		opening = true;
		removeTouchPad();
		switch (label)
		{
			case 'Note Colors':
				if (ClientPrefs.data.noteRGB) openSubState(ScriptableSubstate.tryCreate('NotesColorSubState', new NotesColorSubState()));
				else openSubState(ScriptableSubstate.tryCreate('NotesSubState', new NotesSubState()));
			case 'Controls': openSubState(ScriptableSubstate.tryCreate('ControlsSubState', new ControlsSubState()));
			case 'Graphics': openSubState(ScriptableSubstate.tryCreate('GraphicsSettingsSubState', new GraphicsSettingsSubState()));
			case 'Visuals': openSubState(ScriptableSubstate.tryCreate('VisualsSettingsSubState', new VisualsSettingsSubState()));
			case 'Gameplay': openSubState(ScriptableSubstate.tryCreate('GameplaySettingsSubState', new GameplaySettingsSubState()));
			case 'Legacy': openSubState(ScriptableSubstate.tryCreate('LegacySettingsSubState', new LegacySettingsSubState()));
			#if MODS_ALLOWED
			case 'Mod Settings':
				if (gameplayModSettings != null) openSubState(new ModSettingsSubState(gameplayModSettings.settings, gameplayModSettings.folder, gameplayModSettings.name));
			case 'Mod Security': openSubState(ScriptableSubstate.tryCreate('ModSecurityChecksSubState', new ModSecurityChecksSubState()));
			#end
			#if MODCHART_ALLOWED
			case 'Modchart': openSubState(ScriptableSubstate.tryCreate('ModchartSettingsSubState', new ModchartSettingsSubState()));
			#end
			#if TRANSLATIONS_ALLOWED
			case 'Language': openSubState(ScriptableSubstate.tryCreate('LanguageSubState', new LanguageSubState()));
			#end
			#if mobile
			case 'Mobile': openSubState(ScriptableSubstate.tryCreate('MobileSettingsSubState', new mobile.options.MobileSettingsSubState()));
			#end
		}
	}

	override function closeSubState():Void
	{
		super.closeSubState();
		if (!opening) return;
		ClientPrefs.saveSettings();
		controls.isInSubstate = false;
		if (ClientPrefs.data.optionsMenuStyle != 'Kade')
		{
			MusicBeatState.switchState(OptionsState.createSelected());
			return;
		}
		opening = false;
		refresh();
		applyTouchPad();
	}

	function exitMenu():Void
	{
		opening = true;
		ClientPrefs.saveSettings();
		FlxG.sound.play(Paths.sound('cancelMenu'));
		if (OptionsState.onPlayState)
		{
			StageData.loadDirectory(PlayState.SONG);
			LoadingState.loadAndSwitchState(new PlayState());
			FlxG.sound.music.volume = 0;
		}
		else MusicBeatState.switchState(backend.MenuReturnState.takeOptionsReturn());
	}
}
