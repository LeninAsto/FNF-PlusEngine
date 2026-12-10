package states.editors;

import backend.ui.EditorText;

import backend.WeekData;
import objects.Character;
import states.MainMenuStateSelector;
import states.FreeplayState;
import mobile.input.TouchScrollHandler;

class MasterEditorMenu extends MusicBeatState
{
	var options:Array<String> = [];

	var optionKeys:Array<String> = [
		'chart_editor',
		'character_editor',
		'stage_editor',
		'week_editor',
		'menu_character_editor',
		'dialogue_editor',
		'dialogue_portrait_editor',
		'note_splash_editor',
		'modchart_editor'
	];
	private var grpTexts:FlxTypedGroup<Alphabet>;
	private var directories:Array<String> = [null];

	private var curSelected = 0;
	private var curDirectory = 0;
	private var directoryTxt:FlxText;
	private var disabledTxt:FlxText;
	var touchHandler:TouchScrollHandler = new TouchScrollHandler();

	override function create()
	{
		FlxG.camera.bgColor = FlxColor.BLACK;
		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence(Language.getPhrase('editors.master.presence', 'Editors Main Menu'), null);
		#end

		buildOptions();

		var bg:FlxSprite = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.scrollFactor.set();
		bg.color = 0xFF353535;
		add(bg);

		grpTexts = new FlxTypedGroup<Alphabet>();
		add(grpTexts);

		for (i in 0...options.length)
		{
			var leText:Alphabet = new Alphabet(90, 320, options[i], true);
			leText.isMenuItem = true;
			leText.targetY = i;
			grpTexts.add(leText);
			leText.snapToPosition();
		}

		disabledTxt = new EditorText(90, 0, FlxG.width - 180,
			Language.getPhrase('editors.master.note_rgb_disabled', Language.getPhrase('note_rgb_disabled_editor', 'Note RGB is disabled!!!')), 24);
		disabledTxt.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		disabledTxt.borderSize = 2;
		disabledTxt.alpha = 0.75;
		disabledTxt.visible = false;
		add(disabledTxt);

		#if MODS_ALLOWED
		var textBG:FlxSprite = new FlxSprite(0, FlxG.height - 42).makeGraphic(FlxG.width, 42, 0xFF000000);
		textBG.alpha = 0.6;
		add(textBG);

		directoryTxt = new EditorText(textBG.x, textBG.y + 4, FlxG.width, '', 32);
		directoryTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		directoryTxt.scrollFactor.set();
		add(directoryTxt);

		for (folder in Mods.getModDirectories())
		{
			directories.push(folder);
		}

		var found:Int = directories.indexOf(Mods.currentModDirectory);
		if (found > -1)
			curDirectory = found;
		changeDirectory();
		#end
		changeSelection();

		FlxG.mouse.visible = false;

		super.create();

		addTouchPad('LEFT_FULL', 'A_B');
		addTouchPadCamera();
	}

	function buildOptions():Void
	{
		options = [
			Language.getPhrase('editors.master.items.chart_editor', Language.getPhrase('chart_editor', 'Chart Editor')),
			Language.getPhrase('editors.master.items.character_editor', Language.getPhrase('character_editor', 'Character Editor')),
			Language.getPhrase('editors.master.items.stage_editor', Language.getPhrase('stage_editor', 'Stage Editor')),
			Language.getPhrase('editors.master.items.week_editor', Language.getPhrase('week_editor', 'Week Editor')),
			Language.getPhrase('editors.master.items.menu_character_editor', Language.getPhrase('menu_character_editor', 'Menu Character Editor')),
			Language.getPhrase('editors.master.items.dialogue_editor', Language.getPhrase('dialogue_editor', 'Dialogue Editor')),
			Language.getPhrase('editors.master.items.dialogue_portrait_editor', Language.getPhrase('dialogue_portrait_editor', 'Dialogue Portrait Editor')),
			Language.getPhrase('editors.master.items.note_splash_editor', Language.getPhrase('note_splash_editor', 'Note Splash Editor')),
			Language.getPhrase('editors.master.items.modchart_editor', 'Modchart Editor'),
			Language.getPhrase('editors.master.items.script_stage_editor', 'Script Stage Editor')
		];
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if (FlxG.mouse.wheel != 0)
			changeSelection(-FlxG.mouse.wheel);
		if (controls.UI_UP_P || (touchPad != null && touchPad.buttonUp.justPressed))
		{
			changeSelection(-1);
		}
		if (controls.UI_DOWN_P || (touchPad != null && touchPad.buttonDown.justPressed))
		{
			changeSelection(1);
		}
		#if MODS_ALLOWED
		if (controls.UI_LEFT_P || (touchPad != null && touchPad.buttonLeft.justPressed))
		{
			changeDirectory(-1);
		}
		if (controls.UI_RIGHT_P || (touchPad != null && touchPad.buttonRight.justPressed))
		{
			changeDirectory(1);
		}
		#end

		if (controls.BACK || (touchPad != null && touchPad.buttonB.justPressed) #if android || FlxG.android.justReleased.BACK #end)
		{
			MusicBeatState.switchState(MainMenuStateSelector.create());
		}

		if (controls.ACCEPT || (touchPad != null && touchPad.buttonA.justPressed))
		{
			if (!canSelect(curSelected))
			{
				FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
				return;
			}

			switch (curSelected)
			{
				case 0: // Chart Editor
					LoadingState.loadAndSwitchState(new ChartingState(), false);
				case 1: // Character Editor
					LoadingState.loadAndSwitchState(new CharacterEditorState(Character.DEFAULT_CHARACTER, false));
				case 2: // Stage Editor
					LoadingState.loadAndSwitchState(new StageEditorState());
				case 3: // Week Editor
					MusicBeatState.switchStateFactory(() -> new WeekEditorState(), WeekEditorState);
				case 4: // Menu Character Editor
					MusicBeatState.switchStateFactory(() -> new MenuCharacterEditorState(), MenuCharacterEditorState);
				case 5: // Dialogue Editor
					LoadingState.loadAndSwitchState(new DialogueEditorState(), false);
				case 6: // Dialogue Portrait Editor
					LoadingState.loadAndSwitchState(new DialogueCharacterEditorState(), false);
				case 7: // Note Splash Editor
					MusicBeatState.switchStateFactory(() -> new NoteSplashEditorState(), NoteSplashEditorState);
				case 8: // Modchart Editor
					MusicBeatState.switchStateFactory(() -> new ModchartEditorState(), ModchartEditorState);
				case 9:
					LoadingState.loadAndSwitchState(new ScriptStageEditorState());
			}
			FlxG.sound.music.volume = 0;
			FreeplayState.destroyFreeplayVocals();
		}

		for (num => item in grpTexts.members)
		{
			if (item == null)
				continue;
			item.targetY = num - curSelected;
			item.alpha = canSelect(num) ? 0.6 : 0.25;
			if (item.targetY == 0)
				item.alpha = canSelect(num) ? 1 : 0.35;

			if (num == 7 && !canSelect(num))
			{
				disabledTxt.visible = true;
				disabledTxt.x = item.x;
				disabledTxt.y = item.y + item.height + 8;
			}
		}
		if (canSelect(7))
			disabledTxt.visible = false;
	}

	function changeSelection(change:Int = 0)
	{
		if (options == null || options.length == 0)
			return;
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		var direction:Int = change < 0 ? -1 : 1;
		var target:Int = curSelected + change;
		for (i in 0...options.length)
		{
			var next:Int = FlxMath.wrap(target + (i * direction), 0, options.length - 1);
			if (canSelect(next))
			{
				curSelected = next;
				return;
			}
		}
		curSelected = FlxMath.wrap(curSelected + change, 0, options.length - 1);
	}

	function getTouchOptionAt(x:Float, y:Float):Int
	{
		if (grpTexts == null)
			return TouchScrollHandler.NO_TARGET;
		for (index => item in grpTexts.members)
			if (item != null && x >= 0 && x <= FlxG.width
				&& y >= item.y - 18 && y <= item.y + Math.max(item.height, 68) + 18)
				return index;
		return TouchScrollHandler.NO_TARGET;
	}

	function onTouchOption(index:Int, x:Float, y:Float):Void
	{
		if (index != curSelected)
		{
			changeSelection(index - curSelected);
			return;
		}
		if (!canSelect(curSelected))
			return;

		switch (curSelected)
		{
			case 0: LoadingState.loadAndSwitchState(new ChartingState(), false);
			case 1: LoadingState.loadAndSwitchState(new CharacterEditorState(Character.DEFAULT_CHARACTER, false));
			case 2: LoadingState.loadAndSwitchState(new StageEditorState());
			case 3: MusicBeatState.switchStateFactory(() -> new WeekEditorState(), WeekEditorState);
			case 4: MusicBeatState.switchStateFactory(() -> new MenuCharacterEditorState(), MenuCharacterEditorState);
			case 5: LoadingState.loadAndSwitchState(new DialogueEditorState(), false);
			case 6: LoadingState.loadAndSwitchState(new DialogueCharacterEditorState(), false);
			case 7: MusicBeatState.switchStateFactory(() -> new NoteSplashEditorState(), NoteSplashEditorState);
			case 8: MusicBeatState.switchStateFactory(() -> new ModchartEditorState(), ModchartEditorState);
			case 9: LoadingState.loadAndSwitchState(new ScriptStageEditorState());
		}
		FlxG.sound.music.volume = 0;
		FreeplayState.destroyFreeplayVocals();
	}

	function canSelect(index:Int):Bool
		return index != 7 || ClientPrefs.data.noteRGB;

	#if MODS_ALLOWED
	function changeDirectory(change:Int = 0)
	{
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		curDirectory += change;

		if (curDirectory < 0)
			curDirectory = directories.length - 1;
		if (curDirectory >= directories.length)
			curDirectory = 0;

		WeekData.setDirectoryFromWeek();
		Mods.currentModDirectory = directories[curDirectory] != null ? directories[curDirectory] : '';
		Mods.editorModDirectory = Mods.currentModDirectory;
		Mods.pushGlobalMods();
		if (directories[curDirectory] == null || directories[curDirectory].length < 1)
			directoryTxt.text = Language.getPhrase('editors.master.no_mod_directory',
				Language.getPhrase('no_mod_directory_loaded', '< No Mod Directory Loaded >'));
		else
		{
			directoryTxt.text = Language.getPhrase('editors.master.loaded_mod_directory',
				Language.getPhrase('loaded_mod_directory', '< Loaded Mod Directory: {1} >'), [Mods.currentModDirectory]);
		}
		directoryTxt.text = directoryTxt.text.toUpperCase();
	}
	#end
}

