package states.editors;

import backend.ui.EditorText;

import flixel.FlxSubState;
import flixel.util.FlxSave;
import flixel.util.FlxSort;
import flixel.util.FlxSpriteUtil;
import flixel.util.FlxStringUtil;
import flixel.util.FlxDestroyUtil;
import flixel.input.keyboard.FlxKey;
import lime.utils.Assets;
import lime.utils.Float32Array;
import lime.media.AudioBuffer;
import flash.media.Sound;
import flash.geom.Rectangle;
import haxe.Json;
import haxe.Exception;
import haxe.io.Bytes;
import states.editors.content.MetaNote;
import states.editors.content.VSlice;
import states.editors.content.Prompt;
import states.editors.content.*;
import backend.Song;
import backend.StageData;
import backend.Difficulty;
import backend.Highscore;
import backend.AssetLoader;
import backend.AudioTempo;
import backend.native.NativeAudio;
import objects.Character;
import objects.HealthIcon;
import objects.Note;
import objects.StrumNote;
#if mobile
import mobile.backend.StorageUtil;
#end

using DateTools;

typedef UndoStruct =
{
	var action:UndoAction;
	var data:Dynamic;
}

private class GridPointer {
	public var x:Float = 0;
	public var y:Float = 0;
	public var justPressed:Bool = false;
	public var justReleased:Bool = false;
	public var shiftHeld:Bool = false;
	public var selectHeld:Bool = false;
	public var altHeld:Bool = false;
	public function new() {}
}

typedef WaveformCache =
{
	var buffer:AudioBuffer;
	var start:Int;
	var end:Int;
	var rows:Int;
	var data:Array<Array<Array<Float>>>;
}

enum abstract UndoAction(String)
{
	var ADD_NOTE = 'Add Note';
	var DELETE_NOTE = 'Delete Note';
	var MOVE_NOTE = 'Move Note';
	var SELECT_NOTE = 'Select Note';
}

enum abstract ChartingTheme(String)
{
	var LIGHT = 'light';
	var DARK = 'dark';
	var DEFAULT = 'default';
	var VSLICE = 'vslice';
	var CUSTOM = 'custom';
}

enum abstract WaveformTarget(String)
{
	var INST = 'inst';
	var PLAYER = 'voc';
	var OPPONENT = 'opp';
}

class ChartingState extends MusicBeatState implements PsychUIEventHandler.PsychUIEvent
{
	public static final defaultEvents:Array<Array<String>> = [
		['', "Nothing. Yep, that's right."], // Always leave this one empty pls
		['Change BPM', 'Changes the tempo at this event time.\nValue 1: new BPM.'],
		[
			'Dadbattle Spotlight',
			"Used in Dad Battle,\nValue 1: 0/1 = ON/OFF,\n2 = Target Dad\n3 = Target BF"
		],
		[
			'Hey!',
			"Plays the \"Hey!\" animation from Bopeebo,\nValue 1: BF = Only Boyfriend, GF = Only Girlfriend,\nSomething else = Both.\nValue 2: Custom animation duration,\nleave it blank for 0.6s"
		],
		[
			'Set GF Speed',
			"Sets GF head bopping speed,\nValue 1: 1 = Normal speed,\n2 = 1/2 speed, 4 = 1/4 speed etc.\nUsed on Fresh during the beatbox parts.\n\nWarning: Value must be integer!"
		],
		[
			'Philly Glow',
			"Exclusive to Week 3\nValue 1: 0/1/2 = OFF/ON/Reset Gradient\n \nNo, i won't add it to other weeks."
		],
		['Kill Henchmen', "For Mom's songs, don't use this please, i love them :("],
		[
			'Add Camera Zoom',
			"Used on MILF on that one \"hard\" part\nValue 1: Camera zoom add (Default: 0.015)\nValue 2: UI zoom add (Default: 0.03)\nLeave the values blank if you want to use Default."
		],
		['BG Freaks Expression', "Should be used only in \"school\" Stage!"],
		['Trigger BG Ghouls', "Should be used only in \"schoolEvil\" Stage!"],
		[
			'Play Animation',
			"Plays an animation on a Character,\nonce the animation is completed,\nthe animation changes to Idle\n\nValue 1: Animation to play.\nValue 2: Character (Dad, BF, GF)"
		],
		[
			'Camera Follow Pos',
			"Value 1: X\nValue 2: Y\n\nThe camera won't change the follow point\nafter using this, for getting it back\nto normal, leave both values blank."
		],
		[
			'Alt Idle Animation',
			"Sets a specified postfix after the idle animation name.\nYou can use this to trigger 'idle-alt' if you set\nValue 2 to -alt\n\nValue 1: Character to set (Dad, BF or GF)\nValue 2: New postfix (Leave it blank to disable)"
		],
		[
			'Screen Shake',
			"Value 1: Camera shake\nValue 2: HUD shake\n\nEvery value works as the following example: \"1, 0.05\".\nThe first number (1) is the duration.\nThe second number (0.05) is the intensity."
		],
		[
			'Change Character',
			"Value 1: Character to change (Dad, BF, GF)\nValue 2: New character's name"
		],
		[
			'Change Scroll Speed',
			"Value 1: Scroll Speed Multiplier (1 is default)\nValue 2: Time it takes to change fully in seconds."
		],
		['Set Property', "Value 1: Variable name\nValue 2: New value"],
		[
			'Play Sound',
			"Value 1: Sound file name\nValue 2: Volume (Default: 1), ranges from 0 to 1"
		],
		[
			'Set Camera Bopping',
			"Sets how camera should bop.\nValue 1: Frequency (in beats)\nValue 2: Intensity scale (1 for default)"
		],
		[
			'Lyric Event',
			"Displays a lyric text in the middle of the screen.\\n in Value 1 makes a new line.\nValue 1: Text to display (leave blank to fade out).\nValue 2: Text color, optionally followed by | and a background color (example: white | #000000)."
		],
		[
			'Add Secondary Icon',
			"Value 1: Side of Health Bar (Dad, BF)\nValue 2: Swap position of BF and GF icons when GF Sing (true, false)"
		],
		[
			'Change UI',
			"Change noteskin and notesplash.\nValue 1: Noteskin name (leave blank to keep current)\nValue 2: Notesplash name (leave blank to keep current)"
		],
		[
			'Change Stage UI',
			"Change stageUI.\nValue 1: New stageUI name (Leave blank to revert to original stageUI)"
		]
	];

	public static function getEventIconPath(eventName:Null<String>):String
	{
		if (eventName == null || eventName.trim().length < 1)
			return 'editors/events/eventIcon';

		final wanted = eventName.trim().toLowerCase();
		for (index in 1...defaultEvents.length)
		{
			final hardcodedName = defaultEvents[index][0];
			if (hardcodedName != null && hardcodedName.toLowerCase() == wanted)
				return 'editors/events/$index';
		}
		return 'editors/events/scripted';
	}

	public static var keysArray:Array<FlxKey> = [ONE, TWO, THREE, FOUR, FIVE, SIX, SEVEN, EIGHT]; // Used for Vortex Editor
	public static var SHOW_EVENT_COLUMN = true;
	public static var GRID_COLUMNS_PER_PLAYER = 4;
	public static var GRID_PLAYERS = 2;
	public static var GRID_SIZE = 40;

	final BACKUP_EXT = '.bkp';

	public var quantizations:Array<Int> = [4, 8, 12, 16, 20, 24, 32, 48, 64, 96, 192];
	public var quantColors:Array<FlxColor> = [
		0xFFDF0000,
		0xFF4040CF,
		0xFFAF00AF,
		0xFFFFAF00,
		0xFFFFFFFF,
		0xFFFFA0FF,
		0xFFFF6030,
		0xFF00CFCF,
		0xFF00CF00,
		0xFF9F9F9F,
		0xFF3F3F3F,
	];

	var curQuant(default, set):Int = 16;

	function set_curQuant(v:Int)
	{
		curQuant = v;
		updateVortexColor();
		return curQuant;
	}

	function updateVortexColor()
		vortexIndicator.color = quantColors[
			Std.int(FlxMath.bound(quantizations.indexOf(curQuant), 0, quantColors.length - 1))
		];

	function updateVortexIndicatorPosition():Void
	{
		if (vortexIndicator == null || gridBg == null)
			return;

		vortexIndicator.x = gridBg.x - vortexIndicator.width - 6;
		if (timeLine != null)
			vortexIndicator.y = timeLine.y + ((timeLine.height - vortexIndicator.height) * 0.5);
		else
			vortexIndicator.y = (FlxG.height - vortexIndicator.height) * 0.5;
	}

	var sectionFirstNoteID:Int = 0;
	var sectionFirstEventID:Int = 0;
	var curSec:Int = 0;

	var chartEditorSave:FlxSave;
	var mainBox:PsychUIBox;
	var mainBoxPosition:FlxPoint = FlxPoint.get(930, 40);
	var infoBox:PsychUIBox;
	var infoBoxPosition:FlxPoint = FlxPoint.get(1000, 445);
	var upperBox:PsychUIBox;
	var upperMenuLayouts:Map<String, backend.ui.PsychUIVerticalMenu> = [];

	var camUI:FlxCamera;

	var prevGridBg:ChartingGridSprite;
	var gridBg:ChartingGridSprite;
	var nextGridBg:ChartingGridSprite;
	var waveformSprite:FlxSprite;
	var waveformSprites:Map<WaveformTarget, FlxSprite> = new Map();
	var scrollY:Float = 0;

	var zoomList:Array<Float> = [0.25, 0.5, 1, 2, 3, 4, 6, 8, 12, 16, 24];
	var curZoom:Float = 1;

	var mustHitIndicator:FlxSprite;
	var eventIcon:FlxSprite;
	var icons:Array<HealthIcon> = [];

	var events:Array<EventMetaNote> = [];
	var notes:Array<MetaNote> = [];

	var behindRenderedNotes:FlxTypedGroup<MetaNote> = new FlxTypedGroup<MetaNote>();
	var curRenderedNotes:FlxTypedGroup<MetaNote> = new FlxTypedGroup<MetaNote>();
	var movingNotes:FlxTypedGroup<MetaNote> = new FlxTypedGroup<MetaNote>();
	var eventLockOverlay:FlxSprite;
	var vortexIndicator:FlxSprite;
	var strumLineNotes:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	var dummyArrow:FlxSprite;
	var isMovingNotes:Bool = false;
	var movingNotesLastData:Int = 0;
	var movingNotesLastY:Float = 0;

	var vocals:FlxSound = new FlxSound();
	var opponentVocals:FlxSound = new FlxSound();

	var timeLine:FlxSprite;
	var infoText:FlxText;

	var autoSaveIcon:FlxSprite;
	var outputToast:ChartEditorToast;
	var extraLineDropDown:PsychUIDropDownMenu;
	var extraLineIdInput:PsychUIInputText;
	var extraLineCharacterDropDown:PsychUIDropDownMenu;
	var extraLineVisibleCheck:PsychUICheckBox;
	var extraLineXInput:PsychUIInputText;
	var extraLineYInput:PsychUIInputText;
	var extraLineScaleInput:PsychUIInputText;
	var extraLineSpacingInput:PsychUIInputText;
	var extraAddButton:PsychUIButton;
	var extraRemoveButton:PsychUIButton;
	var selectedExtraLine:Int = 0;

	var selectionStart:FlxPoint = FlxPoint.get();
	var selectionBox:FlxSprite;

	var _shouldReset:Bool = true;

	static inline var HIGH_BPM_WARNING:Float = 250;
	static final MAX_EDITOR_BPM:Float = Math.POSITIVE_INFINITY;
	static inline final MIN_STRUM_TIME:Float = -5000;

	public function new(?shouldReset:Bool = true)
	{
		this._shouldReset = shouldReset;
		super();
	}

	inline function chartPhrase(key:String, fallback:String, ?values:Array<Dynamic>):String
	{
		return Language.getPhrase('editors.charting.$key', fallback, values);
	}

	inline function eventDescription(eventName:String, fallback:String):String
	{
		var key:String = options.Option.normalizeTranslationKey(eventName);
		if (key.length < 1)
			key = 'none';
		return chartPhrase('events.$key', fallback);
	}

	function localizeTabs(box:PsychUIBox, group:String):Void
	{
		if (box == null)
			return;
		for (tab in box.tabs)
			if (tab != null && tab.text != null)
				tab.text.text = chartPhrase('tabs.$group.${tab.name.toLowerCase()}', tab.name);
	}

	var bg:FlxSprite;
	var theme:ChartingTheme = DEFAULT;

	var copiedNotes:Array<Dynamic> = [];
	var copiedEvents:Array<Dynamic> = [];

	var _keysPressedBuffer:Array<Bool> = [];
	var gridPointer:GridPointer = new GridPointer();

	var tipBg:FlxSprite;
	var fullTipText:FlxText;

	var vortexEnabled:Bool = false;
	var waveformEnabled:Bool = false;
	var waveformTarget:WaveformTarget = INST; // Legacy save fallback.
	var waveformTargets:Array<WaveformTarget> = [INST];
	var waveformGeneralVoices:Bool = false;
	var lilStage:FlxSprite;
	var lilBf:FlxSprite;
	var lilOpp:FlxSprite;
	var lilBfHoldEnd:Float = -1;
	var lilOppHoldEnd:Float = -1;
	var lilBfActionEnd:Float = -1;
	var lilOppActionEnd:Float = -1;

	// Drag & Drop
	var dragDropOverlay:FlxSprite;
	var dragDropText:FlxText;
	var droppedFilePath:String = null;
	var selectedEventBox:PsychUIBox;
	var selectedEventPanelText:FlxText;

	override function create()
	{
		backend.SongLoadPlan.clear();
		if (Difficulty.list.length < 1)
			Difficulty.resetList();
		_keysPressedBuffer.resize(keysArray.length);

		if (_shouldReset)
			Conductor.songPosition = 0;
		persistentUpdate = false;
		FlxG.mouse.visible = true;
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);

		vocals.autoDestroy = false;
		vocals.looped = true;
		opponentVocals.autoDestroy = false;
		opponentVocals.looped = true;

		initPsychCamera();
		camUI = new FlxCamera();
		camUI.bgColor.alpha = 0;
		FlxG.cameras.add(camUI, false);

		chartEditorSave = new FlxSave();
		chartEditorSave.bind('chart_editor_data', CoolUtil.getSavePath());

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		bg.scrollFactor.set();
		add(bg);

		if (chartEditorSave.data.autoSave != null)
			autoSaveCap = chartEditorSave.data.autoSave;
		if (chartEditorSave.data.backupLimit != null)
			backupLimit = chartEditorSave.data.backupLimit;
		if (chartEditorSave.data.vortexInitFixed == null)
		{
			chartEditorSave.data.vortex = true;
			chartEditorSave.data.vortexInitFixed = true;
			chartEditorSave.flush();
		}
		vortexEnabled = chartEditorSave.data.vortex;

		if (chartEditorSave.data.customBgColor == null)
			chartEditorSave.data.customBgColor = '303030';
		if (chartEditorSave.data.customGridColors == null || chartEditorSave.data.customGridColors.length < 2)
			chartEditorSave.data.customGridColors = ['DFDFDF', 'BFBFBF'];
		if (chartEditorSave.data.customNextGridColors == null || chartEditorSave.data.customNextGridColors.length < 2)
			chartEditorSave.data.customNextGridColors = ['5F5F5F', '4A4A4A'];
		changeTheme(chartEditorSave.data.theme != null ? chartEditorSave.data.theme : DEFAULT, false);

		refreshStrumGridMetrics();
		createGrids();

		waveformSprite = createWaveformSprite(INST);
		createWaveformSprite(PLAYER);
		createWaveformSprite(OPPONENT);

		lilStage = new FlxSprite(100, 432).loadGraphic(Paths.image('editors/buddies/lilStage'));
		lilStage.scrollFactor.set();
		lilBf = createLilBuddy('editors/buddies/lilBf', true);
		lilOpp = createLilBuddy('editors/buddies/lilOpp');
		for (buddy in [lilStage, lilBf, lilOpp])
		{
			buddy.antialiasing = ClientPrefs.data.antialiasing;
			buddy.visible = chartEditorSave.data.showLilBuddies != false;
			add(buddy);
		}

		dummyArrow = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		dummyArrow.setGraphicSize(GRID_SIZE, GRID_SIZE);
		dummyArrow.updateHitbox();
		dummyArrow.scrollFactor.x = 0;
		add(dummyArrow);

		vortexIndicator = new FlxSprite(gridBg.x - GRID_SIZE, FlxG.height / 2).loadGraphic(Paths.image('editors/vortex_indicator'));
		vortexIndicator.setGraphicSize(GRID_SIZE);
		vortexIndicator.updateHitbox();
		vortexIndicator.scrollFactor.set();
		vortexIndicator.active = false;
		updateVortexColor();
		add(strumLineNotes);

		add(behindRenderedNotes);
		add(curRenderedNotes);
		add(movingNotes);

		eventLockOverlay = new FlxSprite(gridBg.x, 0).makeGraphic(1, 1, FlxColor.BLACK);
		eventLockOverlay.alpha = 0.6;
		eventLockOverlay.visible = false;
		eventLockOverlay.scrollFactor.x = 0;
		eventLockOverlay.scale.x = GRID_SIZE;
		eventLockOverlay.updateHitbox();
		add(eventLockOverlay);

		timeLine = new FlxSprite(gridBg.x, 0).makeGraphic(1, 1, FlxColor.WHITE);
		timeLine.setGraphicSize(Std.int(gridBg.width), 4);
		timeLine.updateHitbox();
		timeLine.screenCenter(Y);
		timeLine.scrollFactor.set();
		add(timeLine);
		add(vortexIndicator);

		var startX:Float = gridBg.x;
		var startY:Float = FlxG.height / 2;
		vortexIndicator.visible = strumLineNotes.visible = strumLineNotes.active = vortexEnabled;
		if (SHOW_EVENT_COLUMN)
			startX += GRID_SIZE;
		updateVortexIndicatorPosition();

		for (i in 0...Std.int(GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER))
		{
			var note:StrumNote = new StrumNote(startX + (GRID_SIZE * i), startY, i % GRID_COLUMNS_PER_PLAYER, 0);
			note.scrollFactor.set();
			note.playAnim('static');
			note.alpha = 0.4;
			note.updateHitbox();
			if (note.width > note.height)
				note.setGraphicSize(GRID_SIZE);
			else
				note.setGraphicSize(0, GRID_SIZE);

			note.updateHitbox();
			note.x += GRID_SIZE / 2 - note.width / 2;
			note.y += GRID_SIZE / 2 - note.height / 2;
			strumLineNotes.add(note);
		}

		var columns:Int = 0;
		var iconX:Float = gridBg.x;
		var iconY:Float = 50;
		if (SHOW_EVENT_COLUMN)
		{
			eventIcon = new FlxSprite(0, iconY).loadGraphic(Paths.image(getEventIconPath('')));
			eventIcon.antialiasing = ClientPrefs.data.antialiasing;
			eventIcon.alpha = 0.6;
			eventIcon.setGraphicSize(30, 30);
			eventIcon.updateHitbox();
			eventIcon.scrollFactor.set();
			add(eventIcon);
			eventIcon.x = iconX + (GRID_SIZE * 0.5) - eventIcon.width / 2;
			iconX += GRID_SIZE;

			columns++;
		}

		mustHitIndicator = FlxSpriteUtil.drawTriangle(new FlxSprite(0, iconY - 20).makeGraphic(16, 16, FlxColor.TRANSPARENT), 0, 0, 16);
		mustHitIndicator.scrollFactor.set();
		mustHitIndicator.flipY = true;
		mustHitIndicator.offset.x += mustHitIndicator.width / 2;
		add(mustHitIndicator);

		var gridStripes:Array<Int> = [];
		for (i in 0...GRID_PLAYERS)
		{
			if (columns > 0)
				gridStripes.push(columns);
			columns += GRID_COLUMNS_PER_PLAYER;

			var icon:HealthIcon = new HealthIcon();
			icon.autoAdjustOffset = false;
			icon.y = iconY;
			icon.alpha = 0.6;
			icon.scrollFactor.set();
			icon.scale.set(0.3, 0.3);
			icon.updateHitbox();
			icon.ID = i + 1;
			add(icon);
			icons.push(icon);

			icon.x = iconX + GRID_SIZE * (GRID_COLUMNS_PER_PLAYER / 2) - icon.width / 2;
			iconX += GRID_SIZE * GRID_COLUMNS_PER_PLAYER;
		}
		prevGridBg.stripes = nextGridBg.stripes = gridBg.stripes = gridStripes;

		selectionBox = new FlxSprite().makeGraphic(1, 1, FlxColor.CYAN);
		selectionBox.alpha = 0.4;
		selectionBox.blend = ADD;
		selectionBox.scrollFactor.set();
		selectionBox.visible = false;
		add(selectionBox);

		infoBox = new PsychUIBox(infoBoxPosition.x #if mobile - 900 #end, infoBoxPosition.y #if mobile - 250 #end, 220, 220, ['Information']);
		localizeTabs(infoBox, 'panels');
		infoBox.scrollFactor.set();
		infoBox.cameras = [camUI];
		infoText = new EditorText(15, 15, 230, '', 16);
		infoText.scrollFactor.set();
		infoBox.getTab('Information').menu.add(infoText);
		add(infoBox);

		selectedEventBox = new PsychUIBox(12, 150, 280, 170, ['Events']);
		localizeTabs(selectedEventBox, 'panels');
		selectedEventBox.scrollFactor.set();
		selectedEventBox.cameras = [camUI];
		selectedEventBox.canMove = true;
		selectedEventBox.minimizeOnFocusLost = false;
		selectedEventBox.selectedName = 'Events';
		add(selectedEventBox);

		selectedEventPanelText = new EditorText(10, 10, 250, chartPhrase('ui.select_an_event_to_inspect_its_stacked_values', 'Select an event to inspect its stacked values.'), 14);
		selectedEventPanelText.setFormat(Paths.font('vcr.ttf'), 14, 0xFFE0E0E0, LEFT);
		selectedEventPanelText.scrollFactor.set();
		selectedEventBox.getTab('Events').menu.add(selectedEventPanelText);

		mainBox = new PsychUIBox(mainBoxPosition.x, mainBoxPosition.y, 340, 380, ['Charting', 'Data', 'Events', 'Note', 'Section', 'Song', 'Strums', 'Meta', 'BPM']);
		mainBox.tabColumns = 4;
		mainBox.redrawDropdown = false;
		mainBox.tabHeight = 28;
		mainBox.updateTabs();
		localizeTabs(mainBox, 'main');
		mainBox.selectedName = 'Song';
		mainBox.scrollFactor.set();
		mainBox.cameras = [camUI];
		add(mainBox);

		autoSaveIcon = new FlxSprite(50).loadGraphic(Paths.image('editors/autosave'));
		autoSaveIcon.screenCenter(Y);
		autoSaveIcon.scale.set(0.6, 0.6);
		autoSaveIcon.antialiasing = ClientPrefs.data.antialiasing;
		autoSaveIcon.scrollFactor.set();
		autoSaveIcon.alpha = 0;
		add(autoSaveIcon);

		// Drag & Drop overlay
		dragDropOverlay = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		dragDropOverlay.alpha = 0.8;
		dragDropOverlay.scrollFactor.set();
		dragDropOverlay.visible = false;
		dragDropOverlay.cameras = [camUI];
		add(dragDropOverlay);

		dragDropText = new EditorText(0, 0, FlxG.width - 40, chartPhrase('ui.drop_json_file_here_to_load_chart_or_events', 'Drop JSON file here\nto load chart or events'), 36);
		dragDropText.setFormat(Paths.font('vcr.ttf'), 36, FlxColor.WHITE, CENTER);
		dragDropText.setBorderStyle(OUTLINE, FlxColor.BLACK, 3);
		dragDropText.scrollFactor.set();
		dragDropText.screenCenter();
		dragDropText.visible = false;
		dragDropText.cameras = [camUI];
		add(dragDropText);

		#if desktop
		@:privateAccess
		if (FlxG.stage != null && FlxG.stage.window != null)
		{
			FlxG.stage.window.onDropFile.add(onDropFile);
		}
		#end

		// save data positions for the UI boxes
		if (chartEditorSave.data.mainBoxPosition != null && chartEditorSave.data.mainBoxPosition.length > 1)
			mainBox.setPosition(chartEditorSave.data.mainBoxPosition[0], chartEditorSave.data.mainBoxPosition[1]);
		if (chartEditorSave.data.infoBoxPosition != null && chartEditorSave.data.infoBoxPosition.length > 1)
			infoBox.setPosition(chartEditorSave.data.infoBoxPosition[0], chartEditorSave.data.infoBoxPosition[1]);
		keepEditorPanelsSeparate();

		upperBox = new PsychUIBox(40, 40, 330, 300, ['File', 'Edit', 'View']);
		localizeTabs(upperBox, 'menu');
		upperBox.scrollFactor.set();
		upperBox.isMinimized = true;
		upperBox.minimizeOnFocusLost = true;
		upperBox.canMove = false;
		upperBox.cameras = [camUI];
		upperBox.bg.visible = false;
		add(upperBox);

		outputToast = new ChartEditorToast(camUI);
		add(outputToast);

		if (PlayState.SONG == null) // Atleast try to avoid crashes
		{
			openNewChart();
		}

		updateJsonData();

		// TABS
		////// for main box
		addChartingTab();
		addDataTab();
		addEventsTab();
		addNoteTab();
		addSectionTab();
		addSongTab();
		addStrumsTab();
		addMetaTab();
		addBPMTab();

		////// for upper box
		addFileTab();
		addEditTab();
		addViewTab();
		for (tab in upperBox.tabs)
			upperMenuLayouts.set(tab.name, new backend.ui.PsychUIVerticalMenu(tab.menu));
		//

		loadMusic();
		reloadNotesDropdowns();
		if (!_shouldReset)
		{
			vocals.time = opponentVocals.time = FlxG.sound.music.time = Conductor.songPosition - Conductor.offset;
			if (FlxG.sound.music.time >= vocals.length)
				vocals.pause();
			if (FlxG.sound.music.time >= opponentVocals.length)
				opponentVocals.pause();
		}

		reloadNotes();
		updateGridVisibility();

		// CHARACTERS FOR THE DROP DOWNS
		var gameOverCharacters:Array<String> = loadFileList('characters/', 'data/characterList.txt');
		var characterList:Array<String> = gameOverCharacters.filter((name:String) -> (!name.endsWith('-dead') && !name.endsWith('-death')));
		playerDropDown.list = characterList;
		opponentDropDown.list = characterList;
		girlfriendDropDown.list = characterList;

		gameOverCharacters.insert(0, '');
		gameOverCharacters.sort(function(a:String, b:String)
		{
			if ((a == '' || a.endsWith('-dead') || a.endsWith('-death')) && !(b == '' || b.endsWith('-dead') || b.endsWith('-death')))
				return -1; // Prioritize "-dead" or "-death" characters
			return 0;
		});
		gameOverCharDropDown.list = gameOverCharacters;

		stageDropDown.list = loadFileList('stages/', 'data/stageList.txt');
		onChartLoaded();

		var tipText:FlxText = new EditorText(FlxG.width - 210, FlxG.height - 30, 200,
			chartPhrase('help.open', 'Press {1} for Help', [(controls.mobileC) ? 'F' : 'F1']), 20);
		tipText.cameras = [camUI];
		tipText.setFormat(null, 16, FlxColor.WHITE, RIGHT);
		tipText.borderColor = FlxColor.BLACK;
		tipText.scrollFactor.set();
		tipText.borderSize = 1;
		tipText.active = false;
		add(tipText);

		tipBg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		tipBg.cameras = [camUI];
		tipBg.scale.set(FlxG.width, FlxG.height);
		tipBg.updateHitbox();
		tipBg.scrollFactor.set();
		tipBg.visible = tipBg.active = false;
		tipBg.alpha = 0.6;
		add(tipBg);

		fullTipText = new EditorText(0, 0, FlxG.width - 200);
		fullTipText.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER);
		fullTipText.cameras = [camUI];
		fullTipText.scrollFactor.set();
		fullTipText.visible = fullTipText.active = false;
		fullTipText.text = controls.mobileC ? chartPhrase('help.mobile',
			"Up/Down - Move Conductor's Time\nLeft/Right - Change Sections\nUp/Down (On The Right) - Decrease/Increase Note Sustain Length\nHold Y to Increase/Decrease move by 4x\n\nC - Preview Chart\nA - Playtest Chart\nX - Stop/Resume Song\n\nHold H and touch to Select Note(s)\nZ - Hide Action TouchPad Buttons\nV/D - Zoom in/out") : chartPhrase('help.desktop',
			"W/S/Mouse Wheel - Move Conductor's Time\nA/D - Change Sections\nQ/E - Decrease/Increase Note Sustain Length\nHold Shift/Alt to Increase/Decrease move by 4x\n\nF12 - Preview Chart\nEnter - Playtest Chart\nSpace - Stop/Resume song\n\nAlt + Click - Select Note(s)\nShift + Click - Select/Unselect Note(s)\nRight Click - Selection Box\n\nR - Reset Section\nShift + R - Go Back to the Start of the Song\nZ/X - Zoom in/out\nLeft/Right - Change Snap\n\nCtrl + Z - Undo\nCtrl + Y - Redo\nCtrl + X - Cut Selected Notes\nCtrl + C - Copy Selected Notes\nCtrl + V - Paste Copied Notes\nCtrl + A - Select all in current Section\nCtrl + S - Quicksave");
		#if FLX_PITCH
		fullTipText.text += '\n' + chartPhrase(controls.mobileC ? 'help.pitch_mobile' : 'help.pitch_desktop', controls.mobileC
			? 'G - Reset Song Playback Rate'
			: 'Left Bracket / Right Bracket - Change Song Playback Rate\nALT + Left Bracket / Right Bracket - Reset Song Playback Rate');
		#end
		fullTipText.screenCenter();
		add(fullTipText);
		addTouchPad('LEFT_FULL', 'CHART_EDITOR');
		super.create();
	}

	var gridColors:Array<FlxColor>;
	var gridColorsOther:Array<FlxColor>;

	function changeTheme(changeTo:ChartingTheme, ?doSave:Bool = true)
	{
		var oldTheme:ChartingTheme = theme;
		theme = changeTo;
		chartEditorSave.data.theme = changeTo;
		if (doSave)
			chartEditorSave.flush();

		switch (theme)
		{
			case LIGHT:
				bg.color = 0xFFA0A0A0;
				gridColors = [0xFFDFDFDF, 0xFFBFBFBF];
				gridColorsOther = [0xFF5F5F5F, 0xFF4A4A4A];
			case DARK:
				bg.color = 0xFF222222;
				gridColors = [0xFF3F3F3F, 0xFF2F2F2F];
				gridColorsOther = [0xFF1F1F1F, 0xFF111111];
			case VSLICE:
				bg.color = 0xFF673AB7;
				gridColors = [0xFFD0D0D0, 0xFFAFAFAF];
				gridColorsOther = [0xFF595959, 0xFF464646];
			case CUSTOM:
				bg.color = CoolUtil.colorFromString(chartEditorSave.data.customBgColor);
				gridColors = [
					CoolUtil.colorFromString(chartEditorSave.data.customGridColors[0]),
					CoolUtil.colorFromString(chartEditorSave.data.customGridColors[1])
				];
				gridColorsOther = [
					CoolUtil.colorFromString(chartEditorSave.data.customNextGridColors[0]),
					CoolUtil.colorFromString(chartEditorSave.data.customNextGridColors[1])
				];
			default:
				bg.color = 0xFF303030;
				gridColors = [0xFFDFDFDF, 0xFFBFBFBF];
				gridColorsOther = [0xFF5F5F5F, 0xFF4A4A4A];
		}

		if (theme != oldTheme || theme == CUSTOM)
		{
			if (gridBg != null)
			{
				gridBg.loadGrid(gridColors[0], gridColors[1]);
				gridBg.vortexLineEnabled = vortexEnabled;
				gridBg.vortexLineSpace = GRID_SIZE * 4 * curZoom;
			}
			if (prevGridBg != null)
			{
				prevGridBg.loadGrid(gridColorsOther[0], gridColorsOther[1]);
				prevGridBg.vortexLineEnabled = vortexEnabled;
				prevGridBg.vortexLineSpace = GRID_SIZE * 4 * curZoom;
			}
			if (nextGridBg != null)
			{
				nextGridBg.loadGrid(gridColorsOther[0], gridColorsOther[1]);
				nextGridBg.vortexLineEnabled = vortexEnabled;
				nextGridBg.vortexLineSpace = GRID_SIZE * 4 * curZoom;
			}
		}
	}

	function openNewChart()
	{
		var song:SwagSong = {
			song: 'Test',
			events: [],
			bpm: 150,
			needsVoices: true,
			speed: 1,
			offset: 0,
			notes: [ChartEditorTiming.createBlankSection(150, true)],

			player1: 'bf',
			player2: 'dad',
			gfVersion: 'gf',
			stage: 'stage',
			format: 'psych_v1'
		};
		Song.chartPath = null;
		loadChart(song);
	}

	function prepareReload()
	{
		updateJsonData();
		loadMusic();
		reloadNotes();
		onChartLoaded();
		updateHeads(true);

		autoSaveTime = 0;
		Conductor.songPosition = 0;
		if (FlxG.sound.music != null)
			FlxG.sound.music.time = 0;
		curSec = 0;
		loadSection();
		forceDataUpdate = true;
	}

	function onChartLoaded()
	{
		if (PlayState.SONG == null)
			return;

		// SONG TAB
		songNameInputText.text = PlayState.SONG.song;
		allowVocalsCheckBox.checked = (PlayState.SONG.needsVoices != false); // If the song for some reason does not have this value, it will be set to true

		bpmStepper.value = PlayState.SONG.bpm;
		scrollSpeedStepper.value = PlayState.SONG.speed;
		audioOffsetStepper.value = Reflect.hasField(PlayState.SONG, 'offset') ? PlayState.SONG.offset : 0;
		Conductor.offset = audioOffsetStepper.value;

		playerDropDown.selectedLabel = PlayState.SONG.player1;
		opponentDropDown.selectedLabel = PlayState.SONG.player2;
		girlfriendDropDown.selectedLabel = PlayState.SONG.gfVersion;
		stageDropDown.selectedLabel = PlayState.SONG.stage;
		StageData.loadDirectory(PlayState.SONG);
		loadSongMetaForEditor();
		updateSongMetaInputs();

		// DATA TAB
		gameOverCharDropDown.selectedLabel = PlayState.SONG.gameOverChar;
		gameOverSndInputText.text = PlayState.SONG.gameOverSound;
		gameOverLoopInputText.text = PlayState.SONG.gameOverLoop;
		gameOverRetryInputText.text = PlayState.SONG.gameOverEnd;

		noRGBCheckBox.checked = (PlayState.SONG.disableNoteRGB == true);

		noteTextureInputText.text = PlayState.SONG.arrowSkin;
		noteSplashesInputText.text = PlayState.SONG.splashSkin;
	}

	var noteSelectionSine:Float = 0;
	var selectedNotes:Array<MetaNote> = [];
	var ignoreClickForThisFrame:Bool = false;
	var songFinished:Bool = false;

	var fileDialog:FileDialogHandler = new FileDialogHandler();
	#if android
	var chartSavePending:Bool = false;
	var chartSaveUri:String = null;
	var chartDocumentAction:String = null;
	var chartDocumentCallback:Void->Void;
	#end
	var lastFocus:PsychUIInputText;

	var autoSaveTime:Float = 0;
	var autoSaveCap:Int = 2; // in minutes
	var backupLimit:Int = 10;

	var lastBeatHit:Int = 0;
	var lastInfoSecond:Int = -1;
	var lastInfoSection:Int = -1;
	var lastInfoBeat:Int = -1;
	var lastInfoStep:Int = -1;
	var lastInfoQuant:Int = -1;
	var lastInfoSelection:Int = -1;

	override function update(elapsed:Float)
	{
		if (bpmEditorReady && Conductor.preciseBPM(PlayState.SONG)) refreshBPMEvents();
		var overEditorPanel = (mainBox != null && mainBox.visible && FlxG.mouse.overlaps(mainBox.bg, camUI))
			|| (infoBox != null && infoBox.visible && FlxG.mouse.overlaps(infoBox.bg, camUI))
			|| (upperBox != null && upperBox.visible && !upperBox.isMinimized && FlxG.mouse.overlaps(upperBox.bg, camUI));
		var chartWheel = overEditorPanel || PsychUIDropDownMenu.blocksPointerFor(null) ? 0 : FlxG.mouse.wheel;
		#if android
		if (chartSavePending)
		{
			var result:String = lime.system.JNI.createStaticMethod('com/leninasto/plusengine/ChartSaveActivity', 'takeResult', '()Ljava/lang/String;')();
			if (result != null)
			{
				chartSavePending = false;
				if (StringTools.startsWith(result, 'opened:'))
				{
					fileDialog.path = result.substr(7);
					fileDialog.data = lime.system.JNI.createStaticMethod('com/leninasto/plusengine/ChartSaveActivity', 'read',
						'(Ljava/lang/String;)Ljava/lang/String;')(fileDialog.path);
					if (fileDialog.data == null) showOutput('Could not read the selected document.', true);
					else if (chartDocumentCallback != null) chartDocumentCallback();
				}
				else if (StringTools.startsWith(result, 'saved:'))
				{
					var uri = result.substr(6);
					if (chartDocumentAction == 'chart') {
						chartSaveUri = uri;
						Song.chartPath = null;
						saveSongMetaForEditor();
						reloadNotesDropdowns();
					}
					showOutput(chartDocumentAction == 'events' ? chartPhrase('messages.events_saved_to', 'Events saved successfully to: {1}', [uri])
						: chartPhrase('messages.chart_saved_to', 'Chart saved successfully to: {1}', [uri]));
				}
				else if (StringTools.startsWith(result, 'error:'))
					showOutput('Document operation failed: ' + result.substr(6), true);
				chartDocumentAction = null;
				chartDocumentCallback = null;
			}
		}
		#end
		#if desktop
		if (droppedFilePath != null || (FlxG.stage != null && FlxG.stage.window != null))
		{
			var isDragging:Bool = FlxG.mouse.pressed
				&& (FlxG.mouse.viewY < 20
					|| FlxG.mouse.viewY > FlxG.height - 20
					|| FlxG.mouse.viewX < 20
					|| FlxG.mouse.viewX > FlxG.width - 20);

			if (isDragging && !dragDropOverlay.visible && subState == null)
			{
				dragDropOverlay.visible = true;
				dragDropText.visible = true;
			}
			else if (!isDragging && dragDropOverlay.visible && droppedFilePath == null)
			{
				dragDropOverlay.visible = false;
				dragDropText.visible = false;
			}
		}
		#end

		if (!fileDialog.completed)
		{
			lastFocus = PsychUIInputText.focusOn;
			return;
		}

		for (num => key in keysArray)
			_keysPressedBuffer[num] = FlxG.keys.checkStatus(key, JUST_PRESSED);

		if (autoSaveCap > 0)
		{
			autoSaveTime += elapsed / 60.0;
			// #if debug if(FlxG.keys.justPressed.J) autoSaveTime += 20/60.0; #end
			if (autoSaveTime >= autoSaveCap #if debug || FlxG.keys.justPressed.NUMPADMULTIPLY #end)
			{
				FlxTween.cancelTweensOf(autoSaveIcon);
				autoSaveTime = 0;
				autoSaveIcon.alpha = 0;
				updateChartData();
				var chartName:String = 'unknown';
				if (Song.chartPath != null)
				{
					chartName = Song.chartPath.replace('\\', '/');
					chartName = chartName.substring(chartName.lastIndexOf('/') + 1, chartName.lastIndexOf('.'));
				}
				chartName += DateTools.format(Date.now(), '_%Y-%m-%d_%H-%M-%S');
				var songCopy:SwagSong = Reflect.copy(PlayState.SONG);
				Reflect.setField(songCopy, '__original_path', Song.chartPath);
				var dataToSave:String = haxe.Json.stringify(songCopy);
				if (!FileSystem.isDirectory('backups'))
					FileSystem.createDirectory('backups');
				File.saveContent('backups/$chartName.$BACKUP_EXT', dataToSave);

				if (backupLimit > 0)
				{
					var files:Array<String> = Paths.readDirectory('backups/').filter((file:String) -> file.endsWith('.$BACKUP_EXT'));
					if (files.length > backupLimit)
					{
						var incorrect:Array<String> = [];
						var map:Map<String, Float> = [];
						for (file in files)
						{
							var split:Array<String> = file.split('_');
							if (split.length > 2) // is properly formatted
							{
								try
								{
									var timeStr:String = split[split.length - 1].replace('-', ':');
									timeStr = timeStr.substr(0, timeStr.indexOf('.'));

									var fileJoin:String = split[split.length - 2] + ' ' + timeStr;
									var date:Date = Date.fromString(fileJoin);
									map.set(file, date.getTime());
								}
								catch (e:Exception)
								{
									incorrect.push(file);
								}
							}
							else
								incorrect.push(file);
						}

						if (incorrect.length > 0)
							files = files.filter((file:String) -> !incorrect.contains(file));
						files.sort(function(a:String, b:String) return map.get(a) > map.get(b) ? 1 : -1);

						while (files.length > backupLimit)
						{
							var file = files.shift();
							try
							{
								FileSystem.deleteFile('backups/$file');
							}
							catch (e:Exception)
							{
							}
						}
					}
				}

				FlxTween.tween(autoSaveIcon, {alpha: 1}, 0.5, {
					onComplete: function(_) FlxTween.tween(autoSaveIcon, {alpha: 0}, 0.5, {startDelay: 2})
				});
			}
		}

		ClientPrefs.toggleVolumeKeys(PsychUIInputText.focusOn == null);

		var lastTime:Float = Conductor.songPosition;
		var holdingAlt:Bool = touchPad.buttonG.justPressed || FlxG.keys.pressed.ALT;
		if (FlxG.sound.music != null)
		{
			if (PsychUIInputText.focusOn == null) // If not typing anything
			{
				if (touchPad.buttonC.justPressed || FlxG.keys.justPressed.F12)
				{
					super.update(elapsed);
					openEditorPlayState();
					lastFocus = PsychUIInputText.focusOn;
					return;
				}
				else if (touchPad.buttonF.justPressed || FlxG.keys.justPressed.F1)
				{
					if (controls.mobileC)
					{
						touchPad.forEachAlive(function(button:TouchButton)
						{
							if (button.tag != 'F')
								button.visible = !button.visible;
						});
					}
					var vis:Bool = !fullTipText.visible;
					tipBg.visible = tipBg.active = fullTipText.visible = fullTipText.active = vis;
				}

				if (touchPad.buttonZ.justPressed)
				{
					if (controls.mobileC)
					{
						touchPad.forEachAlive(function(button:TouchButton)
						{
							if (button.tag != 'Z' && button.tag != 'LEFT' && button.tag != 'RIGHT' && button.tag != 'UP' && button.tag != 'DOWN')
								touchPad.buttonUp2.visible = touchPad.buttonDown2.visible = button.visible = !button.visible;
						});
					}
				}

				if (touchPad.buttonG.justPressed)
				{
					if (playbackRate != 1)
						updatePlaybackRate(1, false);
				}

				var goingBack:Bool = false;
				if (FlxG.keys.pressed.RBRACKET || (FlxG.keys.pressed.LBRACKET && (goingBack = true)))
				{
					if (holdingAlt)
					{
						if (playbackRate != 1)
							updatePlaybackRate(1, false);
					}
					else
						updatePlaybackRate(playbackRate + elapsed * (!goingBack ? 1 : -1), false);
				}

				if (vortexEnabled && _keysPressedBuffer.contains(true))
				{
					var typeSelected:String = noteTypes[noteTypeDropDown.selectedIndex];
					if (typeSelected != null)
					{
						typeSelected = typeSelected.trim();
						if (typeSelected.length < 1)
							typeSelected = null;
					}

					var sectionStart:Float = cachedSectionTimes[curSec];
					var strumTime:Float = Conductor.songPosition - sectionStart;
					if (Conductor.preciseBPM(PlayState.SONG))
					{
						var snapSteps = 16 / curQuant;
						strumTime = Conductor.beatToSeconds(Math.floor(Conductor.getStep(Conductor.songPosition) / snapSteps) * snapSteps / 4);
					}
					else
					{
						strumTime -= strumTime % (Conductor.stepCrochet * 16 / curQuant);
						strumTime += sectionStart;
					}

					trace('Vortex editor press at time: $strumTime');
					var deletedNotes:Array<MetaNote> = [];
					var addedNotes:Array<MetaNote> = [];
					for (num => press in _keysPressedBuffer)
					{
						if (!press)
							continue;

						// Try to find a note to delete first
						var didDelete:Bool = false;
						for (note in curRenderedNotes)
						{
							if (note == null || note.isEvent)
								continue;

							if (note.songData[1] == num && Math.abs(strumTime - note.strumTime) < 1)
							{
								deletedNotes.push(note);
								didDelete = true;
								break;
							}
						}

						if (didDelete)
							continue;

						// If no notes were found, add a new in its place
						var didAdd:Bool = false;
						var noteSetupData:Array<Dynamic> = [strumTime, num, 0];
						if (typeSelected != null)
							noteSetupData.push(typeSelected);

						var noteAdded:MetaNote = createNote(noteSetupData);
						for (num in sectionFirstNoteID...notes.length)
						{
							var note = notes[num];
							if (note.strumTime >= strumTime)
							{
								notes.insert(num, noteAdded);
								didAdd = true;
								break;
							}
						}
						if (!didAdd)
							notes.push(noteAdded);
						addedNotes.push(noteAdded);
					}

					if (deletedNotes.length > 0)
					{
						var wasSelected:Bool = false;
						for (note in deletedNotes)
						{
							if (selectedNotes.contains(note))
							{
								selectedNotes.remove(note);
								wasSelected = true;
							}
							notes.remove(note);
						}
						if (wasSelected)
							onSelectNote();
						addUndoAction(DELETE_NOTE, {notes: deletedNotes});
					}
					if (addedNotes.length > 0)
						addUndoAction(ADD_NOTE, {notes: addedNotes});

					softReloadNotes(true);
				}
				else if (touchPad.buttonLeft.justPressed
					|| FlxG.keys.justPressed.A != touchPad.buttonRight.justPressed
					|| FlxG.keys.justPressed.D
					&& !holdingAlt)
				{
					if (FlxG.sound.music.playing)
						setSongPlaying(false);

					var shiftAdd:Int = (touchPad.buttonY.pressed || FlxG.keys.pressed.SHIFT ? 4 : 1);

					if (touchPad.buttonLeft.justPressed || FlxG.keys.justPressed.A)
					{
						if (curSec - shiftAdd < 0)
							shiftAdd = curSec;

						if (shiftAdd > 0)
						{
							loadSection(curSec - shiftAdd);
							Conductor.songPosition = FlxG.sound.music.time = cachedSectionTimes[curSec] - Conductor.offset + 0.000001;
						}
					}
					else if (touchPad.buttonRight.justPressed || FlxG.keys.justPressed.D)
					{
						if (curSec + shiftAdd >= PlayState.SONG.notes.length)
							shiftAdd = PlayState.SONG.notes.length - curSec - 1;

						if (shiftAdd > 0)
						{
							loadSection(curSec + shiftAdd);
							Conductor.songPosition = FlxG.sound.music.time = cachedSectionTimes[curSec] - Conductor.offset + 0.000001;
						}
					}
				}
				else if (FlxG.keys.justPressed.HOME)
				{
					setSongPlaying(false);
					Conductor.songPosition = FlxG.sound.music.time = 0;
					loadSection(0);
				}
				else if (FlxG.keys.justPressed.END)
				{
					setSongPlaying(false);
					Conductor.songPosition = FlxG.sound.music.time = FlxG.sound.music.length - 1;
					loadSection(PlayState.SONG.notes.length - 1);
				}
				else if (FlxG.keys.justPressed.R)
				{
					var timeToGoBack:Float = 0;
					if (!FlxG.keys.pressed.SHIFT)
						timeToGoBack = cachedSectionTimes[curSec] + (curSec > 0 ? 0.000001 : 0);
					else
						loadSection(0);
					Conductor.songPosition = FlxG.sound.music.time = vocals.time = opponentVocals.time = timeToGoBack;
				}
				else if (touchPad.buttonUp.pressed
					|| FlxG.keys.pressed.W != touchPad.buttonDown.pressed
					|| FlxG.keys.pressed.S
					|| chartWheel != 0)
				{
					if (FlxG.sound.music.playing)
						setSongPlaying(false);

					if (mouseSnapCheckBox.checked && chartWheel != 0)
					{
						var snap:Float = Conductor.stepCrochet / (curQuant / 16) / curZoom;
						var timeAdd:Float = (touchPad.buttonY.pressed || FlxG.keys.pressed.SHIFT ? 4 : 1) / (holdingAlt ? 4 : 1) * -chartWheel * snap;
						var time:Float = Math.round((FlxG.sound.music.time + timeAdd) / snap) * snap;
						if (Conductor.preciseBPM(PlayState.SONG))
						{
							var snapSteps:Float = 16 / curQuant / curZoom;
							var stepAdd:Float = (touchPad.buttonY.pressed || FlxG.keys.pressed.SHIFT ? 4 : 1) / (holdingAlt ? 4 : 1) * -chartWheel * snapSteps;
							time = Conductor.beatToSeconds(Math.round((Conductor.getStep(FlxG.sound.music.time) + stepAdd) / snapSteps) * snapSteps / 4);
						}
						if (time > 0)
							time += 0.000001; // goes at the start of a section more properly
						FlxG.sound.music.time = time;
					}
					else
					{
						var speedMult:Float = (touchPad.buttonY.pressed || FlxG.keys.pressed.SHIFT ? 4 : 1) * (chartWheel != 0 ? 4 : 1) / (holdingAlt ? 4 : 1);
						if (touchPad.buttonUp.pressed || FlxG.keys.pressed.W || chartWheel > 0)
							FlxG.sound.music.time -= Conductor.crochet * speedMult * 1.5 * elapsed / curZoom;
						else if (touchPad.buttonDown.pressed || FlxG.keys.pressed.S || chartWheel < 0)
							FlxG.sound.music.time += Conductor.crochet * speedMult * 1.5 * elapsed / curZoom;
					}

					FlxG.sound.music.time = FlxMath.bound(FlxG.sound.music.time, 0, FlxG.sound.music.length - 1);
					if (FlxG.sound.music.playing)
						setSongPlaying(!FlxG.sound.music.playing);
				}
				else if (touchPad.buttonX.justPressed || FlxG.keys.justPressed.SPACE)
				{
					setSongPlaying(!FlxG.sound.music.playing);
				}
			}

			if (!songFinished)
				Conductor.songPosition = FlxMath.bound(FlxG.sound.music.time + Conductor.offset, 0, FlxG.sound.music.length - 1);
			if (Conductor.preciseBPM(PlayState.SONG))
				Conductor.bpm = Conductor.getBPMFromSeconds(Conductor.songPosition).bpm;
			updateScrollY();
		}

		super.update(elapsed);
		if (upperBox != null && upperBox.selectedTab != null && !upperBox.isMinimized)
		{
			var layout = upperMenuLayouts.get(upperBox.selectedTab.name);
			if (layout != null && layout.refresh()) updateUpperBoxBg();
		}

		if (songFinished)
		{
			onSongComplete();
			lastTime = FlxG.sound.music.time;
			songFinished = false;
		}
		else if (FlxG.sound.music != null)
		{
			if (FlxG.sound.music.time >= vocals.length)
				vocals.pause();
			if (FlxG.sound.music.time >= opponentVocals.length)
				opponentVocals.pause();

			while (curSec > 0 && Conductor.songPosition < cachedSectionTimes[curSec])
				loadSection(curSec - 1);
			while (curSec < cachedSectionTimes.length - 1 && Conductor.songPosition >= cachedSectionTimes[curSec + 1])
				loadSection(curSec + 1);
		}

		if (waveformRetryPending && waveformEnabled)
		{
			waveformRetryTimer -= elapsed;
			if (waveformRetryTimer <= 0)
			{
				waveformRetryTimer = 0.25;
				updateWaveform();
			}
		}

		if (PsychUIInputText.focusOn == null && lastFocus == null)
		{
			var doCut:Bool = false;
			var canContinue:Bool = true;
			if (touchPad.buttonA.justPressed || FlxG.keys.justPressed.ENTER)
			{
				goToPlayState();
				return;
			}
			else if (FlxG.keys.pressed.CONTROL
				&& !isMovingNotes
				&& (FlxG.keys.justPressed.Z || FlxG.keys.justPressed.Y || FlxG.keys.justPressed.X || FlxG.keys.justPressed.C || FlxG.keys.justPressed.V
					|| FlxG.keys.justPressed.A || FlxG.keys.justPressed.S))
			{
				canContinue = false;
				if (FlxG.keys.justPressed.Z)
					undo();
				else if (FlxG.keys.justPressed.Y)
					redo();
				else if ((doCut = FlxG.keys.justPressed.X) || FlxG.keys.justPressed.C) // Cut (Ctrl + X) and Copy (Ctrl + C)
				{
					if (selectedNotes.length > 0)
					{
						copiedNotes = [];
						copiedEvents = [];
						var pushedNotes:Array<Array<Dynamic>> = [];

						for (note in selectedNotes)
						{
							if (note == null)
								continue;

							var copied:Array<Dynamic> = makeNoteDataCopy(note.songData, note.isEvent);
							pushedNotes.push(copied);
							if (note.isEvent)
								copiedEvents.push(copied);
							else
								copiedNotes.push(copied);
						}
						pushedNotes.sort((a:Array<Dynamic>, b:Array<Dynamic>) -> FlxSort.byValues(FlxSort.ASCENDING, a[0], b[0]));

						var minTime:Float = pushedNotes[0][0];
						for (note in pushedNotes)
							note[0] -= minTime;
					}
				}
				else if (FlxG.keys.justPressed.V) // Paste (Ctrl + V)
				{
					if (copiedNotes.length > 0 || copiedEvents.length > 0)
					{
						selectionBox.visible = false;
						stopMovingNotes();
						resetSelectedNotes();
						selectedNotes = pasteCopiedNotesToSection();
						selectedNotes.sort(PlayState.sortByTime);

						var didFind:Bool = false;
						var minNoteData:Float = Math.POSITIVE_INFINITY;
						for (note in selectedNotes)
						{
							if (note == null || note.isEvent)
								continue;

							if (minNoteData > note.songData[1])
								minNoteData = note.songData[1];
							didFind = true;
						}
						if (!didFind)
							minNoteData = 0;

						var pushedNotes:Array<MetaNote> = [];
						var pushedEvents:Array<EventMetaNote> = [];
						for (note in selectedNotes)
						{
							if (note == null)
								continue;

							if (!note.isEvent)
							{
								note.changeNoteData(Std.int(note.songData[1] - minNoteData));
								pushedNotes.push(note);
							}
							else
								pushedEvents.push(cast(note, EventMetaNote));
						}
						addUndoAction(ADD_NOTE, {notes: pushedNotes, events: pushedEvents});
						moveSelectedNotes(Std.int(minNoteData), selectedNotes[0].y);
					}
				}
				else if (FlxG.keys.justPressed.A) // Select All (Ctrl + A)
				{
					var sel = selectedNotes;
					selectedNotes = curRenderedNotes.members.copy();
					addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
					onSelectNote();
					trace('Notes selected: ' + selectedNotes.length);
				}
				else if (FlxG.keys.justPressed.S) // Save (Ctrl + S)
					saveChart();
			}

			if (doCut
				|| FlxG.keys.justPressed.DELETE
				|| FlxG.keys.justPressed.BACKSPACE
				|| (isMovingNotes && (FlxG.mouse.justPressedRight || FlxG.keys.justPressed.ESCAPE))) // Delete button
			{
				if (selectedNotes.length > 0)
				{
					var removedNotes:Array<MetaNote> = [];
					var removedEvents:Array<EventMetaNote> = [];
					while (selectedNotes.length > 0)
					{
						var note:MetaNote = selectedNotes[0];
						selectedNotes.shift();
						if (note == null)
							continue;

						var kind:String = !note.isEvent ? 'note' : 'event';
						trace('Removed $kind at time: ${note.strumTime}');
						if (!note.isEvent)
						{
							notes.remove(note);
							removedNotes.push(note);
						}
						else
						{
							var ev:EventMetaNote = cast(note, EventMetaNote);
							events.remove(ev);
							removedEvents.push(ev);
						}
					}
					movingNotes.clear();
					isMovingNotes = false;
					selectedNotes = [];
					onSelectNote();
					softReloadNotes();
					addUndoAction(DELETE_NOTE, {notes: removedNotes, events: removedEvents});
				}
			}
			else if (canContinue)
			{
				if (FlxG.keys.justPressed.LEFT != FlxG.keys.justPressed.RIGHT) // Lower/Higher quant
				{
					if (FlxG.keys.justPressed.LEFT)
						curQuant = quantizations[Std.int(Math.max(quantizations.indexOf(curQuant) - 1, 0))];
					else
						curQuant = quantizations[Std.int(Math.min(quantizations.indexOf(curQuant) + 1, quantizations.length - 1))];
					forceDataUpdate = true;
				}
				else if (touchPad.buttonV.justPressed
					|| FlxG.keys.justPressed.Z != touchPad.buttonD.justPressed
					|| FlxG.keys.justPressed.X) // Decrease/Increase Zoom
				{
					if (touchPad.buttonV.justPressed || FlxG.keys.justPressed.Z)
						curZoom = zoomList[Std.int(Math.max(zoomList.indexOf(curZoom) - 1, 0))];
					else
						curZoom = zoomList[Std.int(Math.min(zoomList.indexOf(curZoom) + 1, zoomList.length - 1))];

					notes.sort(PlayState.sortByTime);
					var noteSec:Int = 0;
					var nextSectionTime:Float = cachedSectionTimes[noteSec + 1];
					var curSectionTime:Float = cachedSectionTimes[noteSec];
					for (num => note in notes)
					{
						if (note == null)
							continue;

						while (cachedSectionTimes[noteSec + 1] <= note.strumTime)
						{
							noteSec++;
							nextSectionTime = cachedSectionTimes[noteSec + 1];
							curSectionTime = cachedSectionTimes[noteSec];
						}
						positionNoteYOnTime(note, noteSec);
						note.updateSustainToZoom(cachedSectionCrochets[noteSec] / 4, curZoom);
					}

					for (event in events)
					{
						var secNum:Int = 0;
						for (time in cachedSectionTimes)
						{
							if (time > event.strumTime)
								break;
							secNum++;
						}
						positionNoteYOnTime(event, secNum);
					}
					loadSection();
					showOutput(chartPhrase('messages.zoom', 'Zoom: {1}%', [Math.round(curZoom * 100)]));
					updateScrollY();
				}
			}
		}

		if (selectionBox.visible)
		{
			if (FlxG.mouse.releasedRight)
			{
				var sel = selectedNotes.copy();
				updateSelectionBox();
				if (!FlxG.keys.pressed.SHIFT && !holdingAlt)
					resetSelectedNotes();

				var selectionBounds = selectionBox.getScreenBounds(null, camUI);
				for (note in curRenderedNotes)
				{
					if (note == null)
						continue;

					if (!selectedNotes.contains(note) || holdingAlt /*&& FlxG.overlap(selectionBox, note)*/) // overlap doesnt work here
					{
						var noteBounds = note.getScreenBounds(null, camUI);
						noteBounds.top -= scrollY;
						noteBounds.bottom -= scrollY;

						if (selectionBounds.overlaps(noteBounds))
						{
							if (holdingAlt && selectedNotes.contains(note))
							{
								selectedNotes.remove(note);
								note.colorTransform.redMultiplier = note.colorTransform.greenMultiplier = note.colorTransform.blueMultiplier = 1;
								if (note.animation.curAnim != null)
									note.animation.curAnim.curFrame = 0;
							}
							else
								selectedNotes.push(note);
							onSelectNote();
						}
					}
				}
				selectionBox.visible = false;
				addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
			}
			else if (FlxG.mouse.justMoved)
				updateSelectionBox();
		}
		else if (FlxG.mouse.pressedRight && (FlxG.mouse.deltaViewX != 0 || FlxG.mouse.deltaViewY != 0))
		{
			selectionBox.setPosition(FlxG.mouse.viewX, FlxG.mouse.viewY);
			selectionStart.set(FlxG.mouse.viewX, FlxG.mouse.viewY);
			selectionBox.visible = true;
			updateSelectionBox();
		}

		var minX:Float = gridBg.x;
		if (SHOW_EVENT_COLUMN && lockedEvents)
			minX += GRID_SIZE;

		if (controls.mobileC)
		{
			for (touch in FlxG.touches.list)
			{
				if (touch == null || isTouchOverChartControls(touch))
					continue;
				gridPointer.x = touch.x;
				gridPointer.y = touch.y;
				gridPointer.justPressed = touch.justPressed;
				gridPointer.justReleased = touch.justReleased;
				gridPointer.shiftHeld = touchPad.buttonY.pressed;
				gridPointer.selectHeld = touchPad.buttonH.pressed;
				gridPointer.altHeld = holdingAlt;
				handleGridPointerInput(gridPointer, minX, touch);
			}
		}
		else
		{
			gridPointer.x = FlxG.mouse.x;
			gridPointer.y = FlxG.mouse.y;
			gridPointer.justPressed = FlxG.mouse.justPressed;
			gridPointer.justReleased = FlxG.mouse.justReleased;
			gridPointer.shiftHeld = FlxG.keys.pressed.SHIFT;
			gridPointer.selectHeld = gridPointer.shiftHeld;
			gridPointer.altHeld = holdingAlt;
			handleGridPointerInput(gridPointer, minX, FlxG.mouse);
		}
		ignoreClickForThisFrame = false;

		if (Conductor.songPosition != lastTime || forceDataUpdate)
		{
			var infoSecond:Int = Std.int(Conductor.songPosition / 1000);
			if (forceDataUpdate || infoSecond != lastInfoSecond || curSec != lastInfoSection || curBeat != lastInfoBeat || curStep != lastInfoStep
				|| curQuant != lastInfoQuant || selectedNotes.length != lastInfoSelection)
			{
				lastInfoSecond = infoSecond;
				lastInfoSection = curSec;
				lastInfoBeat = curBeat;
				lastInfoStep = curStep;
				lastInfoQuant = curQuant;
				lastInfoSelection = selectedNotes.length;

				var curTime:String = FlxStringUtil.formatTime(Conductor.songPosition / 1000, true);
				var songLength:String = (FlxG.sound.music != null) ? FlxStringUtil.formatTime(FlxG.sound.music.length / 1000, true) : '???';
				infoText.text = chartPhrase('info.playback',
					'{1} / {2}\n\nSection: {3}\nBeat: {4}\nStep: {5}\n\nBeat Snap: {6} / 16\nSelected: {7}',
					[curTime, songLength, curSec, curBeat, curStep, curQuant, selectedNotes.length]);
				if (infoText.autoSize)
					infoText.autoSize = false;
			}

			var vortexPlaying:Bool = (vortexEnabled && FlxG.sound.music != null && FlxG.sound.music.playing);
			var canPlayHitSound:Bool = (FlxG.sound.music != null && FlxG.sound.music.playing && lastTime < Conductor.songPosition);
			var hitSoundPlayer:Bool = (hitsoundPlayerStepper.value > 0);
			var hitSoundOpp:Bool = (hitsoundOpponentStepper.value > 0);
			for (note in curRenderedNotes)
			{
				if (note == null || note.isEvent)
					continue;

				note.alpha = (note.strumTime >= Conductor.songPosition) ? 1 : 0.6;
				if (Conductor.songPosition > note.strumTime && lastTime <= note.strumTime)
				{
					var buddy:FlxSprite = note.mustPress ? lilBf : lilOpp;
					var holdEnd:Float = note.strumTime + note.sustainLength;
					if (buddy != null)
					{
						buddy.animation.play(Std.string(note.songData[1] % GRID_COLUMNS_PER_PLAYER), true);
						// Keep the final sing frame until the normal Character-like hold timer expires.
						buddy.animation.curAnim.looped = false;
						var actionEnd:Float = note.strumTime + Conductor.stepCrochet * 4;
						if (note.sustainLength > 0)
						{
							if (note.mustPress)
							{
								lilBfHoldEnd = Math.max(lilBfHoldEnd, holdEnd);
								lilBfActionEnd = Math.max(lilBfActionEnd, holdEnd);
							}
							else
							{
								lilOppHoldEnd = Math.max(lilOppHoldEnd, holdEnd);
								lilOppActionEnd = Math.max(lilOppActionEnd, holdEnd);
							}
						}
						else if (note.mustPress)
							lilBfActionEnd = Math.max(lilBfActionEnd, actionEnd);
						else
							lilOppActionEnd = Math.max(lilOppActionEnd, actionEnd);
					}

					if (canPlayHitSound)
					{
						if (hitSoundPlayer && note.mustPress)
						{
							FlxG.sound.play(Paths.sound('hitsound'), hitsoundPlayerStepper.value);
							hitSoundPlayer = false;
						}
						else if (hitSoundOpp && !note.mustPress)
						{
							FlxG.sound.play(Paths.sound('hitsound'), hitsoundOpponentStepper.value);
							hitSoundOpp = false;
						}
					}

					if (vortexPlaying)
					{
						var strumNote:StrumNote = strumLineNotes.members[note.songData[1]];
						if (strumNote != null)
						{
							strumNote.playAnim('confirm', true);
							strumNote.resetAnim = Math.max(Conductor.stepCrochet * 1.25, note.sustainLength) / 1000 / playbackRate;
						}
					}
				}
			}
			resetLilBuddyHold(lilBf, true);
			resetLilBuddyHold(lilOpp, false);
			forceDataUpdate = false;

			// moved from beatHit()
			if (metronomeStepper.value > 0 && lastBeatHit != curBeat)
				FlxG.sound.play(Paths.sound('Metronome_Tick'), metronomeStepper.value);

			lastBeatHit = curBeat;
		}

		if (selectedNotes.length > 0)
		{
			noteSelectionSine += elapsed;
			var sineValue:Float = 0.75 + Math.cos(Math.PI * noteSelectionSine * (isMovingNotes ? 8 : 2)) / 4;

			var qPress = (touchPad.buttonUp2.justPressed || FlxG.keys.justPressed.Q);
			var ePress = (touchPad.buttonDown2.justPressed || FlxG.keys.justPressed.E);
			var addSus = (touchPad.buttonY.pressed || FlxG.keys.pressed.SHIFT ? 4 : 1) * (Conductor.stepCrochet / 2);
			if (qPress)
				addSus *= -1;

			if (qPress != ePress && selectedNotes.length != 1)
				susLengthStepper.value += addSus;

			for (note in selectedNotes)
			{
				if (note == null || !note.exists)
					continue;

				if (!note.isEvent)
				{
					if (qPress != ePress)
					{
						note.setSustainLength(note.sustainLength + addSus, noteStepCrochet(note), curZoom);
						if (selectedNotes.length == 1)
							susLengthStepper.value = note.sustainLength;
					}
					note.animation.update(elapsed); // let selected notes be animated for better visibility
				}
				note.colorTransform.redMultiplier = note.colorTransform.greenMultiplier = note.colorTransform.blueMultiplier = sineValue;
			}
			if (qPress != ePress)
				susLengthLastVal = susLengthStepper.value;
		}
		else
			noteSelectionSine = 0;

		updateVortexIndicatorPosition();
		FlxG.camera.scroll.y = scrollY;
		lastFocus = PsychUIInputText.focusOn;
	}

	override function draw():Void
	{
		super.draw();
		var focused = PsychUIInputText.focusOn;
		if (focused != null && Std.isOfType(focused, PsychUIDropDownMenu))
		{
			var dropdown:PsychUIDropDownMenu = cast focused;
			if (dropdown.dropdownVisible && dropdown.visible) dropdown.draw();
		}
	}

	function isTouchOverChartControls(touch:flixel.input.touch.FlxTouch):Bool
	{
		var blocked = false;
		touchPad.forEachAlive(function(button:TouchButton)
		{
			if (blocked || !button.visible || button.camera == null) return;
			var pos = touch.getWorldPosition(button.camera, FlxPoint.get());
			blocked = button.overlapsPoint(pos, true, button.camera);
			pos.put();
		});
		return blocked;
	}

	function handleGridPointerInput(pointer:GridPointer, minX:Float, input:flixel.input.FlxPointer):Void
	{
		var uiPos = input.getWorldPosition(camUI, FlxPoint.get());
		var overPanel = (mainBox.visible && mainBox.bg.overlapsPoint(uiPos, true, camUI))
			|| (infoBox.visible && infoBox.bg.overlapsPoint(uiPos, true, camUI))
			|| (upperBox.visible && !upperBox.isMinimized && upperBox.bg.overlapsPoint(uiPos, true, camUI));
		uiPos.put();
		var blocked = ignoreClickForThisFrame || overPanel || PsychUIDropDownMenu.blocksPointerFor(null);

		if (isMovingNotes && pointer.justReleased)
			stopMovingNotes();

		if (pointer.x >= minX && pointer.x < gridBg.x + gridBg.width)
		{
			var diffX:Float = pointer.x - gridBg.x;
			var diffY:Float = pointer.y - gridBg.y;
			if (!pointer.shiftHeld)
				diffY -= diffY % (GRID_SIZE / (curQuant / 16));

			if (nextGridBg.visible)
				diffY = Math.min(diffY, gridBg.height + nextGridBg.height);
			else
				diffY = Math.min(diffY, gridBg.height);

			if (prevGridBg.visible)
				diffY = Math.max(diffY, -prevGridBg.height);
			else
				diffY = Math.max(diffY, 0);

			var noteData:Int = Math.floor(diffX / GRID_SIZE);
			dummyArrow.visible = !selectionBox.visible;
			dummyArrow.x = gridBg.x + noteData * GRID_SIZE;
			if (SHOW_EVENT_COLUMN)
				noteData--;

			if (pointer.shiftHeld || pointer.y >= gridBg.y || !prevGridBg.visible)
				dummyArrow.y = gridBg.y + diffY;
			else
			{
				var t:Float = (diffY - (GRID_SIZE / (curQuant / 16)));
				if (pointer.y >= gridBg.y)
					t *= curZoom;
				dummyArrow.y = gridBg.y + t;
			}

			if (isMovingNotes)
			{
				var nData:Int = Std.int(Math.max(0, noteData));
				if (movingNotesLastData != nData)
				{
					var isFirst:Bool = true;
					var movingNotesMinData:Int = 0;
					var movingNotesMaxData:Int = 0;
					for (note in selectedNotes)
					{
						if (note == null || note.isEvent)
							continue;

						var data:Int = note.songData[1];
						if (isFirst || data < movingNotesMinData)
							movingNotesMinData = data;
						if (data > movingNotesMaxData)
							movingNotesMaxData = data;
						isFirst = false;
					}

					var diff:Int = nData - movingNotesLastData;
					var maxn:Int = (GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER) - 1;
					movingNotesMinData += diff;
					movingNotesMaxData += diff;
					if (movingNotesMinData < 0)
						diff -= movingNotesMinData;
					else if (movingNotesMaxData > maxn)
						diff -= movingNotesMaxData - maxn;

					for (note in movingNotes)
					{
						if (note == null || note.isEvent)
							continue;

						note.changeNoteData(note.songData[1] + diff);
						positionNoteXByData(note);
					}
				}
				movingNotesLastData = nData;

				if (dummyArrow.y != movingNotesLastY)
				{
					var diff:Float = dummyArrow.y - movingNotesLastY;
					var curSecRow:Int = 0;
					for (note in movingNotes)
					{
						if (note == null)
							continue;

						note.chartY += diff;
						var row:Float = (note.chartY / GRID_SIZE) * curZoom;
						while (curSecRow + 1 < cachedSectionRow.length && cachedSectionRow[curSecRow] <= row)
						{
							curSecRow++;
						}

						var movedTime = Conductor.preciseBPM(PlayState.SONG)
							? Conductor.beatToSeconds((Conductor.getStep(note.strumTime) + diff / (GRID_SIZE * curZoom)) / 4)
							: note.strumTime + (diff * cachedSectionCrochets[curSecRow] / 4) / GRID_SIZE * curZoom;
						note.setStrumTime(Math.max(MIN_STRUM_TIME, movedTime));
						positionNoteYOnTime(note, Conductor.preciseBPM(PlayState.SONG) ? sectionIndexForTime(note.strumTime) : curSecRow);
						if (note.isEvent)
							cast(note, EventMetaNote).updateEventText();
					}
					movingNotesLastY = dummyArrow.y;
				}
			}
			else if (pointer.justPressed && !blocked)
			{
				if (FlxG.keys.pressed.CONTROL && pointer.justPressed)
				{
					if (selectedNotes.length > 0)
						moveSelectedNotes(noteData, dummyArrow.y);
					else
						showOutput(chartPhrase('messages.you_must_select_notes_to_move_them', 'You must select notes to move them!'), true);
				}
				else if (pointer.x >= gridBg.x && pointer.x < gridBg.x + gridBg.width)
				{
					var closeNotes:Array<MetaNote> = curRenderedNotes.members.filter(function(note:MetaNote)
					{
						var chartY:Float = pointer.y - note.chartY;
						return ((note.isEvent && noteData < 0)
							|| (!note.isEvent && note.songData[1] == noteData))
							&& chartY >= 0
							&& chartY < GRID_SIZE;
					});
					closeNotes.sort(function(a:MetaNote, b:MetaNote)
					{
						var aDist:Float = Math.abs(a.chartY - pointer.y);
						var bDist:Float = Math.abs(b.chartY - pointer.y);
						if (aDist < bDist) return -1;
						if (aDist > bDist) return 1;
						return 0;
					});

					var closest = closeNotes[0];
					if (closest != null && (!closest.isEvent || !lockedEvents))
					{
						if (pointer.selectHeld || pointer.altHeld)
						{
							var sel = selectedNotes.copy();
							if (!selectedNotes.contains(closest))
							{
								selectedNotes.push(closest);
								addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
							}
							else if (!pointer.altHeld)
							{
								resetSelectedNotes();
								selectedNotes.remove(closest);
								addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
							}

							trace('Notes selected: ' + selectedNotes.length);
						}
						else if (!FlxG.keys.pressed.CONTROL)
						{
							var kind:String = !closest.isEvent ? 'note' : 'event';
							trace('Removed $kind at time: ${closest.strumTime}');
							if (!closest.isEvent)
								notes.remove(closest);
							else
								events.remove(cast(closest, EventMetaNote));

							selectedNotes.remove(closest);
							curRenderedNotes.remove(closest, true);
							addUndoAction(DELETE_NOTE, !closest.isEvent ? {notes: [closest]} : {events: [closest]});
						}
						if (selectedNotes.length == 1)
							onSelectNote();
						forceDataUpdate = true;
					}
					else if (!pointer.altHeld && pointer.y >= gridBg.y && pointer.y < gridBg.y + gridBg.height)
					{
						var strumTime:Float = Conductor.preciseBPM(PlayState.SONG)
							? Conductor.beatToSeconds((cachedSectionRow[curSec] + diffY / GRID_SIZE / curZoom) / 4)
							: (diffY / GRID_SIZE * Conductor.stepCrochet / curZoom) + cachedSectionTimes[curSec];
						if (noteData >= 0)
						{
							trace('Added note at time: $strumTime');
							var didAdd:Bool = false;

							var noteSetupData:Array<Dynamic> = [strumTime, noteData, 0];
							var typeSelected:String = noteTypes[noteTypeDropDown.selectedIndex].trim();
							if (typeSelected != null && typeSelected.length > 0)
								noteSetupData.push(typeSelected);

							var noteAdded:MetaNote = createNote(noteSetupData);
							for (num in sectionFirstNoteID...notes.length)
							{
								var note = notes[num];
								if (note.strumTime >= strumTime)
								{
									notes.insert(num, noteAdded);
									didAdd = true;
									break;
								}
							}
							if (!didAdd)
								notes.push(noteAdded);

							if (!pointer.altHeld)
								resetSelectedNotes();

							selectedNotes.push(noteAdded);
							addUndoAction(ADD_NOTE, {notes: [noteAdded]});
						}
						else if (!lockedEvents)
						{
							trace('Added event at time: $strumTime');
							var didAdd:Bool = false;

							var eventAdded:EventMetaNote = createEvent([
								strumTime,
								[
									[
										eventsList[Std.int(Math.max(eventDropDown.selectedIndex, 0))][0],
										value1InputText.text,
										value2InputText.text
									]
								]
							]);
							for (num in sectionFirstEventID...events.length)
							{
								var event = events[num];
								if (event.strumTime >= strumTime)
								{
									events.insert(num, eventAdded);
									didAdd = true;
									break;
								}
							}
							if (!didAdd)
								events.push(eventAdded);

							if (!pointer.altHeld)
								resetSelectedNotes();

							selectedNotes.push(eventAdded);
							addUndoAction(ADD_NOTE, {events: [eventAdded]});
						}
						onSelectNote();
						softReloadNotes();
					}
				}
			}
		}
		else if (!blocked)
		{
			if (pointer.justPressed)
				resetSelectedNotes();

			dummyArrow.visible = false;
		}
	}

	function moveSelectedNotes(noteData:Int = 0, lastY:Float) // This turns selected notes into moving notes
	{
		var originalNotes:Array<MetaNote> = [];
		var originalEvents:Array<EventMetaNote> = [];
		var movedNotes:Array<MetaNote> = [];
		var movedEvents:Array<EventMetaNote> = [];
		for (note in selectedNotes)
		{
			if (note == null)
				continue;

			if (!note.isEvent)
			{
				notes.remove(note);
				var secNum:Int = 0;
				for (time in cachedSectionTimes)
				{
					if (time > note.strumTime)
						break;
					secNum++;
				}
				originalNotes.push(note);
				var mov:MetaNote = createNote(note.songData, secNum);
				movingNotes.add(mov);
				movedNotes.push(mov);
			}
			else
			{
				events.remove(cast(note, EventMetaNote));
				originalEvents.push(cast(note, EventMetaNote));
				var mov:EventMetaNote = createEvent(note.songData);
				movingNotes.add(mov);
				movedEvents.push(mov);
			}
		}
		selectedNotes = movingNotes.members.copy();
		isMovingNotes = true;
		movingNotesLastY = lastY;
		movingNotesLastData = noteData;
		movingNotes.sort(cast PlayState.sortByTime);
		addUndoAction(MOVE_NOTE, {
			originalNotes: originalNotes,
			originalEvents: originalEvents,
			movedNotes: movedNotes,
			movedEvents: movedEvents
		});
		softReloadNotes();
	}

	function stopMovingNotes() // This turns moving notes into saved notes
	{
		var pushedNotes:Array<MetaNote> = [];
		var pushedEvents:Array<EventMetaNote> = [];
		movingNotes.forEachAlive(function(note:MetaNote)
		{
			if (!note.isEvent)
			{
				notes.push(note);
				pushedNotes.push(note);
			}
			else
			{
				events.push(cast(note, EventMetaNote));
				pushedEvents.push(cast(note, EventMetaNote));
			}
		});
		notes.sort(PlayState.sortByTime);
		events.sort(PlayState.sortByTime);
		movingNotes.clear();
		isMovingNotes = false;
		softReloadNotes();
	}

	function makeNoteDataCopy(originalData:Array<Dynamic>, isEvent:Bool)
	{
		var dataCopy:Array<Dynamic> = originalData.copy();
		if (isEvent)
		{
			var eventGrp:Array<Array<Dynamic>> = cast dataCopy[1].copy();
			for (num => subEvent in eventGrp)
				eventGrp[num] = subEvent.copy();

			dataCopy[1] = eventGrp;
		}
		return dataCopy;
	}

	function updateScrollY()
	{
		var secStartTime:Null<Float> = cast cachedSectionTimes[curSec];
		var secCrochet:Null<Float> = cast cachedSectionCrochets[curSec];
		var secRows:Null<Float> = cast cachedSectionRow[curSec];
		if (secStartTime == null || secCrochet == null || secRows == null)
			return;

		scrollY = Conductor.preciseBPM(PlayState.SONG)
			? Conductor.getStep(Conductor.songPosition) * GRID_SIZE * curZoom - FlxG.height / 2
			: (((Conductor.songPosition - secStartTime) / secCrochet * GRID_SIZE * 4) + (secRows * GRID_SIZE)) * curZoom - FlxG.height / 2;
	}

	function updateSelectionBox()
	{
		var diffX:Float = FlxG.mouse.viewX - selectionStart.x;
		var diffY:Float = FlxG.mouse.viewY - selectionStart.y;
		selectionBox.setPosition(selectionStart.x, selectionStart.y);

		if (diffX < 0) // Fixes negative X scale
		{
			diffX = Math.abs(diffX);
			selectionBox.x -= diffX;
		}
		if (diffY < 0) // Fixes negative Y scale
		{
			diffY = Math.abs(diffY);
			selectionBox.y -= diffY;
		}
		selectionBox.scale.set(diffX, diffY);
		selectionBox.updateHitbox();
	}

	function showOutput(message:String, isError:Bool = false)
	{
		trace(message);
		if (isError)
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.6);
		else
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		outputToast.show(message, isError);
	}

	function resetSelectedNotes()
	{
		for (note in selectedNotes)
		{
			if (note == null || !note.exists)
				continue;

			note.colorTransform.redMultiplier = note.colorTransform.greenMultiplier = note.colorTransform.blueMultiplier = 1;
			if (note.animation.curAnim != null)
				note.animation.curAnim.curFrame = 0;
		}
		selectedNotes = [];
		onSelectNote();
		forceDataUpdate = true;
	}

	function onSelectNote()
	{
		if (selectedNotes.length == 1) // Only one note selected
		{
			var note:MetaNote = selectedNotes[0];
			strumTimeStepper.value = note.strumTime;
			if (!note.isEvent) // Normal note
			{
				susLengthLastVal = susLengthStepper.value = note.sustainLength;
				noteTypeDropDown.selectedIndex = Std.int(Math.max(0, noteTypes.indexOf(note.noteType)));
			}
			else // Event note
			{
				var eventNote:EventMetaNote = cast(selectedNotes[0], EventMetaNote);
				updateSelectedEventText();
			}
		}
		else if (selectedNotes.length > 1)
		{
			susLengthStepper.min = -susLengthStepper.max;
			susLengthLastVal = susLengthStepper.value = 0;
			strumTimeStepper.value = selectedNotes[0].strumTime;
			noteTypeDropDown.selectedLabel = '';
			eventDropDown.selectedLabel = '';
			value1InputText.text = '';
			value2InputText.text = '';
		}
		refreshSelectedEventPanel();
		forceDataUpdate = true;
	}

	function updateSelectedEventText()
	{
		if (selectedEventText == null)
			return;

		if (selectedNotes.length == 1 && selectedNotes[0] != null && selectedNotes[0].isEvent)
		{
			var eventNote:EventMetaNote = cast(selectedNotes[0], EventMetaNote);
			if (eventNote.events == null || eventNote.events.length < 1)
			{
				selectedEventText.visible = false;
				refreshSelectedEventPanel();
				return;
			}
			curEventSelected = Std.int(FlxMath.bound(curEventSelected, 0, eventNote.events.length - 1));
			selectedEventText.text = chartPhrase('event_panel.selected_event', 'Selected Event: {1} / {2}',
				[curEventSelected + 1, eventNote.events.length]);
			selectedEventText.visible = true;

			var myEvent:Array<String> = eventNote.events[curEventSelected];
			if (myEvent != null)
			{
				var eventName:String = (myEvent[0] != null) ? myEvent[0] : '';
				final availableEvents:Array<Array<String>> = eventsList != null ? eventsList : [];
				for (num => event in availableEvents)
				{
					if (event[0] == eventName)
					{
						eventDropDown.selectedIndex = num;
						break;
					}
				}
				if (value1InputText != null)
					value1InputText.text = (myEvent.length > 1 && myEvent[1] != null) ? myEvent[1] : '';
				if (value2InputText != null)
					value2InputText.text = (myEvent.length > 2 && myEvent[2] != null) ? myEvent[2] : '';

			}
		}
		else
			selectedEventText.visible = false;
		refreshSelectedEventPanel();
	}

	function refreshSelectedEventPanel():Void
	{
		if (selectedEventPanelText == null)
			return;

		if (selectedNotes.length == 1 && selectedNotes[0].isEvent)
		{
			var eventNote:EventMetaNote = cast selectedNotes[0];
			var stackedNotes:Array<EventMetaNote> = getEventsAtSameTime(eventNote);
			var totalEvents:Int = 0;
			for (note in stackedNotes)
				if (note != null && note.events != null)
					totalEvents += note.events.length;

			var lines:Array<String> = [];
			lines.push(chartPhrase('event_panel.time', 'Time: {1} ms', [FlxMath.roundDecimal(eventNote.strumTime, 2)]));
			lines.push(chartPhrase('event_panel.total', 'Total: {1}', [totalEvents]));
			if (stackedNotes.length > 1)
				lines.push(chartPhrase('event_panel.event_notes', 'Event Notes: {1}', [stackedNotes.length]));
			lines.push('');

			for (noteIndex in 0...stackedNotes.length)
			{
				var note:EventMetaNote = stackedNotes[noteIndex];
				if (note == null || note.events == null)
					continue;

				if (stackedNotes.length > 1)
				{
					var noteMarker:String = (note == eventNote) ? '>' : '-';
					lines.push(chartPhrase('event_panel.event_note', '{1} Event Note {2}', [noteMarker, noteIndex + 1]));
				}

				for (i in 0...note.events.length)
				{
					var eventData:Array<String> = note.events[i];
					var marker:String = (note == eventNote && i == curEventSelected) ? '>' : '-';
					var name:String = (eventData != null && eventData[0] != null && eventData[0].length > 0) ? eventData[0] : chartPhrase('event_panel.empty', '(Empty)');
					var value1:String = (eventData != null && eventData.length > 1 && eventData[1] != null && eventData[1].length > 0) ? eventData[1] : chartPhrase('event_panel.blank', '(blank)');
					var value2:String = (eventData != null && eventData.length > 2 && eventData[2] != null && eventData[2].length > 0) ? eventData[2] : chartPhrase('event_panel.blank', '(blank)');

					lines.push('$marker ${i + 1}. $name');
					lines.push('   v1: $value1');
					lines.push('   v2: $value2');
				}

				if (noteIndex < stackedNotes.length - 1)
					lines.push('');
			}

			selectedEventPanelText.text = lines.join('\n');
		}
		else if (selectedNotes.length > 1)
		{
			var selectedEvents:Int = 0;
			for (note in selectedNotes)
			{
				if (note != null && note.isEvent)
					selectedEvents++;
			}
			selectedEventPanelText.text = selectedEvents > 0 ? chartPhrase('event_panel.multiple_selected',
				'{1} events are selected.\nSelect a single event to inspect its values.', [selectedEvents]) : chartPhrase('event_panel.no_events_selected',
				'The current selection does not include any events.');
		}
		else
			selectedEventPanelText.text = chartPhrase('ui.select_an_event_to_inspect_its_stacked_values',
				'Select an event to inspect its stacked values.');
	}

	function getEventsAtSameTime(target:EventMetaNote):Array<EventMetaNote>
	{
		var stacked:Array<EventMetaNote> = [];
		if (target == null)
			return stacked;

		stacked.push(target);
		for (event in events)
		{
			if (event == null || event == target)
				continue;

			if (Math.abs(event.strumTime - target.strumTime) <= 0.01)
				stacked.push(event);
		}
		return stacked;
	}

	function refreshStrumGridMetrics():Void
	{
		var extras = PlayState.SONG != null && PlayState.SONG.extraStrumLines != null
			? Std.int(Math.min(5, PlayState.SONG.extraStrumLines.length)) : 0;
		GRID_PLAYERS = 2 + extras;
		var columns = GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER + (SHOW_EVENT_COLUMN ? 1 : 0);
		GRID_SIZE = Std.int(FlxMath.bound(Math.floor((FlxG.width - 260) / Math.max(1, columns)), 24, 40));
	}

	function strumGridStripes():Array<Int>
	{
		var columns:Int = SHOW_EVENT_COLUMN ? 1 : 0;
		var result:Array<Int> = [];
		for (i in 0...GRID_PLAYERS)
		{
			if (columns > 0) result.push(columns);
			columns += GRID_COLUMNS_PER_PLAYER;
		}
		return result;
	}

	function configureStrumGrid(grid:ChartingGridSprite, current:Bool):Void
	{
		if (grid == null) return;
		var columns = GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER + (SHOW_EVENT_COLUMN ? 1 : 0);
		var colors = current ? gridColors : gridColorsOther;
		grid.setColumnCount(columns, colors[0], colors[1]);
		grid.stripes = strumGridStripes();
		grid.screenCenter(X);
	}

	inline function chartGridX():Float
	{
		var columns = GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER + (SHOW_EVENT_COLUMN ? 1 : 0);
		return (FlxG.width - columns * GRID_SIZE) * 0.5;
	}

	function addEditorStrumPreview(lineIndex:Int):Void
	{
		var startX = gridBg.x + (SHOW_EVENT_COLUMN ? GRID_SIZE : 0);
		var startY = FlxG.height / 2;
		for (lane in 0...GRID_COLUMNS_PER_PLAYER)
		{
			var note = new StrumNote(startX + GRID_SIZE * (lineIndex * GRID_COLUMNS_PER_PLAYER + lane), startY, lane, 0);
			note.scrollFactor.set();
			note.playAnim('static');
			note.alpha = 0.4;
			note.updateHitbox();
			if (note.width > note.height)
				note.setGraphicSize(GRID_SIZE);
			else
				note.setGraphicSize(0, GRID_SIZE);
			note.updateHitbox();
			note.x += GRID_SIZE / 2 - note.width / 2;
			note.y += GRID_SIZE / 2 - note.height / 2;
			strumLineNotes.add(note);
		}
	}

	function addEditorStrumIcon(lineIndex:Int):Void
	{
		var icon = new HealthIcon();
		icon.autoAdjustOffset = false;
		icon.y = 50;
		icon.alpha = 0.6;
		icon.scrollFactor.set();
		icon.scale.set(0.3, 0.3);
		icon.updateHitbox();
		icon.ID = lineIndex + 1;
		add(icon);
		icons.push(icon);
	}

	function ensureEditorStrumHeaders():Void
	{
		while (strumLineNotes.length < GRID_PLAYERS * GRID_COLUMNS_PER_PLAYER)
			addEditorStrumPreview(Std.int(strumLineNotes.length / GRID_COLUMNS_PER_PLAYER));
		while (icons.length < GRID_PLAYERS)
			addEditorStrumIcon(icons.length);
	}

	function positionEditorStrumHeaders():Void
	{
		var startX = gridBg.x + (SHOW_EVENT_COLUMN ? GRID_SIZE : 0);
		for (i in 0...strumLineNotes.length)
		{
			var note = strumLineNotes.members[i];
			if (note != null)
				note.x = startX + GRID_SIZE * i + (GRID_SIZE - note.width) * 0.5;
		}

		for (i in 0...icons.length)
		{
			var icon = icons[i];
			icon.x = startX + GRID_SIZE * (i * GRID_COLUMNS_PER_PLAYER + GRID_COLUMNS_PER_PLAYER * 0.5) - icon.width * 0.5;
		}

		if (eventIcon != null)
			eventIcon.x = gridBg.x + GRID_SIZE * 0.5 - eventIcon.width * 0.5;
		if (timeLine != null)
			timeLine.x = gridBg.x;
		if (eventLockOverlay != null)
			eventLockOverlay.x = gridBg.x;
		updateVortexIndicatorPosition();
	}

	function refreshStrumLayoutInEditor():Void
	{
		refreshStrumGridMetrics();
		ensureEditorStrumHeaders();
		updateJsonData();
		_lastSec = -1;
		loadSection();
	}

	function createGrids()
	{
		var destroyed:Bool = false;
		var stripes:Array<Int> = null;
		if (prevGridBg != null)
		{
			stripes = prevGridBg.stripes;
			remove(prevGridBg);
			remove(gridBg);
			remove(nextGridBg);
			prevGridBg = FlxDestroyUtil.destroy(prevGridBg);
			gridBg = FlxDestroyUtil.destroy(gridBg);
			nextGridBg = FlxDestroyUtil.destroy(nextGridBg);
			destroyed = true;
		}

		var columnCount:Int = (GRID_COLUMNS_PER_PLAYER * GRID_PLAYERS) + (SHOW_EVENT_COLUMN ? 1 : 0);
		gridBg = new ChartingGridSprite(columnCount, gridColors[0], gridColors[1]);
		gridBg.screenCenter(X);

		prevGridBg = new ChartingGridSprite(columnCount, gridColorsOther[0], gridColorsOther[1]);
		nextGridBg = new ChartingGridSprite(columnCount, gridColorsOther[0], gridColorsOther[1]);
		prevGridBg.x = nextGridBg.x = gridBg.x;
		prevGridBg.stripes = nextGridBg.stripes = gridBg.stripes = stripes;

		if (destroyed)
		{
			insert(getFirstNull(), prevGridBg);
			insert(getFirstNull(), nextGridBg);
			insert(getFirstNull(), gridBg);
			loadSection();
		}
		else
		{
			add(prevGridBg);
			add(nextGridBg);
			add(gridBg);
		}
	}

	var cachedSectionRow:Array<Int>;
	var cachedSectionTimes:Array<Float>;
	var cachedSectionCrochets:Array<Float>;
	var cachedSectionBPMs:Array<Float>;
	var bpmEditorReady:Bool = false;
	var bpmEditorExternalEvents:Array<Dynamic> = null;
	var bpmEventSignature:String = null;
	var bpmSettingsUpdating:Bool = false;
	var bpmModeDropdown:PsychUIDropDownMenu;
	var bpmPriorityDropdown:PsychUIDropDownMenu;
	var bpmRetimeDropdown:PsychUIDropDownMenu;

	function loadChart(song:SwagSong)
	{
		bpmEditorReady = false;
		bpmEventSignature = null;
		bpmEditorExternalEvents = null;
		#if android
		chartSaveUri = null;
		#end
		PlayState.SONG = ChartEditorTiming.ensureSongBasics(song);
		if (bpmModeDropdown != null)
		{
			var settings = PlayState.SONG.bpmSettings;
			bpmSettingsUpdating = true;
			bpmModeDropdown.selectedLabel = settings != null && settings.mode == 'precise' ? 'precise' : 'compatible';
			bpmPriorityDropdown.selectedLabel = settings != null && settings.sameTimePriority == 'section' ? 'section' : 'event';
			bpmRetimeDropdown.selectedLabel = settings != null && settings.editorRetime == 'keepStep' ? 'keepStep' : 'keepTime';
			bpmSettingsUpdating = false;
		}
		StageData.loadDirectory(PlayState.SONG);
		syncChartTiming();
	}

	function syncChartTiming(?mapChanges:Bool = true):Void
	{
		ChartEditorTiming.syncConductor(PlayState.SONG, mapChanges);
		if (mapChanges && Conductor.preciseBPM(PlayState.SONG))
		{
			var previousEvents = PlayState.SONG.events;
			if (bpmEditorReady) PlayState.SONG.events = [for (event in events) if (event != null) event.songData];
			Conductor.mapBPMChanges(PlayState.SONG, bpmEditorExternalEvents);
			PlayState.SONG.events = previousEvents;
		}
	}

	function addBPMTab():Void
	{
		var tab = mainBox.getTab('BPM').menu;
		var settings = PlayState.SONG.bpmSettings;
		bpmSettingsUpdating = true;
		tab.add(new EditorText(10, 10, 300, 'BPM mode (stored in chart):'));
		bpmModeDropdown = new PsychUIDropDownMenu(10, 30, ['compatible', 'precise'], function(_, value) {
			if (bpmSettingsUpdating) return;
			ensureBPMSettings().mode = value;
			if (value == 'precise' && bpmEditorExternalEvents == null)
			{
				try {
					var sidecar = Song.getEventsChart(Paths.formatToSongPath(PlayState.SONG.song));
					if (sidecar != null) bpmEditorExternalEvents = sidecar.events;
				} catch (e:Dynamic) trace('Failed to load BPM events: $e');
			}
			_cacheSections();
			repositionTimingObjects();
			loadSection();
		});
		bpmModeDropdown.selectedLabel = settings != null && settings.mode == 'precise' ? 'precise' : 'compatible';
		tab.add(bpmModeDropdown);
		tab.add(new EditorText(10, 80, 300, 'Precise: same-time priority:'));
		bpmPriorityDropdown = new PsychUIDropDownMenu(10, 100, ['event', 'section'], function(_, value) {
			if (bpmSettingsUpdating) return;
			ensureBPMSettings().sameTimePriority = value;
			_cacheSections();
			repositionTimingObjects();
			loadSection();
		});
		bpmPriorityDropdown.selectedLabel = settings != null && settings.sameTimePriority == 'section' ? 'section' : 'event';
		tab.add(bpmPriorityDropdown);
		tab.add(new EditorText(10, 150, 300, 'Precise: when changing BPM:'));
		bpmRetimeDropdown = new PsychUIDropDownMenu(10, 170, ['keepTime', 'keepStep'], function(_, value) {
			if (!bpmSettingsUpdating) ensureBPMSettings().editorRetime = value;
		});
		bpmRetimeDropdown.selectedLabel = settings != null && settings.editorRetime == 'keepStep' ? 'keepStep' : 'keepTime';
		tab.add(bpmRetimeDropdown);
		bpmSettingsUpdating = false;
	}

	function ensureBPMSettings():backend.Song.BPMSettings
	{
		if (PlayState.SONG.bpmSettings == null) PlayState.SONG.bpmSettings = {mode: 'compatible', sameTimePriority: 'event', editorRetime: 'keepTime'};
		return PlayState.SONG.bpmSettings;
	}

	function repositionTimingObjects():Void
	{
		if (!bpmEditorReady) return;
		for (note in notes) if (note != null)
		{
			positionNoteYOnTime(note, sectionIndexForTime(note.strumTime));
			if (note.sustainLength > 0) note.setSustainLength(note.sustainLength, noteStepCrochet(note), curZoom, true);
		}
		for (event in events) if (event != null) positionNoteYOnTime(event, sectionIndexForTime(event.strumTime));
	}

	function refreshBPMEvents():Void
	{
		var relevant:Array<Dynamic> = [];
		for (event in events)
			if (event != null && event.events != null)
				for (data in event.events)
					if (data != null && data.length > 1 && (data[0] == 'Change BPM' || data[0] == 'BPM Change'))
						relevant.push([event.strumTime, data[0], data[1]]);
		var signature = Json.stringify(relevant);
		if (signature == bpmEventSignature) return;
		var previousSignature = bpmEventSignature;
		bpmEventSignature = signature;
		if (previousSignature != null && PlayState.SONG.bpmSettings.editorRetime == 'keepStep')
		{
			applyBPMEdit(cachedSectionTimes.copy(), Conductor.bpmChangeMap.copy());
			return;
		}
		_cacheSections();
		repositionTimingObjects();
		loadSection();
	}

	function applyBPMEdit(oldTimes:Array<Float>, oldMap:Array<backend.Conductor.BPMChangeEvent>):Void
	{
		if (!Conductor.preciseBPM(PlayState.SONG))
		{
			adaptNotesToNewTimes(oldTimes);
			return;
		}
		setSongPlaying(false);
		_cacheSections();
		if (PlayState.SONG.bpmSettings.editorRetime == 'keepStep' && oldMap != null && oldMap.length > 0)
		{
			undoActions = [];
			function oldStep(time:Float):Float
			{
				var index = Conductor.findBPMChangeIndex(oldMap, time);
				var change = oldMap[index < 0 ? 0 : index];
				return change.stepTime + (time - change.songTime) / change.stepCrochet;
			}
			for (note in notes)
			{
				if (note == null) continue;
				var start = Conductor.beatToSeconds(oldStep(note.strumTime) / 4);
				var end = Conductor.beatToSeconds(oldStep(note.strumTime + note.sustainLength) / 4);
				note.setStrumTime(start);
				note.setSustainLength(Math.max(0, end - start), Conductor.getCrotchetAtTime(start) / 4, curZoom, true);
			}
			for (event in events)
			{
				if (event == null) continue;
				var timingEvent = false;
				for (data in event.events)
					if (data != null && (data[0] == 'Change BPM' || data[0] == 'BPM Change')) timingEvent = true;
				// BPM events anchor the new tempo map; other events follow the grid.
				if (!timingEvent) event.setStrumTime(Conductor.beatToSeconds(oldStep(event.strumTime) / 4));
			}
		}
		repositionTimingObjects();
		forceDataUpdate = true;
		loadSection();
	}

	function warnIfHighBPM(value:Float, context:String):Void
	{
		if (value > HIGH_BPM_WARNING)
			showOutput(chartPhrase('messages.high_bpm_warning',
				'Warning: {1} BPM is over {2}. This can make charting harder and may expose weird timing bugs.',
				[context, Std.int(HIGH_BPM_WARNING)]), true);
	}

	function loadMusic(?killAudio:Bool = false)
	{
		bpmEditorExternalEvents = null;
		if (Conductor.preciseBPM(PlayState.SONG))
		{
			try {
				var sidecar = Song.getEventsChart(Paths.formatToSongPath(PlayState.SONG.song));
				if (sidecar != null) bpmEditorExternalEvents = sidecar.events;
			} catch (e:Dynamic) trace('Failed to load BPM events: $e');
		}
		setSongPlaying(false);
		var time:Float = Conductor.songPosition;

		if (killAudio)
		{
			var sndsToKill:Array<String> = [];
			for (key => snd in Paths.currentTrackedSounds)
			{
				if (key.contains('/songs/${Paths.formatToSongPath(PlayState.SONG.song)}/') && snd != null)
				{
					sndsToKill.push(key);
					snd.close();
				}
			}

			for (key in sndsToKill)
			{
				Assets.cache.clear(key);
				Paths.currentTrackedSounds.remove(key);
				Paths.forgetAsset(key);
			}
		}

		try
		{
			FlxG.sound.playMusic(Paths.inst(PlayState.SONG.song), 0);
			FlxG.sound.music.pause();
			FlxG.sound.music.time = time;
			FlxG.sound.music.onComplete = (function() songFinished = true);
		}
		catch (e:Exception)
		{
			FlxG.log.error('Error loading song: $e');
			_cacheSections();
			return;
		}

		@:privateAccess vocals.cleanup(true);
		@:privateAccess opponentVocals.cleanup(true);
		waveformGeneralVoices = false;
		if (PlayState.SONG.needsVoices)
		{
			try
			{
				var playerVocals:Sound = Paths.voices(PlayState.SONG.song,
					(characterData.vocalsP1 == null || characterData.vocalsP1.length < 1) ? 'Player' : characterData.vocalsP1);
				vocals.load(playerVocals != null ? playerVocals : Paths.voices(PlayState.SONG.song));
				vocals.volume = 0;
				vocals.play();
				vocals.pause();
				vocals.time = time;

				var oppVocals:Sound = Paths.voices(PlayState.SONG.song,
					(characterData.vocalsP2 == null || characterData.vocalsP2.length < 1) ? 'Opponent' : characterData.vocalsP2);
				waveformGeneralVoices = playerVocals == null && (oppVocals == null || oppVocals.length <= 0);
				if (oppVocals != null && oppVocals.length > 0)
				{
					opponentVocals.load(oppVocals);
					opponentVocals.volume = 0;
					opponentVocals.play();
					opponentVocals.pause();
					opponentVocals.time = time;
				}
			}
			catch (e:Dynamic)
			{
			}
		}

		#if DISCORD_ALLOWED
		DiscordClient.changePresence(chartPhrase('presence.title', 'Chart Editor'),
			chartPhrase('presence.song', 'Song: {1}', [PlayState.SONG.song]));
		#end

		updateAudioVolume();
		setPitch();
		_cacheSections();
	}

	function onSongComplete()
	{
		trace('song completed');
		setSongPlaying(false);
		Conductor.songPosition = FlxG.sound.music.time = vocals.time = opponentVocals.time = FlxG.sound.music.length - 1;
		curSec = PlayState.SONG.notes.length - 1;
		forceDataUpdate = true;
	}

	function updateAudioVolume()
	{
		FlxG.sound.music.volume = instVolumeStepper.value;
		vocals.volume = playerVolumeStepper.value;
		opponentVocals.volume = opponentVolumeStepper.value;
		if (instMuteCheckBox.checked)
			FlxG.sound.music.volume = 0;
		if (playerMuteCheckBox.checked)
			vocals.volume = 0;
		if (opponentMuteCheckBox.checked)
			opponentVocals.volume = 0;
	}

	var playbackRate:Float = 1;
	static inline final PLAYBACK_RATE_SNAP:Float = 0.05;
	var preservePitchCheckBox:PsychUICheckBox;

	function changePlaybackRate(value:Float):Void
		updatePlaybackRate(value, true);

	function updatePlaybackRate(value:Float, snapToOne:Bool):Void
	{
		if (snapToOne && Math.abs(value - 1) <= PLAYBACK_RATE_SNAP)
			value = 1;
		playbackRate = FlxMath.bound(value, playbackSlider.min, playbackSlider.max);
		if (playbackSlider.value != playbackRate)
			playbackSlider.value = playbackRate;
		refreshPreservePitchAvailability();
		setPitch();
	}

	function refreshPreservePitchAvailability():Void
	{
		if (preservePitchCheckBox == null)
			return;

		var available:Bool = playbackRate <= AudioTempo.MAX_STABLE_TEMPO;
		if (!available && preservePitchCheckBox.checked)
		{
			preservePitchCheckBox.checked = false;
			chartEditorSave.data.preservePitch = false;
		}
		preservePitchCheckBox.active = available;
		preservePitchCheckBox.alpha = available ? 1 : 0.5;
	}

	function setPitch(?value:Null<Float>)
	{
		#if FLX_PITCH
		if (value == null)
			value = playbackRate;
		var preservePitch:Bool = preservePitchCheckBox != null && preservePitchCheckBox.checked;
		AudioTempo.apply(FlxG.sound.music, value, preservePitch);
		AudioTempo.apply(vocals, value, preservePitch);
		AudioTempo.apply(opponentVocals, value, preservePitch);
		#end
	}

	function setSongPlaying(doPlay:Bool)
	{
		if (FlxG.sound.music == null)
			return;

		vocals.time = FlxG.sound.music.time;
		opponentVocals.time = FlxG.sound.music.time;

		if (doPlay)
		{
			FlxG.sound.music.play();
			if (FlxG.sound.music.time < vocals.length)
				vocals.play(true, FlxG.sound.music.time);
			if (FlxG.sound.music.time < opponentVocals.length)
				opponentVocals.play(true, FlxG.sound.music.time);
			setPitch();
			updateAudioVolume();
		}
		else
		{
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}

		for (note in strumLineNotes)
		{
			note.alpha = doPlay ? 1 : 0.4;
			if (!doPlay)
			{
				note.playAnim('static');
				note.resetAnim = 0;
			}
		}
	}

	function reloadNotes()
	{
		bpmEditorReady = false;
		selectedNotes = [];
		for (note in notes)
			if (note != null)
				note.destroy();
		for (event in events)
			if (event != null)
				event.destroy();
		notes = [];
		events = [];
		undoActions = [];

		for (secNum => section in PlayState.SONG.notes)
			for (note in section.sectionNotes)
				if (note != null)
					notes.push(createNote(note, secNum));

		if (PlayState.SONG.extraStrumLines != null)
		{
			var count = Std.int(Math.min(5, PlayState.SONG.extraStrumLines.length));
			for (extraIndex in 0...count)
			{
				var line = PlayState.SONG.extraStrumLines[extraIndex];
				if (line == null || line.notes == null) continue;
				for (raw in line.notes)
				{
					if (raw == null || raw.length < 3) continue;
					var lane = Std.int(raw[1]);
					if (lane < 0 || lane >= GRID_COLUMNS_PER_PLAYER) continue;
					var editorData:Array<Dynamic> = cast(raw, Array<Dynamic>).copy();
					editorData[1] = (2 + extraIndex) * GRID_COLUMNS_PER_PLAYER + lane;
					var meta = createNote(editorData, sectionIndexForTime(editorData[0]));
					meta.strumLineIndex = 2 + extraIndex;
					notes.push(meta);
				}
			}
		}

		for (eventNum => event in PlayState.SONG.events)
			if (event != null
				&& (cachedSectionTimes.length < 1
					|| event[0] < cachedSectionTimes[cachedSectionTimes.length - 1])) // dont spawn events over the time limit
				events.push(createEvent(event));

		notes.sort(PlayState.sortByTime);
		events.sort(PlayState.sortByTime);
		bpmEditorReady = true;
		if (Conductor.preciseBPM(PlayState.SONG))
		{
			_cacheSections();
			repositionTimingObjects();
		}

		trace('Note count: ${notes.length}');
		trace('Events count: ${events.length}');
		loadSection();
	}

	function createNote(note:Dynamic, ?secNum:Null<Int> = null)
	{
		if (secNum == null)
			secNum = curSec;
		var section = PlayState.SONG.notes[secNum];

		var daStrumTime:Float = note[0];
		var daNoteData:Int = Std.int(note[1] % GRID_COLUMNS_PER_PLAYER);
		var gottaHitNote:Bool = (note[1] < GRID_COLUMNS_PER_PLAYER);

		var swagNote:MetaNote = new MetaNote(daStrumTime, daNoteData, note);
		swagNote.mustPress = gottaHitNote;
		var bank:Int = Math.floor(note[1] / GRID_COLUMNS_PER_PLAYER);
		swagNote.strumLineIndex = bank == 0 ? 1 : (bank == 1 ? 0 : bank);
		swagNote.setSustainLength(note[2], cachedSectionCrochets[secNum] / 4, curZoom, true);
		swagNote.gfNote = (section.gfSection && gottaHitNote == section.mustHitSection);
		swagNote.noteType = note[3];
		swagNote.scrollFactor.x = 0;
		var txt:FlxText = swagNote.findNoteTypeText(swagNote.noteType != null ? noteTypes.indexOf(swagNote.noteType) : 0);
		if (txt != null)
			txt.visible = showNoteTypeLabels;

		swagNote.updateHitbox();
		if (swagNote.width > swagNote.height)
			swagNote.setGraphicSize(GRID_SIZE);
		else
			swagNote.setGraphicSize(0, GRID_SIZE);

		swagNote.updateHitbox();
		swagNote.active = false;
		positionNoteXByData(swagNote);
		positionNoteYOnTime(swagNote, secNum);
		return swagNote;
	}

	function createEvent(event:Dynamic)
	{
		var daStrumTime:Float = event[0];
		var swagEvent:EventMetaNote = new EventMetaNote(daStrumTime, event);

		swagEvent.scrollFactor.x = 0;
		swagEvent.active = false;

		var secNum:Int = sectionIndexForTime(daStrumTime);
		positionEventX(swagEvent);
		positionNoteYOnTime(swagEvent, secNum);
		return swagEvent;
	}

	function _cacheSections()
	{
		var time:Float = 0;
		var row:Int = 0;
		cachedSectionRow = [];
		cachedSectionTimes = [];
		cachedSectionCrochets = [];
		cachedSectionBPMs = [];

		if (PlayState.SONG == null)
		{
			cachedSectionRow.push(0);
			cachedSectionTimes.push(0);
			cachedSectionCrochets.push(0);
			cachedSectionBPMs.push(0);
			return;
		}
		syncChartTiming();
		var precise = Conductor.preciseBPM(PlayState.SONG);

		var bpm:Float = PlayState.SONG.bpm;
		var reachedLimit:Bool = false;
		for (secNum => section in PlayState.SONG.notes)
		{
			if (precise) time = Conductor.beatToSeconds(row / 4);
			var secs:Null<Float> = cast section.sectionBeats;
			if (secs == null || Math.isNaN(secs) || secs <= 0)
				section.sectionBeats = 4;

			if (precise)
				bpm = Conductor.getBPMFromSeconds(time).bpm;
			else if (section.changeBPM)
				bpm = section.bpm;
			var beat:Float = Conductor.calculateCrochet(bpm);

			cachedSectionRow.push(row);
			cachedSectionTimes.push(time);
			cachedSectionCrochets.push(beat);
			cachedSectionBPMs.push(bpm);

			var rowRound:Int = Math.round(4 * section.sectionBeats);
			row += rowRound;
			time = precise ? Conductor.beatToSeconds(row / 4) : time + beat * (rowRound / 4);

			if (FlxG.sound.music != null && time >= FlxG.sound.music.length)
			{
				var lastSectionNum:Int = PlayState.SONG.notes.length - 1;
				if (secNum == lastSectionNum)
				{
					trace('reached limit at section $secNum');
					reachedLimit = true;
				}
			}
		}

		if (FlxG.sound.music != null && !reachedLimit) // Created sections to fill blank space
		{
			var lastSection = PlayState.SONG.notes[PlayState.SONG.notes.length - 1];
			var beat:Float = Conductor.calculateCrochet(bpm);
			var sectionBeats:Float = lastSection != null ? lastSection.sectionBeats : 4;
			var rowRound:Int = Math.round(4 * sectionBeats);
			var timeAdd:Float = beat * (rowRound / 4);
			var mustHitSec:Bool = lastSection != null ? lastSection.mustHitSection : false;
			var changeBpmSec:Bool = precise ? false : (lastSection != null ? lastSection.changeBPM : false);
			var altAnimSec:Bool = lastSection != null ? lastSection.altAnim : false;
			var gfSec:Bool = lastSection != null ? lastSection.gfSection : false;

			while (!reachedLimit)
			{
				if (precise)
				{
					bpm = Conductor.getBPMFromSeconds(time).bpm;
					beat = Conductor.calculateCrochet(bpm);
				}
				PlayState.SONG.notes.push({
					sectionNotes: [],
					sectionBeats: sectionBeats,
					mustHitSection: mustHitSec,
					bpm: bpm,
					changeBPM: changeBpmSec,
					altAnim: altAnimSec,
					gfSection: gfSec
				});

				cachedSectionRow.push(row);
				cachedSectionTimes.push(time);
				cachedSectionCrochets.push(beat);
				cachedSectionBPMs.push(bpm);

				row += rowRound;
				time = precise ? Conductor.beatToSeconds(row / 4) : time + timeAdd;

				if (time >= FlxG.sound.music.length)
				{
					trace('created sections until ${PlayState.SONG.notes.length - 1}');
					reachedLimit = true;
				}
			}
		}
		cachedSectionRow.push(row);
		cachedSectionTimes.push(time);
		if (!precise) syncChartTiming();
	}

	var showPreviousSection:Bool = true;
	var showNextSection:Bool = true;
	var showNoteTypeLabels:Bool = true;
	var forceDataUpdate:Bool = true;

	function loadSection(?sec:Null<Int> = null)
	{
		if (sec != null)
			curSec = sec;
		curSec = Std.int(FlxMath.bound(curSec, 0, PlayState.SONG.notes.length - 1));
		Conductor.bpm = cachedSectionBPMs[curSec];
		configureStrumGrid(gridBg, true);
		configureStrumGrid(prevGridBg, false);
		configureStrumGrid(nextGridBg, false);
		if (timeLine != null)
		{
			timeLine.x = gridBg.x;
			timeLine.setGraphicSize(Std.int(gridBg.width), 4);
			timeLine.updateHitbox();
		}
		positionEditorStrumHeaders();
		for (note in notes)
			if (note != null) positionNoteXByData(note);
		for (event in events)
			if (event != null) positionEventX(event);

		var hei:Float = 0;
		if (curSec > 0)
		{
			prevGridBg.y = cachedSectionRow[curSec - 1] * GRID_SIZE * curZoom;
			prevGridBg.rows = 4 * PlayState.SONG.notes[curSec - 1].sectionBeats * curZoom;
			prevGridBg.visible = showPreviousSection;
			hei += prevGridBg.height;
			eventLockOverlay.y = prevGridBg.y;
		}
		else
			prevGridBg.visible = false;

		if (curSec < PlayState.SONG.notes.length - 1)
		{
			nextGridBg.y = cachedSectionRow[curSec + 1] * GRID_SIZE * curZoom;
			nextGridBg.rows = 4 * PlayState.SONG.notes[curSec + 1].sectionBeats * curZoom;
			nextGridBg.visible = showNextSection;
			hei += nextGridBg.height;
		}
		else
			nextGridBg.visible = false;

		gridBg.y = cachedSectionRow[curSec] * GRID_SIZE * curZoom;
		gridBg.rows = 4 * PlayState.SONG.notes[curSec].sectionBeats * curZoom;
		hei += gridBg.height;
		updateVortexIndicatorPosition();

		if (!prevGridBg.visible)
			eventLockOverlay.y = gridBg.y;
		eventLockOverlay.scale.y = hei;
		eventLockOverlay.updateHitbox();

		softReloadNotes();
		updateHeads();

		var sec = getCurChartSection();
		if (sec != null)
		{
			mustHitCheckBox.checked = sec.mustHitSection;
			gfSectionCheckBox.checked = sec.gfSection;
			altAnimSectionCheckBox.checked = sec.altAnim;
			changeBpmCheckBox.checked = sec.changeBPM;
			changeBpmStepper.value = Conductor.bpm;
			beatsPerSecStepper.value = sec.sectionBeats;

			strumTimeStepper.step = Conductor.stepCrochet;
			susLengthStepper.step = cachedSectionCrochets[curSec] / 4 / 2;
			susLengthStepper.max = susLengthStepper.step * 128;
			if (selectedNotes.length > 1)
				susLengthStepper.min = -susLengthStepper.max;
			else
				susLengthStepper.min = 0;
		}
		prevGridBg.vortexLineEnabled = gridBg.vortexLineEnabled = nextGridBg.vortexLineEnabled = vortexEnabled;
		prevGridBg.vortexLineSpace = gridBg.vortexLineSpace = nextGridBg.vortexLineSpace = GRID_SIZE * 4 * curZoom;
		updateWaveform();
	}

	function softReloadNotes(onlyCurrent:Bool = false)
	{
		if (!onlyCurrent)
			behindRenderedNotes.clear();
		curRenderedNotes.clear();
		var currentMembers:haxe.ds.ObjectMap<MetaNote, Bool> = new haxe.ds.ObjectMap();
		var behindMembers:haxe.ds.ObjectMap<MetaNote, Bool> = new haxe.ds.ObjectMap();

		var minTime:Float = getMinNoteTime(curSec);
		var maxTime:Float = getMaxNoteTime(curSec);
		function curSecFilter(note:MetaNote)
		{
			return (note.strumTime >= minTime && note.strumTime < maxTime);
		}

		var firstNote:Bool = false;
		var firstEvent:Bool = false;
		sectionFirstNoteID = 0;
		sectionFirstEventID = 0;
		for (num => note in notes)
		{
			if (note != null && curSecFilter(note))
			{
				if (!firstNote)
				{
					sectionFirstNoteID = num;
					firstNote = true;
				}
				appendRenderedNote(curRenderedNotes, note, currentMembers);
				note.alpha = (note.strumTime >= Conductor.songPosition) ? 1 : 0.6;
				if (note.hasSustain)
					note.updateSustainToZoom(cachedSectionCrochets[curSec] / 4, curZoom);
			}
		}

		if (SHOW_EVENT_COLUMN)
		{
			for (num => event in events)
			{
				if (event != null && curSecFilter(event))
				{
					if (!firstEvent)
					{
						sectionFirstEventID = num;
						firstEvent = true;
					}
					appendRenderedNote(curRenderedNotes, event, currentMembers);
					event.alpha = (event.strumTime >= Conductor.songPosition) ? 1 : 0.6;
					event.eventText.visible = true;
				}
			}
		}

		if (!onlyCurrent)
		{
			if (showPreviousSection || showNextSection)
			{
				var prevMinTime:Float = getMinNoteTime(curSec - 1);
				var prevMaxTime:Float = getMaxNoteTime(curSec - 1);
				var nextMinTime:Float = getMinNoteTime(curSec + 1);
				var nextMaxTime:Float = getMaxNoteTime(curSec + 1);
				function otherSecFilter(note:MetaNote)
				{
					return (prevGridBg.visible && (note.strumTime >= prevMinTime && note.strumTime < prevMaxTime))
						|| (nextGridBg.visible && (note.strumTime >= nextMinTime && note.strumTime < nextMaxTime));
				}

				for (note in notes)
				{
					if (note == null || !otherSecFilter(note)) continue;
					appendRenderedNote(behindRenderedNotes, note, behindMembers);
					note.alpha = 0.4;
					if (note.hasSustain)
						note.updateSustainToZoom(cachedSectionCrochets[curSec] / 4, curZoom);
				}

				if (SHOW_EVENT_COLUMN)
				{
					for (event in events)
					{
						if (event == null || !otherSecFilter(event)) continue;
						appendRenderedNote(behindRenderedNotes, event, behindMembers);
						event.alpha = 0.4;
						event.eventText.visible = false;
					}
				}
			}
		}
	}

	static function appendRenderedNote(group:FlxTypedGroup<MetaNote>, note:MetaNote, seen:haxe.ds.ObjectMap<MetaNote, Bool>):Void
	{
		if (note == null || seen.exists(note) || (group.maxSize > 0 && group.length >= group.maxSize)) return;
		seen.set(note, true);
		group.members.push(note);
		@:privateAccess group.length++;
		@:privateAccess group.onMemberAdd(note);
	}

	function getMinNoteTime(sec:Int)
	{
		var minTime:Float = Math.NEGATIVE_INFINITY;
		if (sec > 0)
			minTime = cachedSectionTimes[sec];
		return minTime;
	}

	function getMaxNoteTime(sec:Int)
	{
		var maxTime:Float = Math.POSITIVE_INFINITY;
		if (sec + 1 < cachedSectionTimes.length)
			maxTime = cachedSectionTimes[sec + 1];
		return maxTime;
	}

	function positionNoteXByData(note:MetaNote, ?data:Null<Int> = null)
	{
		if (data == null)
			data = note.songData[1];

		var noteX:Float = chartGridX() + (GRID_SIZE - note.width) / 2;
		if (SHOW_EVENT_COLUMN)
			noteX += GRID_SIZE;

		noteX += GRID_SIZE * data;
		note.x = noteX;
	}

	function positionEventX(event:EventMetaNote):Void
	{
		event.x = chartGridX();
		event.eventText.x = event.x - event.eventText.width - 10;
	}

	function positionNoteYOnTime(note:MetaNote, section:Int)
	{
		var time:Float = note.strumTime - cachedSectionTimes[section];
		var noteY:Float = Conductor.preciseBPM(PlayState.SONG)
			? Conductor.getStep(note.strumTime) * GRID_SIZE * curZoom
			: ((time / cachedSectionCrochets[section]) * 4 + cachedSectionRow[section]) * GRID_SIZE * curZoom;
		noteY = Math.max(noteY, -150);
		note.y = noteY + (GRID_SIZE / 2 - note.height / 2);
		note.chartY = noteY;
	}

	var characterData:Dynamic = {};

	function updateJsonData():Void
	{
		for (i in 1...GRID_PLAYERS + 1)
		{
			var character:String = Reflect.field(PlayState.SONG, 'player$i');
			if (i > 2 && PlayState.SONG.extraStrumLines != null && i - 3 < PlayState.SONG.extraStrumLines.length)
			{
				var target = PlayState.SONG.extraStrumLines[i - 3].character;
				character = switch (target == null ? 'gf' : target.toLowerCase())
				{
					case 'dad', 'opponent': PlayState.SONG.player2;
					case 'boyfriend', 'bf', 'player': PlayState.SONG.player1;
					case 'none': null;
					default: PlayState.SONG.gfVersion;
				}
			}
			var data:CharacterFile = loadCharacterFile(character);
			Reflect.setField(characterData, 'iconP$i', data != null && data.healthicon != null ? data.healthicon : 'face');
			Reflect.setField(characterData, 'animatedP$i', data != null && data.animatedIcon == true);
			Reflect.setField(characterData, 'iconFpsP$i', data != null && data.fpsicon != null ? data.fpsicon : 24);
			Reflect.setField(characterData, 'vocalsP$i', data != null && data.vocals_file != null ? data.vocals_file : '');
		}
		var gfData:CharacterFile = loadCharacterFile(PlayState.SONG.gfVersion);
		Reflect.setField(characterData, 'gfIcon', gfData != null && gfData.healthicon != null ? gfData.healthicon : 'gf');
		Reflect.setField(characterData, 'gfAnimated', gfData != null && gfData.animatedIcon == true);
		Reflect.setField(characterData, 'gfIconFps', gfData != null && gfData.fpsicon != null ? gfData.fpsicon : 24);
	}

	var _lastSec:Int = -1;
	var _lastGfSection:Null<Bool> = null;

	function setGfEditorIcon(icon:HealthIcon):Void
	{
		icon.changeIcon(Reflect.field(characterData, 'gfIcon'), true, Reflect.field(characterData, 'gfAnimated') == true,
			Reflect.field(characterData, 'gfIconFps'));
		var scale:Float = 0.3 * (icon.isAnimated ? icon.baseScale : 1);
		icon.scale.set(scale, scale);
		icon.updateHitbox();
	}

	function updateHeads(ignoreCheck:Bool = false):Void
	{
		var curSecData:SwagSection = PlayState.SONG.notes[curSec];
		var isGfSection:Bool = (curSecData != null && curSecData.gfSection == true);
		if (_lastGfSection == isGfSection && _lastSec == curSec && !ignoreCheck)
			return; // optimization

		var activePlayers = GRID_PLAYERS;
		for (i in 0...icons.length)
		{
			var icon:HealthIcon = icons[i];
			icon.visible = i < activePlayers;
			if (!icon.visible) continue;
			var iconName:String = Reflect.field(characterData, 'iconP${icon.ID}');
			icon.changeIcon(iconName, true, Reflect.field(characterData, 'animatedP${icon.ID}') == true,
				Reflect.field(characterData, 'iconFpsP${icon.ID}'));
			var scale:Float = 0.3 * (icon.isAnimated ? icon.baseScale : 1);
			icon.scale.set(scale, scale);
			icon.updateHitbox();
		}
		for (i in 0...strumLineNotes.length)
		{
			var strum = strumLineNotes.members[i];
			if (strum != null) strum.visible = vortexEnabled && Math.floor(i / GRID_COLUMNS_PER_PLAYER) < activePlayers;
		}

		if (icons.length > 1)
		{
			var iconP1:HealthIcon = icons[0];
			var iconP2:HealthIcon = icons[1];
			var mustHitSection:Bool = (curSecData != null && curSecData.mustHitSection == true);
			if (isGfSection)
			{
				if (mustHitSection)
					setGfEditorIcon(iconP1);
				else
					setGfEditorIcon(iconP2);
			}

			if (mustHitSection)
				mustHitIndicator.x = iconP1.x + iconP1.width / 2;
			else
				mustHitIndicator.x = iconP2.x + iconP2.width / 2;
		}
		_lastGfSection = isGfSection;
		_lastSec = curSec;
	}

	var playbackSlider:PsychUISlider;

	var mouseSnapCheckBox:PsychUICheckBox;
	var ignoreProgressCheckBox:PsychUICheckBox;
	var hitsoundPlayerStepper:PsychUINumericStepper;
	var hitsoundOpponentStepper:PsychUINumericStepper;
	var metronomeStepper:PsychUINumericStepper;

	var instVolumeStepper:PsychUINumericStepper;
	var instMuteCheckBox:PsychUICheckBox;
	var playerVolumeStepper:PsychUINumericStepper;
	var playerMuteCheckBox:PsychUICheckBox;
	var opponentVolumeStepper:PsychUINumericStepper;
	var opponentMuteCheckBox:PsychUICheckBox;
	var lilBuddiesBox:PsychUICheckBox;

	function addChartingTab()
	{
		var tab_group = mainBox.getTab('Charting').menu;
		var objX = 10;
		var objY = 10;

		var txt = new EditorText(objX, objY, 280, chartPhrase('ui.any_options_here_won_t_actually_affect_gameplay', "Any options here won't actually affect gameplay!"));
		txt.alignment = CENTER;
		tab_group.add(txt);

		objY += 25;
		playbackSlider = new PsychUISlider(20, objY, changePlaybackRate, 1, 0.1, 5.0, 180);
		playbackSlider.label = 'Playback Rate';
		preservePitchCheckBox = new PsychUICheckBox(215, objY + 19, chartPhrase('ui.keep_pitch', 'Keep Pitch'), 85, function()
		{
			if (playbackRate > AudioTempo.MAX_STABLE_TEMPO)
			{
				preservePitchCheckBox.checked = false;
				refreshPreservePitchAvailability();
				return;
			}
			chartEditorSave.data.preservePitch = preservePitchCheckBox.checked;
			setPitch();
		});
		preservePitchCheckBox.checked = chartEditorSave.data.preservePitch == true;
		refreshPreservePitchAvailability();

		objY += 60;
		mouseSnapCheckBox = new PsychUICheckBox(objX, objY, chartPhrase('ui.mouse_scroll_snap', 'Mouse Scroll Snap'), 100,
			function() chartEditorSave.data.mouseScrollSnap = mouseSnapCheckBox.checked);
		mouseSnapCheckBox.checked = chartEditorSave.data.mouseScrollSnap;

		ignoreProgressCheckBox = new PsychUICheckBox(objX + 150, objY, chartPhrase('ui.ignore_progress_warnings', 'Ignore Progress Warnings'), 100,
			function() chartEditorSave.data.ignoreProgressWarns = ignoreProgressCheckBox.checked);
		ignoreProgressCheckBox.checked = chartEditorSave.data.ignoreProgressWarns;

		objY += 50;
		hitsoundPlayerStepper = new PsychUINumericStepper(objX, objY, 0.2, 0, 0, 1, 1);
		hitsoundOpponentStepper = new PsychUINumericStepper(objX + 100, objY, 0.2, 0, 0, 1, 1);
		metronomeStepper = new PsychUINumericStepper(objX + 200, objY, 0.2, 0, 0, 1, 1);

		objY += 50;
		instVolumeStepper = new PsychUINumericStepper(objX, objY, 0.1, 0.6, 0, 1, 1);
		instVolumeStepper.onValueChange = updateAudioVolume;
		playerVolumeStepper = new PsychUINumericStepper(objX + 100, objY, 0.1, 1, 0, 1, 1);
		playerVolumeStepper.onValueChange = updateAudioVolume;
		opponentVolumeStepper = new PsychUINumericStepper(objX + 200, objY, 0.1, 1, 0, 1, 1);
		opponentVolumeStepper.onValueChange = updateAudioVolume;

		objY += 25;
		instMuteCheckBox = new PsychUICheckBox(objX, objY, chartPhrase('ui.mute', 'Mute'), 60, updateAudioVolume);
		playerMuteCheckBox = new PsychUICheckBox(objX + 100, objY, chartPhrase('ui.mute', 'Mute'), 60, updateAudioVolume);
		opponentMuteCheckBox = new PsychUICheckBox(objX + 200, objY, chartPhrase('ui.mute', 'Mute'), 60, updateAudioVolume);
		lilBuddiesBox = new PsychUICheckBox(objX, objY + 25, chartPhrase('ui.lil_buddies', "Lil' Buddies"), 100, function()
		{
			chartEditorSave.data.showLilBuddies = lilBuddiesBox.checked;
			for (buddy in [lilStage, lilBf, lilOpp])
				buddy.visible = lilBuddiesBox.checked;
		});
		lilBuddiesBox.checked = chartEditorSave.data.showLilBuddies != false;

		playbackSlider.y = txt.y + txt.height + 8;
		preservePitchCheckBox.y = playbackSlider.y + 19;
		mouseSnapCheckBox.y = Math.max(playbackSlider.y + playbackSlider.height, preservePitchCheckBox.y + preservePitchCheckBox.height) + 8;
		ignoreProgressCheckBox.y = mouseSnapCheckBox.y;
		var nextY:Float = mouseSnapCheckBox.y + Math.max(mouseSnapCheckBox.height, ignoreProgressCheckBox.height) + 8;
		function stepperRow(steppers:Array<PsychUINumericStepper>, labels:Array<String>):Void
		{
			var rowLabels:Array<EditorText> = [];
			var labelHeight:Float = 0;
			for (i in 0...steppers.length)
			{
				var label = new EditorText(steppers[i].x, nextY, 94, labels[i]);
				rowLabels.push(label);
				labelHeight = Math.max(labelHeight, label.height);
			}
			var rowHeight:Float = 0;
			for (i in 0...steppers.length)
			{
				steppers[i].y = nextY + labelHeight + 3;
				rowHeight = Math.max(rowHeight, steppers[i].height);
				tab_group.add(rowLabels[i]);
			}
			nextY += labelHeight + rowHeight + 10;
		}
		stepperRow([hitsoundPlayerStepper, hitsoundOpponentStepper, metronomeStepper],
			[chartPhrase('ui.hitsound_player', 'Hitsound (Player):'), chartPhrase('ui.hitsound_opp', 'Hitsound (Opp.):'), chartPhrase('ui.metronome', 'Metronome:')]);
		stepperRow([instVolumeStepper, playerVolumeStepper, opponentVolumeStepper],
			[chartPhrase('ui.inst_volume', 'Inst. Volume:'), chartPhrase('ui.main_vocals', 'Main Vocals:'), chartPhrase('ui.opp_vocals', 'Opp. Vocals:')]);
		instMuteCheckBox.y = playerMuteCheckBox.y = opponentMuteCheckBox.y = nextY;
		lilBuddiesBox.y = nextY + Math.max(instMuteCheckBox.height, Math.max(playerMuteCheckBox.height, opponentMuteCheckBox.height)) + 5;

		tab_group.add(playbackSlider);
		tab_group.add(preservePitchCheckBox);
		tab_group.add(mouseSnapCheckBox);
		tab_group.add(ignoreProgressCheckBox);

		tab_group.add(hitsoundPlayerStepper);
		tab_group.add(hitsoundOpponentStepper);
		tab_group.add(metronomeStepper);

		tab_group.add(instVolumeStepper);
		tab_group.add(instMuteCheckBox);
		tab_group.add(playerVolumeStepper);
		tab_group.add(playerMuteCheckBox);
		tab_group.add(opponentVolumeStepper);
		tab_group.add(opponentMuteCheckBox);
		tab_group.add(lilBuddiesBox);
	}

	function createLilBuddy(asset:String, ?hasCheer:Bool = false):FlxSprite
	{
		var buddy:FlxSprite = new FlxSprite(100, 432).loadGraphic(Paths.image(asset), true, 300, 256);
		buddy.animation.add('idle', [0, 1], 12, true);
		for (i in 0...GRID_COLUMNS_PER_PLAYER)
			buddy.animation.add(Std.string(i), [3 + (i * 3), 4 + (i * 3), 5 + (i * 3)], 12, false);
		if (hasCheer)
			buddy.animation.add('yeah', [17, 20, 23], 12, false);
		buddy.animation.play('idle');
		buddy.animation.onFinish.add(function(_:String)
		{
			var actionEnd:Float = buddy == lilBf ? lilBfActionEnd : lilOppActionEnd;
			if (actionEnd <= Conductor.songPosition)
				buddy.animation.play('idle');
		});
		buddy.scrollFactor.set();
		return buddy;
	}

	function resetLilBuddyHold(buddy:FlxSprite, isPlayer:Bool):Void
	{
		var actionEnd:Float = isPlayer ? lilBfActionEnd : lilOppActionEnd;
		if (actionEnd > -1 && Conductor.songPosition >= actionEnd)
		{
			if (isPlayer)
			{
				lilBfHoldEnd = -1;
				lilBfActionEnd = -1;
			}
			else
			{
				lilOppHoldEnd = -1;
				lilOppActionEnd = -1;
			}
			buddy.animation.play('idle');
		}
	}

	var gameOverCharDropDown:PsychUIDropDownMenu;
	var gameOverSndInputText:PsychUIInputText;
	var gameOverLoopInputText:PsychUIInputText;
	var gameOverRetryInputText:PsychUIInputText;
	var noRGBCheckBox:PsychUICheckBox;
	var noteTextureInputText:PsychUIInputText;
	var noteSplashesInputText:PsychUIInputText;

	function addDataTab()
	{
		var tab_group = mainBox.getTab('Data').menu;
		var objX = 10;
		var objY = 25;
		gameOverCharDropDown = new PsychUIDropDownMenu(objX, objY, [''], function(id:Int, character:String)
		{
			PlayState.SONG.gameOverChar = character;
			if (character.length < 1)
				Reflect.deleteField(PlayState.SONG, 'gameOverChar');
			trace('selected $character');
		});

		objY += 40;
		gameOverSndInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		gameOverSndInputText.onChange = function(old:String, cur:String)
		{
			PlayState.SONG.gameOverSound = cur;
			if (cur.trim().length < 1)
				Reflect.deleteField(PlayState.SONG, 'gameOverSound');
		}
		objY += 40;
		gameOverLoopInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		gameOverLoopInputText.onChange = function(old:String, cur:String)
		{
			PlayState.SONG.gameOverLoop = cur;
			if (cur.trim().length < 1)
				Reflect.deleteField(PlayState.SONG, 'gameOverLoop');
		}
		objY += 40;
		gameOverRetryInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		gameOverRetryInputText.onChange = function(old:String, cur:String)
		{
			PlayState.SONG.gameOverEnd = cur;
			if (cur.trim().length < 1)
				Reflect.deleteField(PlayState.SONG, 'gameOverEnd');
		}

		objY += 35;
		noRGBCheckBox = new PsychUICheckBox(objX, objY, chartPhrase('ui.disable_note_rgb', 'Disable Note RGB'), 100, updateNotesRGB);

		objY += 40;
		noteTextureInputText = new PsychUIInputText(objX, objY, 120, '');
		noteTextureInputText.unfocus = function()
		{
			var changed:Bool = false;
			if (PlayState.SONG.arrowSkin != noteTextureInputText.text)
				changed = true;
			PlayState.SONG.arrowSkin = noteTextureInputText.text.trim();
			if (PlayState.SONG.arrowSkin.trim().length < 1)
				PlayState.SONG.arrowSkin = null;

			if (changed)
			{
				var textureLoad:String = 'images/${noteTextureInputText.text}.png';
				if (Paths.fileExists(textureLoad, IMAGE) || noteTextureInputText.text.trim() == '')
				{
					for (note in notes)
					{
						if (note == null)
							continue;
						note.reloadNote(note.texture);

						if (note.width > note.height)
							note.setGraphicSize(GRID_SIZE);
						else
							note.setGraphicSize(0, GRID_SIZE);

						note.updateHitbox();
					}
					if (noteTextureInputText.text.trim().length > 0)
						showOutput(chartPhrase('messages.reloaded_notes_to_texture', 'Reloaded notes to: "{1}"', [textureLoad]));
					else
						showOutput(chartPhrase('messages.reloaded_notes_to_default_texture', 'Reloaded notes to default texture'));
				}
				else
					showOutput(chartPhrase('messages.texture_not_found', 'ERROR: "{1}" not found.', [textureLoad]), true);
			}
		};

		noteSplashesInputText = new PsychUIInputText(objX + 140, objY, 120, '');
		noteSplashesInputText.onChange = function(old:String, cur:String)
		{
			PlayState.SONG.splashSkin = cur;
			if (cur.trim().length < 1)
				PlayState.SONG.splashSkin = null;
		}

		tab_group.add(new EditorText(gameOverCharDropDown.x, gameOverCharDropDown.y - 15, 120, chartPhrase('ui.game_over_character', 'Game Over Character:')));
		tab_group.add(new EditorText(gameOverSndInputText.x, gameOverSndInputText.y - 15, 180, chartPhrase('ui.game_over_death_sound_sounds', 'Game Over Death Sound (sounds/):')));
		tab_group.add(new EditorText(gameOverLoopInputText.x, gameOverLoopInputText.y - 15, 180, chartPhrase('ui.game_over_loop_music_music', 'Game Over Loop Music (music/):')));
		tab_group.add(new EditorText(gameOverRetryInputText.x, gameOverRetryInputText.y - 15, 180, chartPhrase('ui.game_over_retry_music_music', 'Game Over Retry Music (music/):')));
		tab_group.add(gameOverSndInputText);
		tab_group.add(gameOverLoopInputText);
		tab_group.add(gameOverRetryInputText);
		tab_group.add(noRGBCheckBox);

		tab_group.add(new EditorText(noteTextureInputText.x, noteTextureInputText.y - 15, 100, chartPhrase('ui.note_texture', 'Note Texture:')));
		tab_group.add(new EditorText(noteSplashesInputText.x, noteSplashesInputText.y - 15, 120, chartPhrase('ui.note_splashes_texture', 'Note Splashes Texture:')));
		tab_group.add(noteTextureInputText);
		tab_group.add(noteSplashesInputText);

		tab_group.add(gameOverCharDropDown); // lowest priority to display properly
	}

	var eventDropDown:PsychUIDropDownMenu;
	var value1InputText:PsychUIInputText;
	var value2InputText:PsychUIInputText;
	var selectedEventText:FlxText;
	var eventDescriptionText:FlxText;

	var eventsList:Array<Array<String>>;
	var curEventSelected:Int = 0;

	function addEventsTab()
	{
		var tab_group = mainBox.getTab('Events').menu;
		var objX = 10;
		var objY = 25;

		eventDropDown = new PsychUIDropDownMenu(objX, objY, [], function(id:Int, character:String)
		{
			var eventSelected:Array<String> = eventsList[id];
			var eventName:String = eventSelected[0];
			var description:String = eventSelected[1];
			eventDescriptionText.text = eventDescription(eventName, description);
			if (selectedNotes.length > 1)
			{
				for (note in selectedNotes)
				{
					if (note == null || !note.isEvent)
						continue;

					var event:EventMetaNote = cast(note, EventMetaNote);
					event.events[event.events.length - 1][0] = eventName;
					event.updateEventText();
				}
			}
			else if (selectedNotes.length == 1 && selectedNotes[0].isEvent)
			{
				var event:EventMetaNote = cast(selectedNotes[0], EventMetaNote);
				var idx = Std.int(FlxMath.bound(curEventSelected, 0, event.events.length - 1));
				event.events[idx][0] = eventName;
				event.updateEventText();
			}
			refreshSelectedEventPanel();
		});

		function genericEventButton(func:EventMetaNote->Void)
		{
			if (selectedNotes.length == 1)
			{
				if (selectedNotes[0].isEvent)
				{
					var event:EventMetaNote = cast(selectedNotes[0], EventMetaNote);
					func(event);
					updateSelectedEventText();
				}
				else
					showOutput(chartPhrase('messages.note_selected_must_be_an_event', 'Note selected must be an Event!'), true);
			}
			else
				showOutput(chartPhrase('messages.select_one_event', 'You must select a single event to press this button.'), true);
		}

		var objX2 = 140;
		var removeButton:PsychUIButton = new PsychUIButton(objX2, objY, '-', function()
		{
			genericEventButton(function(event:EventMetaNote)
			{
				if (event.events.length > 1)
				{
					var selectedEvent = event.events[curEventSelected];
					if (selectedEvent != null)
					{
						event.events.remove(selectedEvent);
						event.updateEventText();
						curEventSelected--;
					}
					else
						showOutput(chartPhrase('messages.no_event_is_selected_when_you_deleted_it_weird', 'No event is selected when you deleted it?? Weird.'), true);
				}
				else
				{
					selectedNotes.remove(event);
					events.remove(event);
					curRenderedNotes.remove(event, true);
					addUndoAction(DELETE_NOTE, {events: [event]});
				}
			});
		}, 20);
		var addButton:PsychUIButton = new PsychUIButton(objX2 + 30, objY, '+', function()
		{
			genericEventButton(function(event:EventMetaNote)
			{
				var newEvent:Array<String> = [
					eventsList[Std.int(Math.max(eventDropDown.selectedIndex, 0))][0],
					value1InputText.text,
					value2InputText.text
				];
				event.events.push(newEvent);
				event.updateEventText();
				curEventSelected++;
			});
		}, 20);
		var leftButton:PsychUIButton = new PsychUIButton(objX2 + 80, objY, '<', function()
		{
			genericEventButton(function(event:EventMetaNote) curEventSelected = FlxMath.wrap(curEventSelected - 1, 0, event.events.length - 1));
		}, 20);
		var rightButton:PsychUIButton = new PsychUIButton(objX2 + 110, objY, '>', function()
		{
			genericEventButton(function(event:EventMetaNote) curEventSelected = FlxMath.wrap(curEventSelected + 1, 0, event.events.length - 1));
		}, 20);
		removeButton.normalStyle.bgColor = FlxColor.RED;
		removeButton.normalStyle.textColor = FlxColor.WHITE;
		addButton.normalStyle.bgColor = FlxColor.GREEN;
		addButton.normalStyle.textColor = FlxColor.WHITE;

		selectedEventText = new EditorText(150, objY + 30, 150, '');
		selectedEventText.visible = false;

		function changeEventsValue(str:String, n:Int)
		{
			if (selectedNotes.length > 1)
			{
				for (note in selectedNotes)
				{
					if (note == null || !note.isEvent)
						continue;

					var event:EventMetaNote = cast(note, EventMetaNote);
					var idx = event.events.length - 1;
					event.events[idx][n] = str;
					event.updateEventText();
				}
			}
			else if (selectedNotes.length == 1 && selectedNotes[0].isEvent)
			{
				var event:EventMetaNote = cast(selectedNotes[0], EventMetaNote);
				var idx = Std.int(FlxMath.bound(curEventSelected, 0, event.events.length - 1));
				event.events[idx][n] = str;
				event.updateEventText();
			}
			refreshSelectedEventPanel();
		}

		objY += 70;
		value1InputText = new PsychUIInputText(objX, objY, 120, '', 8);
		value1InputText.onChange = function(old:String, cur:String) changeEventsValue(cur, 1);
		value2InputText = new PsychUIInputText(objX + 150, objY, 120, '', 8);
		value2InputText.onChange = function(old:String, cur:String) changeEventsValue(cur, 2);

		objY += 40;
		eventDescriptionText = new EditorText(objX, objY, 280, eventDescription(defaultEvents[0][0], defaultEvents[0][1]));

		tab_group.add(new EditorText(eventDropDown.x, eventDropDown.y - 15, 80, chartPhrase('ui.event', 'Event:')));
		tab_group.add(new EditorText(value1InputText.x, value1InputText.y - 15, 80, chartPhrase('ui.value_1', 'Value 1:')));
		tab_group.add(new EditorText(value2InputText.x, value2InputText.y - 15, 80, chartPhrase('ui.value_2', 'Value 2:')));

		tab_group.add(removeButton);
		tab_group.add(addButton);
		tab_group.add(leftButton);
		tab_group.add(rightButton);
		tab_group.add(selectedEventText);

		tab_group.add(value1InputText);
		tab_group.add(value2InputText);
		tab_group.add(eventDescriptionText);

		tab_group.add(eventDropDown); // lowest priority to display properly
	}

	var susLengthLastVal:Float = 0; // used for multiple notes selected
	var susLengthStepper:PsychUINumericStepper;
	var strumTimeStepper:PsychUINumericStepper;
	var noteTypeDropDown:PsychUIDropDownMenu;
	var noteTypes:Array<String>;

	function noteStepCrochet(note:MetaNote):Float
	{
		if (Conductor.preciseBPM(PlayState.SONG)) return Conductor.getCrotchetAtTime(note.strumTime) / 4;
		var section = 0;
		while (section + 1 < cachedSectionTimes.length && cachedSectionTimes[section + 1] <= note.strumTime)
			section++;
		return cachedSectionCrochets[section] / 4;
	}

	function addNoteTab()
	{
		var tab_group = mainBox.getTab('Note').menu;
		var objX = 10;
		var objY = 25;

		susLengthStepper = new PsychUINumericStepper(objX, objY, Conductor.stepCrochet / 2, 0, 0, Conductor.stepCrochet * 128, 1, 80);
		susLengthStepper.onValueChange = function()
		{
			var halfStep:Float = susLengthStepper.step;
			var val:Float = Math.round(susLengthStepper.value / halfStep) * halfStep;
			susLengthStepper.value = val;
			if (susLengthLastVal != susLengthStepper.value)
			{
				if (selectedNotes.length > 1)
				{
					for (note in selectedNotes)
					{
						if (note == null || !note.exists || note.isEvent)
							continue;
						note.setSustainLength(note.sustainLength + (susLengthStepper.value - susLengthLastVal), noteStepCrochet(note), curZoom);
					}
				}
				else if (selectedNotes.length == 1 && selectedNotes[0] != null && selectedNotes[0].exists && !selectedNotes[0].isEvent)
					selectedNotes[0].setSustainLength(susLengthStepper.value, noteStepCrochet(selectedNotes[0]), curZoom);
				susLengthLastVal = susLengthStepper.value;
			}
		};

		objY += 40;
		strumTimeStepper = new PsychUINumericStepper(objX, objY, Conductor.stepCrochet, 0, MIN_STRUM_TIME, Math.POSITIVE_INFINITY, 3, 120);
		strumTimeStepper.onValueChange = function()
		{
			if (selectedNotes.length < 1)
				return;

			var firstTime:Float = selectedNotes[0].strumTime;
			for (note in selectedNotes)
			{
				if (note == null)
					continue;

				note.setStrumTime(Math.max(MIN_STRUM_TIME, strumTimeStepper.value + (note.strumTime - firstTime)));
				positionNoteYOnTime(note, curSec);

				if (note.isEvent)
				{
					cast(note, EventMetaNote).updateEventText();
				}
			}
			softReloadNotes();
		};

		objY += 40;
		noteTypeDropDown = new PsychUIDropDownMenu(objX, objY, [], function(id:Int, changeToType:String)
		{
			var newSelected:Array<MetaNote> = [];
			var typeSelected:String = noteTypes[id].trim();
			for (note in selectedNotes)
			{
				if (note == null || note.isEvent)
					continue;

				if (typeSelected != null && typeSelected.length > 0)
					note.songData[3] = typeSelected;
				else
					note.songData.remove(note.songData[3]);

				var id:Int = notes.indexOf(note);
				if (id > -1)
				{
					notes[id] = createNote(note.songData, curSec);
					actionReplaceNotes(note, notes[id]);
					newSelected.push(notes[id]);
					note.destroy();
				}
			}
			selectedNotes = newSelected;
			softReloadNotes();
		}, 150);

		tab_group.add(new EditorText(susLengthStepper.x, susLengthStepper.y - 15, 80, chartPhrase('ui.sustain_length', 'Sustain length:')));
		tab_group.add(new EditorText(strumTimeStepper.x, strumTimeStepper.y - 15, 100, chartPhrase('ui.note_hit_time_ms', 'Note Hit time (ms):')));
		tab_group.add(new EditorText(noteTypeDropDown.x, noteTypeDropDown.y - 15, 80, chartPhrase('ui.note_type', 'Note Type:')));
		tab_group.add(susLengthStepper);
		tab_group.add(strumTimeStepper);
		tab_group.add(noteTypeDropDown);
	}

	var mustHitCheckBox:PsychUICheckBox;
	var gfSectionCheckBox:PsychUICheckBox;
	var altAnimSectionCheckBox:PsychUICheckBox;

	var changeBpmCheckBox:PsychUICheckBox;
	var changeBpmStepper:PsychUINumericStepper;
	var beatsPerSecStepper:PsychUINumericStepper;

	function addSectionTab()
	{
		var affectNotes:PsychUICheckBox = null;
		var affectEvents:PsychUICheckBox = null;
		var copyLastSecStepper:PsychUINumericStepper = null;
		var tab_group = mainBox.getTab('Section').menu;
		var objX = 10;
		var objY = 10;
		function copyNotesOnSection(?secOff:Int = 0, ?showMessage:Bool = true) // Used on "Copy Section" and "Copy Last Section" buttons
		{
			var curSectionTime:Null<Float> = cachedSectionTimes[curSec - secOff];
			if (curSectionTime == null)
			{
				// showOutput(chartPhrase('messages.error_unknown_section', 'ERROR: Unknown section??'), true);
				return;
			}

			var nextSectionTime:Null<Float> = cachedSectionTimes[curSec - secOff + 1];
			if (nextSectionTime == null)
				nextSectionTime = Math.POSITIVE_INFINITY;

			var notesCopyNum:Int = 0;
			if (affectNotes.checked)
			{
				copiedNotes = [];
				for (note in notes)
				{
					if (note.strumTime >= curSectionTime && note.strumTime < nextSectionTime)
					{
						var dataCopy:Array<Dynamic> = makeNoteDataCopy(note.songData, false);
						dataCopy[0] = note.strumTime - curSectionTime;
						copiedNotes.push(dataCopy);
						notesCopyNum++;
					}
				}
			}

			var eventsCopyNum:Int = 0;
			if (affectEvents.checked)
			{
				copiedEvents = [];
				for (event in events)
				{
					if (event.strumTime >= curSectionTime && event.strumTime < nextSectionTime)
					{
						var dataCopy:Array<Dynamic> = makeNoteDataCopy(event.songData, true);
						dataCopy[0] = event.strumTime - curSectionTime;
						copiedEvents.push(dataCopy);
						eventsCopyNum++;
					}
				}
			}

			if (showMessage)
			{
				if (notesCopyNum == 0 && eventsCopyNum == 0)
				{
					showOutput(chartPhrase('messages.nothing_to_copy', 'Nothing to copy!'), true);
					return;
				}

				var str:String = '';
				if (notesCopyNum > 0)
					str += chartPhrase('messages.notes_copied', 'Notes Copied: {1}', [notesCopyNum]);
				if (eventsCopyNum > 0)
				{
					if (str.length > 0)
						str += '\n';
					str += chartPhrase('messages.events_copied', 'Events Copied: {1}', [eventsCopyNum]);
				}

				if (str.length > 0)
					showOutput(str);
			}
		}

		mustHitCheckBox = new PsychUICheckBox(objX, objY, chartPhrase('ui.must_hit_sec', 'Must Hit Sec.'), 70, function()
		{
			var sec = getCurChartSection();
			if (sec != null)
				sec.mustHitSection = mustHitCheckBox.checked;
			updateHeads(true);
		});
		gfSectionCheckBox = new PsychUICheckBox(objX + 100, objY, chartPhrase('ui.gf_section', 'GF Section'), 70, function()
		{
			var sec = getCurChartSection();
			if (sec != null)
				sec.gfSection = gfSectionCheckBox.checked;
			updateHeads(true);
		});
		altAnimSectionCheckBox = new PsychUICheckBox(objX + 200, objY, chartPhrase('ui.alt_anim', 'Alt Anim'), 70, function()
		{
			var sec = getCurChartSection();
			if (sec != null)
				sec.altAnim = altAnimSectionCheckBox.checked;
		});
		objY += 30;
		changeBpmCheckBox = new PsychUICheckBox(objX, objY, chartPhrase('ui.change_bpm', 'Change BPM'), 80, function()
		{
			var sec = getCurChartSection();
			if (sec != null)
			{
				var oldTimes:Array<Float> = cachedSectionTimes.copy();
				var oldMap = Conductor.bpmChangeMap.copy();
				sec.changeBPM = changeBpmCheckBox.checked;
				if (!Reflect.hasField(sec, 'bpm'))
					sec.bpm = changeBpmStepper.value;
				applyBPMEdit(oldTimes, oldMap);
			}
		});

		objY += 25;
		changeBpmStepper = new PsychUINumericStepper(objX, objY, 1, 0, 1, MAX_EDITOR_BPM, 3);
		changeBpmStepper.onValueChange = function()
		{
			var sec = getCurChartSection();
			if (sec != null)
			{
				var oldTimes:Array<Float> = cachedSectionTimes.copy();
				var oldMap = Conductor.bpmChangeMap.copy();
				var oldBpm:Float = sec.bpm != null ? sec.bpm : Conductor.bpm;
				sec.bpm = changeBpmStepper.value;
				sec.changeBPM = true;
				changeBpmCheckBox.checked = true;
				if (oldBpm <= HIGH_BPM_WARNING && changeBpmStepper.value > HIGH_BPM_WARNING)
					warnIfHighBPM(changeBpmStepper.value, 'section');
				applyBPMEdit(oldTimes, oldMap);
			}
		};

		beatsPerSecStepper = new PsychUINumericStepper(objX + 150, objY, 1, 4, 1, 16, 2);
		beatsPerSecStepper.onValueChange = function()
		{
			beatsPerSecStepper.value = Math.round(beatsPerSecStepper.value * 4) / 4;
			var sec = getCurChartSection();
			if (sec != null)
			{
				var oldTimes:Array<Float> = cachedSectionTimes.copy();
				sec.sectionBeats = beatsPerSecStepper.value;
				adaptNotesToNewTimes(oldTimes);
			}
		};

		objY += 40;
		#if (haxe_ver >= 5.0)
		var copyButton:PsychUIButton = new PsychUIButton(objX, objY, chartPhrase('ui.copy_section', 'Copy Section'), () -> copyNotesOnSection());
		#else
		var copyButton:PsychUIButton = new PsychUIButton(objX, objY, chartPhrase('ui.copy_section', 'Copy Section'), copyNotesOnSection.bind());
		#end
		var pasteButton:PsychUIButton = new PsychUIButton(objX + 100, objY, chartPhrase('ui.paste_section', 'Paste Section'), function()
		{
			pasteCopiedNotesToSection(affectNotes.checked, affectEvents.checked);
		});
		var clearButton:PsychUIButton = new PsychUIButton(objX + 200, objY, chartPhrase('ui.clear', 'Clear'), function()
		{
			for (note in curRenderedNotes)
			{
				if (note == null)
					continue;

				if (!note.isEvent && affectNotes.checked)
					notes.remove(note);
				if (note.isEvent && affectEvents.checked)
					events.remove(cast(note, EventMetaNote));

				selectedNotes.remove(note);
			}
			softReloadNotes(true);
		});
		clearButton.normalStyle.bgColor = FlxColor.RED;
		clearButton.normalStyle.textColor = FlxColor.WHITE;

		objY += 25;
		affectNotes = new PsychUICheckBox(objX, objY, chartPhrase('ui.notes', 'Notes'), 60);
		affectNotes.checked = true;
		affectEvents = new PsychUICheckBox(objX + 100, objY, chartPhrase('ui.events', 'Events'), 60);

		objY += 32;
		var copyLastSecButton:PsychUIButton = new PsychUIButton(objX, objY, chartPhrase('ui.copy_last_section', 'Copy Last Section'), function()
		{
			var lastCopiedNotes = copiedNotes;
			var lastCopiedEvents = copiedEvents;
			copyNotesOnSection(Std.int(copyLastSecStepper.value), false);
			pasteCopiedNotesToSection(affectNotes.checked, affectEvents.checked);
			copiedNotes = lastCopiedNotes;
			copiedEvents = lastCopiedEvents;
		});
		copyLastSecButton.resize(80, 26);
		copyLastSecStepper = new PsychUINumericStepper(objX + 110, objY + 2, 1, 1, -999, 999, 0);

		objY += 40;
		var swapSectionButton:PsychUIButton = new PsychUIButton(objX, objY, chartPhrase('ui.swap_section', 'Swap Section'), function()
		{
			var maxData:Int = GRID_COLUMNS_PER_PLAYER * GRID_PLAYERS;
			for (note in curRenderedNotes)
			{
				if (note != null && !note.isEvent)
				{
					var data:Int = note.songData[1] + GRID_COLUMNS_PER_PLAYER;
					if (data >= maxData)
						data -= maxData;
					note.changeNoteData(data);
					positionNoteXByData(note);
				}
			}
			softReloadNotes(true);
		});
		var duetSectionButton:PsychUIButton = new PsychUIButton(objX + 100, objY, chartPhrase('ui.duet_section', 'Duet Section'), function()
		{
			var side:Int = -1;
			for (note in curRenderedNotes.members)
			{
				if (note == null || note.isEvent)
					continue;

				// First figure out if there are notes on more than one player's sides to cancel operation early
				if (side > -1)
				{
					if (Math.floor(note.songData[1] / GRID_COLUMNS_PER_PLAYER) != side)
					{
						showOutput(chartPhrase('messages.select_one_side', 'You cannot press this button with notes on more than one side.'));
						return;
					}
				}
				else
					side = Math.floor(note.songData[1] / GRID_COLUMNS_PER_PLAYER);
			}

			var pushedNotes:Array<MetaNote> = [];
			for (note in curRenderedNotes.members)
			{
				if (note == null || note.isEvent)
					continue;

				for (i in 0...GRID_PLAYERS)
				{
					if (i == side)
						continue;

					var songDataCopy:Array<Dynamic> = note.songData.copy();
					songDataCopy[1] = note.noteData + i * GRID_COLUMNS_PER_PLAYER;
					var newNote = createNote(songDataCopy);
					notes.push(newNote);
					pushedNotes.push(newNote);
				}
			}
			notes.sort(PlayState.sortByTime);
			softReloadNotes(true);

			addUndoAction(ADD_NOTE, {notes: pushedNotes});
		});
		var mirrorNotesButton:PsychUIButton = new PsychUIButton(objX + 200, objY, chartPhrase('ui.mirror_notes', 'Mirror Notes'), function()
		{
			var maxData:Int = GRID_COLUMNS_PER_PLAYER * GRID_PLAYERS;
			for (note in curRenderedNotes)
			{
				if (note == null || note.isEvent)
					continue;

				var data:Int = Std.int(note.songData[1]);
				note.changeNoteData((Math.floor(data / GRID_COLUMNS_PER_PLAYER) * GRID_COLUMNS_PER_PLAYER) + GRID_COLUMNS_PER_PLAYER - note.noteData - 1);
				positionNoteXByData(note);
			}
			softReloadNotes(true);
		});

		tab_group.add(mustHitCheckBox);
		tab_group.add(gfSectionCheckBox);
		tab_group.add(altAnimSectionCheckBox);

		tab_group.add(new EditorText(beatsPerSecStepper.x, beatsPerSecStepper.y - 15, 100, chartPhrase('ui.beats_per_section', 'Beats per Section:')));
		tab_group.add(changeBpmCheckBox);
		tab_group.add(changeBpmStepper);
		tab_group.add(beatsPerSecStepper);

		tab_group.add(copyButton);
		tab_group.add(pasteButton);
		tab_group.add(clearButton);
		tab_group.add(affectNotes);
		tab_group.add(affectEvents);

		tab_group.add(copyLastSecButton);
		tab_group.add(copyLastSecStepper);

		tab_group.add(swapSectionButton);
		tab_group.add(duetSectionButton);
		tab_group.add(mirrorNotesButton);
	}

	function reloadNotesDropdowns()
	{
		// Event drop down
		if (eventDropDown != null)
		{
			eventsList = [];
			var eventFiles:Array<String> = loadFileList('custom_events/', ['.txt']);
			for (file in eventFiles)
			{
				var desc:String = Paths.getTextFromFile('custom_events/$file.txt');
				eventsList.push([file, desc]);
			}

			for (id => event in defaultEvents)
				if (!eventsList.contains(event))
					eventsList.insert(id, event);

			var displayEventsList:Array<String> = [];
			for (id => data in eventsList)
			{
				if (id > 0)
					displayEventsList[id] = '$id. ${data[0]}';
				else
					displayEventsList.push('');
			}

			var lastSelected:String = eventDropDown.selectedLabel;
			eventDropDown.list = displayEventsList;
			eventDropDown.selectedLabel = lastSelected;
		}

		// Note type drop down
		if (noteTypeDropDown != null)
		{
			var exts:Array<String> = ['.txt'];
			#if LUA_ALLOWED exts.push('.lua'); #end
			#if HSCRIPT_ALLOWED exts.push('.hx'); #end
			noteTypes = loadFileList('custom_notetypes/', exts);
			for (id => noteType in Note.defaultNoteTypes)
				if (!noteTypes.contains(noteType))
					noteTypes.insert(id, noteType);

			if (Song.chartPath != null && Song.chartPath.length > 0)
			{
				var parentFolder:String = Song.chartPath.replace('\\', '/');
				parentFolder = parentFolder.substr(0, Song.chartPath.lastIndexOf('/') + 1);
				var notetypeFile:Array<String> = CoolUtil.coolTextFile(parentFolder + 'notetypes.txt');
				if (notetypeFile.length > 0)
				{
					for (ntTyp in notetypeFile)
					{
						var name:String = ntTyp.trim();
						if (!noteTypes.contains(name))
							noteTypes.push(name);
					}
				}
			}

			var displayNoteTypes:Array<String> = noteTypes.copy();
			for (id => key in displayNoteTypes)
			{
				if (id == 0)
					continue;
				displayNoteTypes[id] = '$id. $key';
			}

			var lastSelected:String = noteTypeDropDown.selectedLabel;
			noteTypeDropDown.list = displayNoteTypes;
			noteTypeDropDown.selectedLabel = lastSelected;
		}
	}

	function pasteCopiedNotesToSection(?canCopyNotes:Bool = true, ?canCopyEvents:Bool = true,
			?showMessage:Bool = true) // Used on "Paste Section" and "Copy Last Section" buttons
	{
		var curSectionTime:Null<Float> = cachedSectionTimes[curSec];
		if (curSectionTime == null)
		{
			showOutput(chartPhrase('messages.error_unknown_section', 'ERROR: Unknown section??'), true);
			return [];
		}

		var pushedNotes:Array<MetaNote> = [];
		var nts:Array<MetaNote> = [];
		var evs:Array<EventMetaNote> = [];
		if (canCopyNotes && copiedNotes.length > 0)
		{
			for (note in copiedNotes)
			{
				if (note == null)
					continue;
				var dataCopy:Array<Dynamic> = makeNoteDataCopy(note, false);
				dataCopy[0] += curSectionTime;

				var createdNote = createNote(dataCopy, curSec);
				notes.push(createdNote);
				pushedNotes.push(createdNote);
				nts.push(createdNote);
			}
			notes.sort(PlayState.sortByTime);
		}

		if (canCopyEvents && copiedEvents.length > 0)
		{
			for (event in copiedEvents)
			{
				if (event == null)
					continue;
				var dataCopy:Array<Dynamic> = makeNoteDataCopy(event, true);
				dataCopy[0] += curSectionTime;

				var createdEvent = createEvent(dataCopy);
				events.push(createdEvent);
				pushedNotes.push(createdEvent);
				evs.push(createdEvent);
			}
			events.sort(PlayState.sortByTime);
		}
		loadSection();

		if (showMessage)
		{
			if (nts.length == 0 && evs.length == 0)
			{
				showOutput(chartPhrase('messages.nothing_to_paste', 'Nothing to paste!'), true);
				return [];
			}

			var str:String = '';
			if (nts.length > 0)
				str += chartPhrase('messages.notes_added', 'Notes Added: {1}', [nts.length]);
			if (evs.length > 0)
			{
				if (str.length > 0)
					str += '\n';
				str += chartPhrase('messages.events_added', 'Events Added: {1}', [evs.length]);
			}

			if (str.length > 0)
				showOutput(str);
		}
		addUndoAction(ADD_NOTE, {notes: nts, events: evs});
		return pushedNotes;
	}

	var songNameInputText:PsychUIInputText;
	var allowVocalsCheckBox:PsychUICheckBox;

	var bpmStepper:PsychUINumericStepper;
	var scrollSpeedStepper:PsychUINumericStepper;
	var audioOffsetStepper:PsychUINumericStepper;

	var stageDropDown:PsychUIDropDownMenu;
	var playerDropDown:PsychUIDropDownMenu;
	var opponentDropDown:PsychUIDropDownMenu;
	var girlfriendDropDown:PsychUIDropDownMenu;
	var licenseDropDown:PsychUIDropDownMenu;
	var selectedLicensesText:FlxText;
	var selectedLicenseId:String = 'no-licenses';
	var metaAuthorInputText:PsychUIInputText;
	var metaAlbumInputText:PsychUIInputText;
	var metaCardInputText:PsychUIInputText;
	var metaLinksInputText:PsychUIInputText;
	var metaPreviewStartStepper:PsychUINumericStepper;
	var metaPreviewEndStepper:PsychUINumericStepper;
	var chartSongMeta:Dynamic = null;

	function addSongTab()
	{
		var tab_group = mainBox.getTab('Song').menu;
		var objX = 10;
		var objY = 25;

		songNameInputText = new PsychUIInputText(objX, objY, 100, 'None', 8);
		songNameInputText.onChange = function(old:String, cur:String) PlayState.SONG.song = cur;

		allowVocalsCheckBox = new PsychUICheckBox(objX, objY + 20, chartPhrase('ui.allow_vocals', 'Allow Vocals'), 80, function()
		{
			PlayState.SONG.needsVoices = allowVocalsCheckBox.checked;
			loadMusic();
		});

		var reloadAudioButton:PsychUIButton = new PsychUIButton(objX + 120, objY - 5, chartPhrase('ui.reload_audio', 'Reload Audio'), function() loadMusic(true), 80);

		#if (mac || mobile)
		var reloadJsonButton:PsychUIButton = new PsychUIButton(objX + 205, objY, chartPhrase('ui.reload_json', 'Reload JSON'), function()
		{
			var cur = Paths.formatToSongPath(songNameInputText.text);
			var curdiff = Highscore.formatSong(cur, PlayState.storyDifficulty);
			var diff = false;
			var loadedChart:SwagSong = try
			{
				diff = true;
				Song.getChart(curdiff, cur);
			}
			catch (e)
			{
				diff = false;
				Song.getChart(cur, cur);
			}
			if (loadedChart == null || !Reflect.hasField(loadedChart, 'song')) // Check if chart is ACTUALLY a chart and valid
			{
				showOutput(chartPhrase('messages.invalid_psych_chart', 'Error: File loaded is not a Psych Engine/FNF 0.2.x.x chart.'), true);
				return;
			}

			var func:Void->Void = function()
			{
				loadChart(loadedChart);
				Song.chartPath = diff ? curdiff : cur;
				reloadNotesDropdowns();
				prepareReload();
				showOutput(chartPhrase('messages.opened_chart', 'Opened chart "{1}" successfully!', [diff ? curdiff : cur]));
			}

			if (!ignoreProgressCheckBox.checked)
				openSubState(new Prompt(chartPhrase('ui.warning_any_unsaved_progress_will_be_lost', 'Warning: Any unsaved progress\nwill be lost.'), func));
			else
				func();
		}, 80);
		#end

		objY += 75;
		// (x:Float = 0, y:Float = 0, step:Float = 1, defValue:Float = 0, min:Float = -999, max:Float = 999, decimals:Int = 0, ?wid:Int = 60, ?isPercent:Bool = false)
		bpmStepper = new PsychUINumericStepper(objX, objY, 1, 1, 1, MAX_EDITOR_BPM, 3);
		bpmStepper.onValueChange = function()
		{
			var oldTimes:Array<Float> = cachedSectionTimes.copy();
			var oldMap = Conductor.bpmChangeMap.copy();
			var oldBpm:Float = PlayState.SONG.bpm;
			PlayState.SONG.bpm = bpmStepper.value;
			if (oldBpm <= HIGH_BPM_WARNING && bpmStepper.value > HIGH_BPM_WARNING)
				warnIfHighBPM(bpmStepper.value, 'song');
			applyBPMEdit(oldTimes, oldMap);
		};

		scrollSpeedStepper = new PsychUINumericStepper(objX + 95, objY, 0.1, 1, 0.1, 10, 2);
		scrollSpeedStepper.onValueChange = function() PlayState.SONG.speed = scrollSpeedStepper.value;

		audioOffsetStepper = new PsychUINumericStepper(objX + 190, objY, 1, 0, -500, 500, 0);
		audioOffsetStepper.onValueChange = function()
		{
			PlayState.SONG.offset = audioOffsetStepper.value;
			Conductor.offset = audioOffsetStepper.value;
			updateWaveform();
		};

		tab_group.add(new EditorText(songNameInputText.x, songNameInputText.y - 15, 80, chartPhrase('ui.song_name', 'Song Name:')));
		tab_group.add(songNameInputText);
		tab_group.add(allowVocalsCheckBox);
		tab_group.add(reloadAudioButton);
		#if (mac || mobile)
		tab_group.add(reloadJsonButton);
		#end

		// Find characters
		var characters:Array<String> = [];
		//

		objY += 40;
		playerDropDown = new PsychUIDropDownMenu(objX, objY, [''], function(id:Int, character:String)
		{
			PlayState.SONG.player1 = character;
			updateJsonData();
			updateHeads(true);
			loadMusic();
			trace('selected $character');
		});
		stageDropDown = new PsychUIDropDownMenu(objX + 140, objY, [''], function(id:Int, stage:String)
		{
			PlayState.SONG.stage = stage;
			StageData.loadDirectory(PlayState.SONG);
			trace('selected $stage');
		});


		opponentDropDown = new PsychUIDropDownMenu(objX, objY + 40, [''], function(id:Int, character:String)
		{
			PlayState.SONG.player2 = character;
			updateJsonData();
			updateHeads(true);
			loadMusic();
			trace('selected $character');
		});

		girlfriendDropDown = new PsychUIDropDownMenu(objX, objY + 80, [''], function(id:Int, character:String)
		{
			PlayState.SONG.gfVersion = character;
			updateJsonData();
			updateHeads(true);
			trace('selected $character');
		});

		tab_group.add(new EditorText(bpmStepper.x, bpmStepper.y - 15, 50, chartPhrase('ui.bpm', 'BPM:')));
		tab_group.add(new EditorText(scrollSpeedStepper.x, scrollSpeedStepper.y - 25, 90, chartPhrase('ui.scroll_speed', 'Scroll Speed:')));
		tab_group.add(new EditorText(audioOffsetStepper.x, audioOffsetStepper.y - 25, 100, chartPhrase('ui.audio_offset_ms', 'Audio Offset (ms):')));
		tab_group.add(bpmStepper);
		tab_group.add(scrollSpeedStepper);
		tab_group.add(audioOffsetStepper);

		// dropdowns
		tab_group.add(new EditorText(stageDropDown.x, stageDropDown.y - 15, 80, chartPhrase('ui.stage', 'Stage:')));
		tab_group.add(new EditorText(playerDropDown.x, playerDropDown.y - 15, 80, chartPhrase('ui.player', 'Player:')));
		tab_group.add(new EditorText(opponentDropDown.x, opponentDropDown.y - 15, 80, chartPhrase('ui.opponent', 'Opponent:')));
		tab_group.add(new EditorText(girlfriendDropDown.x, girlfriendDropDown.y - 15, 80, chartPhrase('ui.girlfriend', 'Girlfriend:')));
		tab_group.add(stageDropDown);
		tab_group.add(girlfriendDropDown);
		tab_group.add(opponentDropDown);
		tab_group.add(playerDropDown);
	}

	function addStrumsTab()
	{
		var tab = mainBox.getTab('Strums').menu;
		var ids:Array<String> = extraStrumLineIds();
		extraLineDropDown = new PsychUIDropDownMenu(10, 30, ids.length > 0 ? ids : ['(none)'], function(index:Int, _:String)
		{
			selectedExtraLine = index;
			loadExtraStrumInputs();
		}, 150, 6);

		extraLineIdInput = new PsychUIInputText(10, 78, 140, '', 8);
		extraLineIdInput.onChange = function(_:String, value:String)
		{
			var line = selectedExtraStrumData();
			if (line != null && value.trim().length > 0) line.id = value.trim();
		};
		extraLineCharacterDropDown = new PsychUIDropDownMenu(170, 78, ['gf', 'dad', 'boyfriend', 'none'], function(_:Int, value:String)
		{
			var line = selectedExtraStrumData();
			if (line != null) line.character = value;
		}, 140);
		extraLineVisibleCheck = new PsychUICheckBox(10, 112, 'Visible', 80, function()
		{
			var line = selectedExtraStrumData();
			if (line != null) line.visible = extraLineVisibleCheck.checked;
		});

		extraLineXInput = extraLayoutInput(10, 155, 'x');
		extraLineYInput = extraLayoutInput(90, 155, 'y');
		extraLineScaleInput = extraLayoutInput(170, 155, 'scale');
		extraLineSpacingInput = extraLayoutInput(250, 155, 'spacing');

		extraAddButton = new PsychUIButton(10, 205, 'Add', function()
		{
			updateChartData();
			if (PlayState.SONG.extraStrumLines == null) PlayState.SONG.extraStrumLines = [];
			if (PlayState.SONG.extraStrumLines.length >= 3)
			{
				showOutput('StrumLines: maximum is 5 total (Opponent, Player and 3 extras).', true);
				return;
			}
			var id = 'extra${PlayState.SONG.extraStrumLines.length + 1}';
			PlayState.SONG.extraStrumLines.push({id: id, notes: [], character: 'gf', visible: true});
			FlxG.resetState();
		}, 65);
		extraRemoveButton = new PsychUIButton(80, 205, 'Remove', function()
		{
			updateChartData();
			if (PlayState.SONG.extraStrumLines != null && selectedExtraLine >= 0 && selectedExtraLine < PlayState.SONG.extraStrumLines.length)
			{
				PlayState.SONG.extraStrumLines.splice(selectedExtraLine, 1);
				FlxG.resetState();
			}
		}, 70);
		var upButton = new PsychUIButton(160, 205, 'Up', function() reorderExtraStrum(-1), 55);
		var downButton = new PsychUIButton(220, 205, 'Down', function() reorderExtraStrum(1), 65);

		tab.add(new EditorText(10, 15, 160, 'Extra StrumLine:'));
		tab.add(new EditorText(10, 63, 100, 'ID:'));
		tab.add(new EditorText(170, 63, 120, 'Character:'));
		tab.add(new EditorText(10, 140, 315, 'Layout (blank = automatic):'));
		tab.add(extraLineDropDown);
		tab.add(extraLineIdInput);
		tab.add(extraLineCharacterDropDown);
		tab.add(extraLineVisibleCheck);
		tab.add(extraLineXInput); tab.add(extraLineYInput); tab.add(extraLineScaleInput); tab.add(extraLineSpacingInput);
		tab.add(extraAddButton); tab.add(extraRemoveButton); tab.add(upButton); tab.add(downButton);
		loadExtraStrumInputs();
		updateExtraStrumButtons();
	}

	function extraLayoutInput(x:Float, y:Float, field:String):PsychUIInputText
	{
		var input = new PsychUIInputText(x, y, 70, '', 8);
		input.onChange = function(_:String, value:String)
		{
			var line = selectedExtraStrumData();
			if (line == null) return;
			var trimmed = value.trim();
			if (trimmed.length == 0) Reflect.deleteField(line, field);
			else
			{
				var number = Std.parseFloat(trimmed);
				if (!Math.isNaN(number)) Reflect.setField(line, field, number);
			}
		};
		return input;
	}

	function extraStrumLineIds():Array<String>
	{
		if (PlayState.SONG == null || PlayState.SONG.extraStrumLines == null) return [];
		return [for (line in PlayState.SONG.extraStrumLines) line == null ? '(invalid)' : line.id];
	}

	function selectedExtraStrumData():Dynamic
	{
		if (PlayState.SONG == null || PlayState.SONG.extraStrumLines == null || selectedExtraLine < 0
			|| selectedExtraLine >= PlayState.SONG.extraStrumLines.length) return null;
		return PlayState.SONG.extraStrumLines[selectedExtraLine];
	}

	function loadExtraStrumInputs():Void
	{
		var line = selectedExtraStrumData();
		if (extraLineIdInput == null) return;
		extraLineIdInput.text = line == null ? '' : line.id;
		if (extraLineCharacterDropDown != null) extraLineCharacterDropDown.selectedLabel = line == null || line.character == null ? 'gf' : line.character;
		if (extraLineVisibleCheck != null) extraLineVisibleCheck.checked = line != null && line.visible != false;
		if (extraLineXInput != null) extraLineXInput.text = line == null || !Reflect.hasField(line, 'x') ? '' : Std.string(line.x);
		if (extraLineYInput != null) extraLineYInput.text = line == null || !Reflect.hasField(line, 'y') ? '' : Std.string(line.y);
		if (extraLineScaleInput != null) extraLineScaleInput.text = line == null || !Reflect.hasField(line, 'scale') ? '' : Std.string(line.scale);
		if (extraLineSpacingInput != null) extraLineSpacingInput.text = line == null || !Reflect.hasField(line, 'spacing') ? '' : Std.string(line.spacing);
		updateExtraStrumButtons();
	}

	function updateExtraStrumButtons():Void
	{
		var count = PlayState.SONG == null || PlayState.SONG.extraStrumLines == null ? 0 : PlayState.SONG.extraStrumLines.length;
		setExtraStrumButtonState(extraAddButton, count < 3);
		// Opponent + Player always remain; Remove sleeps when only those two exist.
		setExtraStrumButtonState(extraRemoveButton, count > 0);
	}

	function setExtraStrumButtonState(button:PsychUIButton, enabled:Bool):Void
	{
		if (button == null) return;
		button.active = enabled;
		button.alpha = enabled ? 1 : 0.32;
		button.forceCheckNext = enabled;
	}

	function reorderExtraStrum(direction:Int):Void
	{
		updateChartData();
		var lines = PlayState.SONG.extraStrumLines;
		if (lines == null) return;
		var target = selectedExtraLine + direction;
		if (selectedExtraLine < 0 || selectedExtraLine >= lines.length || target < 0 || target >= lines.length) return;
		var value = lines[selectedExtraLine];
		lines[selectedExtraLine] = lines[target];
		lines[target] = value;
		selectedExtraLine = target;
		FlxG.resetState();
	}

	function addMetaTab()
	{
		var tab_group = mainBox.getTab('Meta').menu;
		var objX = 10;
		var objY = 25;

		metaAuthorInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		metaAuthorInputText.onChange = function(old:String, cur:String)
		{
			ensureSongMeta();
			setOrDeleteMetaField('songAuthor', cur);
			setOrDeleteMetaField('artist', cur);
		}

		metaAlbumInputText = new PsychUIInputText(objX + 150, objY, 120, '', 8);
		metaAlbumInputText.onChange = function(old:String, cur:String)
		{
			ensureSongMeta();
			setOrDeleteMetaField('coverAlbum', cur);
			setOrDeleteMetaField('albumId', cur);
		}

		objY += 45;
		metaCardInputText = new PsychUIInputText(objX, objY, 120, '', 8);
		metaCardInputText.onChange = function(old:String, cur:String)
		{
			ensureSongMeta();
			setOrDeleteMetaField('card', cur);
		}

		metaPreviewStartStepper = new PsychUINumericStepper(objX + 125, objY, 1, 0, 0, 9999, 2, 58);
		metaPreviewStartStepper.onValueChange = function()
		{
			ensureSongMeta();
			Reflect.setField(chartSongMeta, 'freeplayPrevStart', metaPreviewStartStepper.value);
		}

		metaPreviewEndStepper = new PsychUINumericStepper(objX + 225, objY, 1, 20, 0, 9999, 2, 58);
		metaPreviewEndStepper.onValueChange = function()
		{
			ensureSongMeta();
			Reflect.setField(chartSongMeta, 'freeplayPrevEnd', metaPreviewEndStepper.value);
		}

		objY += 45;
		metaLinksInputText = new PsychUIInputText(objX, objY, 270, '', 8);
		metaLinksInputText.onChange = function(old:String, cur:String)
		{
			ensureSongMeta();
			setMetaLinksFromText(cur);
		}

		objY += 50;
		var licenseList:Array<String> = getEditorLicenseList();
		licenseDropDown = new PsychUIDropDownMenu(objX, objY, licenseList, function(id:Int, selected:String)
		{
			selectedLicenseId = normalizeLicenseId(selected);
			if (selectedLicenseId.length == 0)
				selectedLicenseId = 'no-licenses';
		}, 154, 5);
		selectedLicenseId = licenseList.length > 0 ? licenseList[0] : 'no-licenses';
		licenseDropDown.selectedLabel = selectedLicenseId;

		var addLicenseButton:PsychUIButton = new PsychUIButton(objX + 170, objY, chartPhrase('ui.add', 'Add'), function()
		{
			addSongMetaLicense(selectedLicenseId);
		}, 52);
		var clearLicenseButton:PsychUIButton = new PsychUIButton(objX + 226, objY, chartPhrase('ui.clear', 'Clear'), function()
		{
			ensureSongMeta();
			Reflect.setField(chartSongMeta, 'licenses', ['no-licenses']);
			selectedLicenseId = 'no-licenses';
			updateSongMetaInputs();
		}, 58);
		selectedLicensesText = new EditorText(objX, objY + 28, 280, '', 11);
		selectedLicensesText.wordWrap = true;

		var rowY:Float = 8;
		function row(fields:Array<{control:FlxSprite, label:String, width:Int}>):Void
		{
			var labels:Array<EditorText> = [];
			var labelHeight:Float = 0;
			for (field in fields)
			{
				var label = new EditorText(0, rowY, field.width, field.label);
				labels.push(label);
				labelHeight = Math.max(labelHeight, label.height);
			}
			var columnX:Float = 10;
			var controlHeight:Float = 0;
			for (index in 0...fields.length)
			{
				var field = fields[index];
				labels[index].x = columnX;
				field.control.setPosition(columnX, rowY + labelHeight + 3);
				controlHeight = Math.max(controlHeight, field.control.height);
				columnX += field.width + 10;
				tab_group.add(labels[index]);
			}
			rowY += labelHeight + controlHeight + 10;
		}
		row([{control: metaAuthorInputText, label: chartPhrase('ui.song_author', 'Song Author:'), width: 150},
			{control: metaAlbumInputText, label: chartPhrase('ui.album_roll', 'Album Roll:'), width: 150}]);
		row([{control: metaCardInputText, label: chartPhrase('ui.card', 'Card:'), width: 150}]);
		row([{control: metaPreviewStartStepper, label: chartPhrase('ui.preview', 'Preview:'), width: 150},
			{control: metaPreviewEndStepper, label: chartPhrase('ui.end', 'End:'), width: 150}]);
		row([{control: metaLinksInputText, label: chartPhrase('ui.links', 'Links:'), width: 310}]);
		row([{control: licenseDropDown, label: chartPhrase('ui.music_license', 'Music License:'), width: 310}]);
		addLicenseButton.setPosition(10, rowY);
		clearLicenseButton.setPosition(72, rowY);
		selectedLicensesText.setPosition(10, rowY + Math.max(addLicenseButton.bg.height, clearLicenseButton.bg.height) + 6);
		tab_group.add(metaAuthorInputText);
		tab_group.add(metaAlbumInputText);
		tab_group.add(metaCardInputText);
		tab_group.add(metaLinksInputText);
		tab_group.add(metaPreviewStartStepper);
		tab_group.add(metaPreviewEndStepper);
		tab_group.add(addLicenseButton);
		tab_group.add(clearLicenseButton);
		tab_group.add(selectedLicensesText);
		tab_group.add(licenseDropDown);
	}

	function getEditorLicenseList():Array<String>
	{
		var list:Array<String> = ['no-licenses'];
		var folders:Array<String> = ['images/albumRoll/licenses', 'images/albumRoll/licences'];
		for (folder in folders)
		{
			for (license in loadFileList(folder, null, ['.png']))
			{
				license = normalizeLicenseId(license);
				if (license.length > 0 && !list.contains(license))
					list.push(license);
			}
		}

		var fallback:Array<String> = [
			'creative-commons',
			'cc-by',
			'cc-by-sa',
			'cc-by-nd',
			'cc-by-nc',
			'cc-by-nc-sa',
			'cc-by-nc-nd',
			'copyright',
			'royalty-free',
			'public-domain',
			'permission-required',
			'atribution-required',
			'no-comercial',
			'comercial-use',
			'no-derivatives',
			'share-alike',
			'modify-allow',
			'redistribution-allow',
			'streaming-allow',
			'public-access',
			'public-execution',
			'sync'
		];
		for (license in fallback)
			if (!list.contains(license))
				list.push(license);
		return list;
	}

	function ensureSongMeta():Dynamic
	{
		if (chartSongMeta == null)
			chartSongMeta = {};
		if (!Reflect.hasField(chartSongMeta, 'licenses'))
			Reflect.setField(chartSongMeta, 'licenses', ['no-licenses']);
		return chartSongMeta;
	}

	function loadSongMetaForEditor():Void
	{
		chartSongMeta = {};
		var songKey:String = Paths.formatToSongPath(PlayState.SONG != null ? PlayState.SONG.song : '');
		if (songKey.length == 0)
		{
			ensureSongMeta();
			return;
		}

		var rawMeta:String = null;
		#if MODS_ALLOWED
		var metaPath:String = getSongMetaSavePath();
		if (metaPath != null && FileSystem.exists(metaPath))
			rawMeta = File.getContent(metaPath);
		#end
		if (rawMeta == null || rawMeta.length == 0)
			rawMeta = AssetLoader.loadText(Paths.json('$songKey/song_meta'));
		rawMeta = backend.SongMetaTools.cleanJsonText(rawMeta);

		if (rawMeta != null && rawMeta.length > 0)
		{
			try
				chartSongMeta = Json.parse(rawMeta)
			catch (e:Dynamic)
				trace('[Chart Editor] Invalid song_meta.json for $songKey: $e');
		}

		ensureSongMeta();
	}

	function updateSongMetaInputs():Void
	{
		ensureSongMeta();
		if (metaAuthorInputText != null)
			metaAuthorInputText.text = metaString(firstSongMetaValue(['songAuthor', 'songAutor', 'author', 'artist', 'composer', 'musicArtist']));
		if (metaAlbumInputText != null)
			metaAlbumInputText.text = metaString(firstSongMetaValue(['coverAlbum', 'albumId', 'cover', 'coverImage', 'albumCover']));
		if (metaCardInputText != null)
			metaCardInputText.text = metaString(firstSongMetaValue(['card', 'cardImage', 'cardKey', 'infoCard']));
		if (metaLinksInputText != null)
			metaLinksInputText.text = metaLinksToText(firstSongMetaValue(['links', 'artistLinks', 'platformLinks', 'socials']));
		if (metaPreviewStartStepper != null)
			metaPreviewStartStepper.value = metaFloat(firstSongMetaValue(['freeplayPrevStart', 'previewStart', 'songPreviewStart']), 0);
		if (metaPreviewEndStepper != null)
			metaPreviewEndStepper.value = metaFloat(firstSongMetaValue(['freeplayPrevEnd', 'previewEnd', 'songPreviewEnd']), 20);

		if (selectedLicensesText == null)
			return;

		var licenses:Array<String> = getSongMetaLicenses();
		selectedLicensesText.text = chartPhrase('meta.selected_licenses', 'Selected: {1}', [licenses.join(', ')]);
		if (licenseDropDown != null)
		{
			selectedLicenseId = licenses.length > 0 ? licenses[licenses.length - 1] : 'no-licenses';
			licenseDropDown.selectedLabel = licenses.length > 0 ? licenses[licenses.length - 1] : 'no-licenses';
		}
	}

	function setOrDeleteMetaField(field:String, value:String):Void
	{
		var text:String = value != null ? value.trim() : '';
		if (text.length > 0)
			Reflect.setField(chartSongMeta, field, text);
		else
			Reflect.deleteField(chartSongMeta, field);
	}

	function firstSongMetaValue(names:Array<String>):Dynamic
	{
		if (chartSongMeta == null || names == null)
			return null;
		for (name in names)
		{
			if (Reflect.hasField(chartSongMeta, name))
				return Reflect.field(chartSongMeta, name);
		}
		return null;
	}

	function metaString(value:Dynamic):String
	{
		if (value == null)
			return '';
		var text:String = Std.string(value).trim();
		return text.length > 0 ? text : '';
	}

	function metaFloat(value:Dynamic, fallback:Float):Float
	{
		if (value == null)
			return fallback;
		var parsed:Float = Std.parseFloat(Std.string(value));
		return Math.isNaN(parsed) ? fallback : parsed;
	}

	function setMetaLinksFromText(value:String):Void
	{
		var text:String = value != null ? value.trim() : '';
		if (text.length == 0)
		{
			Reflect.deleteField(chartSongMeta, 'links');
			return;
		}

		var links:Dynamic = {};
		for (entry in text.split(','))
		{
			var clean:String = entry.trim();
			if (clean.length == 0)
				continue;

			var splitAt:Int = clean.indexOf('=');
			if (splitAt < 0 && clean.indexOf('://') < 0)
				splitAt = clean.indexOf(':');
			if (splitAt <= 0)
				continue;

			var platform:String = normalizeMetaLinkPlatform(clean.substr(0, splitAt));
			var link:String = clean.substr(splitAt + 1).trim();
			if (platform.length > 0 && link.length > 0)
				Reflect.setField(links, platform, link);
		}

		Reflect.setField(chartSongMeta, 'links', links);
	}

	function metaLinksToText(value:Dynamic):String
	{
		if (value == null)
			return '';
		if (!Reflect.isObject(value) || Std.isOfType(value, String))
			return metaString(value);

		var parts:Array<String> = [];
		var platforms:Array<String> = ['youtube', 'youtube-music', 'instagram', 'x', 'newgrounds', 'facebook'];
		for (platform in platforms)
		{
			var link:Dynamic = firstMetaLinkValue(value, platform);
			var text:String = metaString(link);
			if (text.length > 0)
				parts.push('$platform=$text');
		}
		return parts.join(', ');
	}

	function firstMetaLinkValue(links:Dynamic, platform:String):Dynamic
	{
		var aliases:Array<String> = switch (platform)
		{
			case 'youtube': ['youtube', 'yt'];
			case 'youtube-music': ['youtubeMusic', 'youtube-music', 'ytMusic', 'yt-music'];
			case 'instagram': ['instagram', 'ig'];
			case 'x': ['x', 'twitter'];
			case 'newgrounds': ['newgrounds', 'ng'];
			case 'facebook': ['facebook', 'fb'];
			default: [platform];
		}

		for (alias in aliases)
		{
			if (Reflect.hasField(links, alias))
				return Reflect.field(links, alias);
		}
		return null;
	}

	function normalizeMetaLinkPlatform(value:String):String
	{
		var id:String = normalizeLicenseId(value);
		return switch (id)
		{
			case 'yt': 'youtube';
			case 'yt-music', 'youtubemusic': 'youtube-music';
			case 'ig': 'instagram';
			case 'twitter': 'x';
			case 'ng': 'newgrounds';
			case 'fb': 'facebook';
			default: id;
		}
	}

	function getSongMetaLicenses():Array<String>
	{
		ensureSongMeta();
		var output:Array<String> = [];
		var raw:Dynamic = Reflect.field(chartSongMeta, 'licenses');
		if (raw == null)
			raw = Reflect.field(chartSongMeta, 'licences');

		if (Std.isOfType(raw, Array))
		{
			for (item in (raw : Array<Dynamic>))
				pushSongMetaLicense(output, item);
		}
		else if (raw != null)
		{
			for (part in Std.string(raw).split(','))
				pushSongMetaLicense(output, part);
		}

		if (output.length == 0)
			output.push('no-licenses');
		Reflect.setField(chartSongMeta, 'licenses', output);
		Reflect.deleteField(chartSongMeta, 'licences');
		return output;
	}

	function addSongMetaLicense(value:String):Void
	{
		ensureSongMeta();
		var licenses:Array<String> = getSongMetaLicenses();
		var normalized:String = normalizeLicenseId(value);
		if (normalized.length == 0)
			return;

		if (normalized == 'no-licenses')
			licenses = ['no-licenses'];
		else
		{
			while (licenses.remove('no-licenses'))
			{
			}
			if (!licenses.contains(normalized))
				licenses.push(normalized);
		}
		Reflect.setField(chartSongMeta, 'licenses', licenses);
		updateSongMetaInputs();
	}

	function pushSongMetaLicense(output:Array<String>, value:Dynamic):Void
	{
		var normalized:String = normalizeLicenseId(value);
		if (normalized.length > 0 && !output.contains(normalized))
			output.push(normalized);
	}

	function normalizeLicenseId(value:Dynamic):String
	{
		if (value == null)
			return '';
		var text:String = Std.string(value).trim();
		if (text.length == 0)
			return '';
		text = StringTools.replace(text, '\\', '/');
		if (text.indexOf('/') >= 0)
			text = text.substring(text.lastIndexOf('/') + 1);
		if (text.endsWith('.png'))
			text = text.substr(0, text.length - 4);
		text = Paths.formatToSongPath(text);
		text = StringTools.replace(text, '_', '-');
		return text == 'cc' ? 'creative-commons' : text;
	}

	function getSongMetaSavePath():String
	{
		#if MODS_ALLOWED
		if (Song.chartPath == null || Song.chartPath.length == 0)
			return null;
		var normalizedPath:String = Song.chartPath.replace('\\', '/');
		var slash:Int = normalizedPath.lastIndexOf('/');
		if (slash < 0)
			return null;
		return normalizedPath.substr(0, slash + 1) + 'song_meta.json';
		#else
		return null;
		#end
	}

	function saveSongMetaForEditor():Void
	{
		ensureSongMeta();
		getSongMetaLicenses();

		var data:String = PsychJsonPrinter.print(chartSongMeta);
		#if mobile
		StorageUtil.saveContent('song_meta.json', data);
		#elseif MODS_ALLOWED
		var metaPath:String = getSongMetaSavePath();
		if (metaPath != null)
			saveTextNoBom(metaPath, data);
		#end
	}

	function saveTextNoBom(path:String, data:String):Void
	{
		File.saveBytes(path, Bytes.ofString(data));
	}

	function addFileTab()
	{
		var tab = upperBox.getTab('File');
		var tab_group = tab.menu;
		var btnX = tab.x - upperBox.x;
		var btnY = 1;
		var btnWid = Std.int(tab.width);

		#if !mobile
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.new', '  New'), function()
		{
			var func:Void->Void = function()
			{
				openNewChart();
				reloadNotesDropdowns();
				prepareReload();
			}

			if (!ignoreProgressCheckBox.checked)
				openSubState(new Prompt(chartPhrase('ui.are_you_sure_you_want_to_start_over', 'Are you sure you want to start over?'), func));
			else
				func();
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		#end
		#if (!mobile || android)
		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.open_chart', '  Open Chart...'), function()
		{
			if (!fileDialog.completed)
				return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			openEditorDocument(function()
			{
				try
				{
					var filePath:String = fileDialog.path.replace('\\', '/');
					var loadedChart:SwagSong = Song.parseJSON(fileDialog.data, filePath.substr(filePath.lastIndexOf('/')));
					if (loadedChart == null || !Reflect.hasField(loadedChart, 'song')) // Check if chart is ACTUALLY a chart and valid
					{
						showOutput(chartPhrase('messages.invalid_psych_chart', 'Error: File loaded is not a Psych Engine/FNF 0.2.x.x chart.'), true);
						return;
					}

					var func:Void->Void = function()
					{
						loadChart(loadedChart);
						#if android
						chartSaveUri = fileDialog.path;
						Song.chartPath = null;
						#else
						Song.chartPath = fileDialog.path;
						#end
						reloadNotesDropdowns();
						prepareReload();
						showOutput(chartPhrase('messages.opened_chart', 'Opened chart "{1}" successfully!', [fileDialog.path]));
					}

					if (!ignoreProgressCheckBox.checked)
						openSubState(new Prompt(chartPhrase('ui.warning_any_unsaved_progress_will_be_lost', 'Warning: Any unsaved progress\nwill be lost.'), func));
					else
						func();
				}
				catch (e:Exception)
				{
					showOutput(chartPhrase('messages.error_details', 'Error: {1}', [e.message]), true);
					trace(e.stack);
				}
			});
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		#end
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.open_autosave', '  Open Autosave...'), function()
		{
			if (!fileDialog.completed)
				return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			if (!FileSystem.exists('backups/'))
			{
				showOutput(chartPhrase('messages.the_backups_folder_does_not_exist', 'The "backups" folder does not exist.'), true);
				return;
			}

			var fileList:Array<String> = Paths.readDirectory('backups/').filter((file:String) -> file.endsWith('.$BACKUP_EXT'));
			if (fileList.length < 1)
			{
				showOutput(chartPhrase('messages.no_autosave_files_found', 'No autosave files found.'), true);
				return;
			}

			fileList.sort((a:String, b:String) -> (a.toUpperCase() < b.toUpperCase()) ? 1 : -1); // Sort alphabetically descending
			var maxItems:Int = Std.int(Math.min(5, fileList.length));
			var radioGrp:PsychUIRadioGroup = new PsychUIRadioGroup(0, 0, fileList, 25, maxItems, false, 240);
			radioGrp.checked = 0;

			var hei:Float = radioGrp.height + 160;
			openSubState(new BasePrompt(420, hei, chartPhrase('ui.choose_an_autosave', 'Choose an Autosave'), function(state:BasePrompt)
			{
				upperBox.isMinimized = true;
				upperBox.bg.visible = false;

				var btn:PsychUIButton = new PsychUIButton(state.bg.x + state.bg.width - 40, state.bg.y, 'X', state.close, 40);
				btn.cameras = state.cameras;
				state.add(btn);

				radioGrp.screenCenter(X);
				radioGrp.y = state.bg.y + 80;
				radioGrp.cameras = state.cameras;
				state.add(radioGrp);

				var btn:PsychUIButton = new PsychUIButton(0, radioGrp.y + radioGrp.height + 20, chartPhrase('ui.load', 'Load'), function()
				{
					var autosaveName:String = fileList[radioGrp.checked];
					var path:String = 'backups/$autosaveName';
					state.close();

					if (FileSystem.exists(path))
					{
						try
						{
							var loadedChart:SwagSong = Song.parseJSON(File.getContent(path), autosaveName, null);
							if (loadedChart == null || !Reflect.hasField(loadedChart, '__original_path'))
							{
								showOutput(chartPhrase('messages.invalid_autosave', 'Error: File loaded is not a valid Psych Engine autosave.'), true);
								return;
							}

							var originalPath:String = Reflect.field(loadedChart, '__original_path');
							Reflect.deleteField(loadedChart, '__original_path');

							var func:Void->Void = function()
							{
								Song.chartPath = FileSystem.exists(originalPath) ? originalPath : null;
								loadChart(loadedChart);
								reloadNotesDropdowns();
								prepareReload();

								showOutput(chartPhrase('messages.opened_autosave', 'Opened autosave "{1}" successfully!', [autosaveName]));
							}

							if (!ignoreProgressCheckBox.checked)
								openSubState(new Prompt(chartPhrase('ui.warning_any_unsaved_progress_will_be_lost', 'Warning: Any unsaved progress\nwill be lost.'), func));
							else
								func();
						}
						catch (e:Exception)
						{
							showOutput(chartPhrase('messages.error_loading_autosave', 'Error on loading autosave: {1}', [e.message]), true);
						}
					}
					else
						showOutput(chartPhrase('messages.autosave_missing', 'Error! Autosave file selected could not be found, huh??'), true);
				});
				btn.cameras = state.cameras;
				btn.screenCenter(X);
				state.add(btn);
			}));
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		#if (!mobile || android)
		if (SHOW_EVENT_COLUMN)
		{
			btnY += 20;
			var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.open_events', '  Open Events...'), function()
			{
				if (!fileDialog.completed)
					return;
				upperBox.isMinimized = true;
				upperBox.bg.visible = false;

				openEditorDocument(function()
				{
					try
					{
						var filePath:String = fileDialog.path.replace('\\', '/');
						var eventsFile:SwagSong = Song.parseJSON(fileDialog.data, filePath.substr(filePath.lastIndexOf('/')));
						if (eventsFile == null || Reflect.hasField(eventsFile, 'scrollSpeed') || eventsFile.events == null)
						{
							showOutput(chartPhrase('messages.invalid_chart_events', 'Error: File loaded is not a Psych Engine chart/events file.'), true);
							return;
						}

						var loadedEvents:Array<Dynamic> = eventsFile.events;
						if (loadedEvents.length < 1)
						{
							showOutput(chartPhrase('messages.events_file_loaded_is_empty', 'Events file loaded is empty.'), true);
							return;
						}

						openSubState(new BasePrompt(chartPhrase('ui.events_found_choose_an_action', 'Events Found! Choose an action.'), function(state:BasePrompt)
						{
							var btnY = 390;
							var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.replace_all', 'Replace All'), function()
							{
								for (event in events)
								{
									if (event != null)
									{
										event.destroy();
										selectedNotes.remove(event);
									}
								}
								undoActions = [];
								events = [];

								for (event in loadedEvents)
									events.push(createEvent(event));

								softReloadNotes();
								state.close();
								showOutput(chartPhrase('messages.events_loaded_successfully', 'Events loaded successfully!'));
							});
							btn.normalStyle.bgColor = FlxColor.RED;
							btn.normalStyle.textColor = FlxColor.WHITE;
							btn.screenCenter(X);
							btn.x -= 125;
							btn.cameras = state.cameras;
							state.add(btn);

							var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.add', 'Add'), function()
							{
								for (event in loadedEvents)
									events.push(createEvent(event));

								softReloadNotes();
								state.close();
								showOutput(chartPhrase('messages.events_added_successfully', 'Events added successfully!'));
							});
							btn.screenCenter(X);
							btn.cameras = state.cameras;
							state.add(btn);

							var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.cancel', 'Cancel'), state.close);
							btn.screenCenter(X);
							btn.x += 125;
							btn.cameras = state.cameras;
							state.add(btn);
						}));
					}
					catch (e:Exception)
					{
						showOutput(chartPhrase('messages.error_details', 'Error: {1}', [e.message]), true);
						trace(e.stack);
					}
				});
			}, btnWid);
			btn.text.alignment = LEFT;
			tab_group.add(btn);
		}
		#end

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.save', '  Save'), function()
		{
			if (!fileDialog.completed)
				return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			saveChart();
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		#if (!mobile || android)
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.save_as', '  Save as...'), function()
		{
			if (!fileDialog.completed)
				return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			saveChart(false);
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
		#end

		if (SHOW_EVENT_COLUMN)
		{
			btnY += 20;
			var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.save_events', '  Save Events...'), function()
			{
				if (!fileDialog.completed)
					return;
				upperBox.isMinimized = true;

				updateChartData();
				#if android
				beginAndroidDocumentSave('events.json', PsychJsonPrinter.print({events: PlayState.SONG.events, format: 'psych_v1'}, ['events']), 'events');
				#elseif mobile
				StorageUtil.saveContent('events.json', PsychJsonPrinter.print({events: PlayState.SONG.events, format: 'psych_v1'}, ['events']));
				#else
				fileDialog.save('events.json', PsychJsonPrinter.print({events: PlayState.SONG.events, format: 'psych_v1'}, ['events']),
					function() showOutput(chartPhrase('messages.events_saved_to', 'Events saved successfully to: {1}', [fileDialog.path])), null,
					function() showOutput(chartPhrase('messages.error_on_saving_events', 'Error on saving events!'), true));
				#end
			}, btnWid);
			btn.text.alignment = LEFT;
			tab_group.add(btn);
		}

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.reload_chart', '  Reload Chart'), function()
		{
			var func:Void->Void = function()
			{
				#if android
				if (chartSaveUri != null)
				{
					var uri = chartSaveUri;
					var contents:String = lime.system.JNI.createStaticMethod('com/leninasto/plusengine/ChartSaveActivity', 'read',
						'(Ljava/lang/String;)Ljava/lang/String;')(uri);
					var chart = contents != null ? Song.parseJSON(contents) : null;
					if (chart == null || !Reflect.hasField(chart, 'song')) {
						showOutput('Could not reload the selected chart.', true);
						return;
					}
					loadChart(chart);
					chartSaveUri = uri;
					reloadNotesDropdowns();
					prepareReload();
					showOutput(chartPhrase('messages.chart_reloaded_successfully', 'Chart reloaded successfully!'));
					return;
				}
				#end
				if (Song.chartPath == null)
				{
					showOutput(chartPhrase('messages.you_must_save_load_a_chart_first_to_reload_it', 'You must save/load a Chart first to Reload it!'), true);
					return;
				}

				if (FileSystem.exists(Song.chartPath))
				{
					try
					{
						var reloadedChart:SwagSong = Song.parseJSON(File.getContent(Song.chartPath));
						loadChart(reloadedChart);
						reloadNotesDropdowns();
						prepareReload();
						showOutput(chartPhrase('messages.chart_reloaded_successfully', 'Chart reloaded successfully!'));
					}
					catch (e:Exception)
					{
						showOutput(chartPhrase('messages.error_details', 'Error: {1}', [e.message]), true);
						trace(e.stack);
					}
				}
				else
					showOutput(chartPhrase('messages.you_must_save_load_a_chart_first_to_reload_it', 'You must save/load a Chart first to Reload it!'), true);
			}

			if (!ignoreProgressCheckBox.checked)
				openSubState(new Prompt(chartPhrase('ui.warning_any_unsaved_progress_will_be_lost_2', 'Warning: Any unsaved progress will be lost'), func));
			else
				func();
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
		#if !mobile
		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.save_v_slice', '  Save (V-Slice)...'), function()
		{
			if (!fileDialog.completed)
				return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			fileDialog.openDirectory('Save V-Slice Chart/Metadata JSONs', function()
			{
				try
				{
					var path:String = fileDialog.path.replace('\\', '/');

					var chartName:String = Paths.formatToSongPath(PlayState.SONG.song) + '.json';
					chartName = chartName.substring(chartName.lastIndexOf('/') + 1, chartName.lastIndexOf('.'));

					var chartFile:String = '$path/$chartName-chart.json';
					var metadataFile:String = '$path/$chartName-metadata.json';

					updateChartData();
					var pack:VSlicePackage = VSlice.export(PlayState.SONG);

					ClientPrefs.toggleVolumeKeys(false);
					openSubState(new BasePrompt(chartPhrase('ui.metadata', 'Metadata'), function(state:BasePrompt)
					{
						var btnX = 640;
						var btnY = 400;
						var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.save_2', 'Save'), function()
						{
							overwriteSavedSomething = false;
							overwriteCheck(chartFile, '$chartName-chart.json', PsychJsonPrinter.print(pack.chart, ['events', 'notes', 'scrollSpeed']),
								function()
								{
									overwriteCheck(metadataFile, '$chartName-metadata.json',
										PsychJsonPrinter.print(pack.metadata, ['characters', 'difficulties', 'timeChanges']), function()
									{
										if (overwriteSavedSomething)
											showOutput(chartPhrase('messages.files_saved_to', 'Files saved successfully to: {1}!', [path]));
									});
								});
							state.close();
						});
						btn.normalStyle.bgColor = FlxColor.GREEN;
						btn.normalStyle.textColor = FlxColor.WHITE;
						btn.cameras = state.cameras;
						state.add(btn);

						var btn:PsychUIButton = new PsychUIButton(btnX + 100, btnY, chartPhrase('ui.cancel', 'Cancel'), state.close);
						btn.cameras = state.cameras;
						state.add(btn);

						var textX = FlxG.width / 2 - 155;
						var textY = 360;
						var artistInput:PsychUIInputText = new PsychUIInputText(textX, textY, 120, pack.metadata.artist, 8);
						artistInput.cameras = state.cameras;
						artistInput.onChange = function(old:String, cur:String) pack.metadata.artist = cur;

						var charterInput:PsychUIInputText = new PsychUIInputText(textX + 190, textY, 120, pack.metadata.charter, 8);
						charterInput.cameras = state.cameras;
						charterInput.onChange = function(old:String, cur:String) pack.metadata.charter = cur;

						var artistTxt:FlxText = new EditorText(artistInput.x, artistInput.y - 15, 100, chartPhrase('ui.artist_composer', 'Artist/Composer:'));
						artistTxt.cameras = state.cameras;
						var charterTxt:FlxText = new EditorText(charterInput.x, charterInput.y - 15, 100, chartPhrase('ui.charter', 'Charter:'));
						charterTxt.cameras = state.cameras;
						state.add(artistTxt);
						state.add(charterTxt);
						state.add(artistInput);
						state.add(charterInput);
					}));

				}
				catch (e:Exception)
				{
					showOutput(chartPhrase('messages.error_details', 'Error: {1}', [e.message]), true);
					trace(e.stack);
				}
			});
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.psych_to_v_slice', '  Psych to V-Slice...'), function()
		{
			if (!fileDialog.completed)
				return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			fileDialog.open('song.json', 'Open a Psych Engine Chart JSON', function()
			{
				var filePath:String = fileDialog.path.replace('\\', '/');
				var loadedChart:SwagSong = Song.parseJSON(fileDialog.data, filePath.substr(filePath.lastIndexOf('/')));
				if (loadedChart == null || !Reflect.hasField(loadedChart, 'song')) // Check if chart is ACTUALLY a chart and valid
				{
					showOutput(chartPhrase('messages.invalid_legacy_chart', 'Error: File loaded is not a Psych Engine 0.x.x/FNF 0.2.x.x chart.'), true);
					return;
				}

				var pack:VSlicePackage = VSlice.export(loadedChart);
				if (pack.chart == null || pack.metadata == null)
				{
					showOutput(chartPhrase('messages.error_chart_loaded_is_invalid', 'Error: Chart loaded is invalid.'), true);
					return;
				}

				ClientPrefs.toggleVolumeKeys(false);
				openSubState(new BasePrompt(chartPhrase('ui.metadata', 'Metadata'), function(state:BasePrompt)
				{
					var songName:String = Paths.formatToSongPath(pack.metadata.songName);
					var parentFolder:String = filePath.substring(0, filePath.lastIndexOf('/') + 1);
					var artistInput, charterInput, difficultiesInput:PsychUIInputText = null;

					var btnX = 640;
					var btnY = 400;
					var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.save_3', 'Save'), function()
					{
						try
						{
							var diffs:Array<String> = pack.metadata.playData.difficulties;
							if (diffs != null && diffs.length > 0)
							{
								var diffsFound:Array<String> = [];
								var defaultDiff:String = Paths.formatToSongPath(Difficulty.getDefault());
								for (diff in diffs)
								{
									var diffPostfix:String = (diff != defaultDiff) ? '-$diff' : '';
									var chartToFind:String = parentFolder + songName + diffPostfix + '.json';
									if (FileSystem.exists(chartToFind))
									{
										var diffChart:SwagSong = Song.parseJSON(File.getContent(chartToFind), songName + diffPostfix);
										if (diffChart != null)
										{
											var subpack:VSlicePackage = VSlice.export(diffChart);
											var diffSpeed:Null<Float> = subpack.chart.scrollSpeed.get(diff);
											var diffNotes:Array<VSliceNote> = subpack.chart.notes.get(diff);
											if (diffSpeed != null && diffNotes != null)
											{
												pack.chart.scrollSpeed.set(diff, diffSpeed);
												pack.chart.notes.set(diff, diffNotes);
											}
										}
									}
									else
										trace('File not found: $chartToFind');
								}

								var chartToFind:String = parentFolder + 'events.json';
								if (FileSystem.exists(chartToFind))
								{
									var eventsChart:SwagSong = Song.parseJSON(File.getContent(chartToFind), 'events');
									if (eventsChart != null)
									{
										var subpack:VSlicePackage = VSlice.export(eventsChart);
										if (subpack.chart.events != null && subpack.chart.events.length > 0)
										{
											for (event in subpack.chart.events)
											{
												if (event == null)
													continue;
												pack.chart.events.push(event);
											}
										}
										@:privateAccess pack.chart.events.sort(VSlice.sortByTime);
									}
								}

								fileDialog.openDirectory('Save V-Slice Chart/Metadata JSONs', function()
								{
									overwriteSavedSomething = false;
									var path:String = fileDialog.path.replace('\\', '/');
									if (path.endsWith('/'))
										path = path.substr(0, path.length - 1);
									overwriteCheck('$path/$songName-chart.json', '$songName-chart.json',
										PsychJsonPrinter.print(pack.chart, ['events', 'notes', 'scrollSpeed']), function()
									{
										overwriteCheck('$path/$songName-metadata.json', '$songName-metadata.json',
											PsychJsonPrinter.print(pack.metadata, ['characters', 'difficulties', 'timeChanges']), function()
										{
											if (overwriteSavedSomething)
												showOutput(chartPhrase('messages.files_saved_to', 'Files saved successfully to: {1}!', [path]));
										});
									});
								});
							}
							else
								showOutput(chartPhrase('messages.error_you_need_atleast_one_difficulty_to_export', 'Error: You need atleast one difficulty to export.'), true);
						}
						catch (e:Exception)
						{
							showOutput(chartPhrase('messages.error_details', 'Error: {1}', [e.message]), true);
							trace(e.stack);
						}
						state.close();
					});
					btn.normalStyle.bgColor = FlxColor.GREEN;
					btn.normalStyle.textColor = FlxColor.WHITE;
					btn.cameras = state.cameras;
					state.add(btn);

					var btn:PsychUIButton = new PsychUIButton(btnX + 100, btnY, chartPhrase('ui.cancel', 'Cancel'), state.close);
					btn.cameras = state.cameras;
					state.add(btn);

					var textX = FlxG.width / 2 - 180;
					var textY = 360;
					artistInput = new PsychUIInputText(textX, textY, 120, pack.metadata.artist, 8);
					artistInput.cameras = state.cameras;
					artistInput.onChange = function(old:String, cur:String) pack.metadata.artist = cur;

					charterInput = new PsychUIInputText(textX + 150, textY, 120, pack.metadata.charter, 8);
					charterInput.cameras = state.cameras;
					charterInput.onChange = function(old:String, cur:String) pack.metadata.charter = cur;

					var diffs:Array<String> = pack.metadata.playData.difficulties;
					if (diffs == null || diffs.length < 0)
						pack.metadata.playData.difficulties = diffs = ['easy', 'normal', 'hard'];
					difficultiesInput = new PsychUIInputText(textX, textY + 42, 160, diffs.join(', '), 8);
					difficultiesInput.cameras = state.cameras;
					difficultiesInput.forceCase = LOWER_CASE;
					difficultiesInput.onChange = function(old:String, cur:String)
					{
						pack.metadata.playData.difficulties = cur.split(',');

						var diffs:Array<String> = pack.metadata.playData.difficulties;
						for (num => diff in diffs)
							diffs[num] = Paths.formatToSongPath(diff);

						while (diffs.contains('')) // Clear invalids cuz people might be stupid
							diffs.remove('');
					}

					var artistTxt:FlxText = new EditorText(artistInput.x, artistInput.y - 15, 100, chartPhrase('ui.artist_composer', 'Artist/Composer:'));
					artistTxt.cameras = state.cameras;
					var charterTxt:FlxText = new EditorText(charterInput.x, charterInput.y - 15, 100, chartPhrase('ui.charter', 'Charter:'));
					charterTxt.cameras = state.cameras;
					var difficultiesTxt:FlxText = new EditorText(difficultiesInput.x, difficultiesInput.y - 15, 100, chartPhrase('ui.difficulties', 'Difficulties:'));
					difficultiesTxt.cameras = state.cameras;
					state.add(artistTxt);
					state.add(charterTxt);
					state.add(difficultiesTxt);
					state.add(artistInput);
					state.add(charterInput);
					state.add(difficultiesInput);
				}));
			});
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.v_slice_to_psych', '  V-Slice to Psych...'), function()
		{
			if (!fileDialog.completed)
				return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			fileDialog.open('chart.json', 'Open a V-Slice Chart file', function()
			{
				var chart:VSliceChart = cast Json.parse(fileDialog.data);
				if (chart == null || chart.version == null || chart.notes == null || chart.scrollSpeed == null)
				{
					showOutput(chartPhrase('messages.invalid_vslice_chart', 'Error: File loaded is not a valid FNF V-Slice chart.'), true);
					return;
				}

				fileDialog.open('metadata.json', 'Open a V-Slice Metadata file', function()
				{
					var metadata:VSliceMetadata = cast Json.parse(fileDialog.data);
					if (metadata == null
						|| metadata.version == null
						|| metadata.playData == null
						|| metadata.songName == null
						|| metadata.playData.difficulties == null
						|| metadata.timeChanges == null
						|| metadata.timeChanges.length < 1)
					{
						showOutput(chartPhrase('messages.invalid_vslice_metadata', 'Error: File loaded is not a valid FNF V-Slice metadata.'), true);
						return;
					}

					try
					{
						var pack:PsychPackage = VSlice.convertToPsych(chart, metadata);
						if (pack.difficulties != null)
						{
							fileDialog.openDirectory('Save Converted Psych JSONs', function()
							{
								var path:String = fileDialog.path.replace('\\', '/');
								if (!path.endsWith('/'))
									path += '/';

								var diffs:Array<String> = metadata.playData.difficulties.copy();
								var defaultDiff:String = Paths.formatToSongPath(Difficulty.getDefault());
								function nextChart()
								{
									while (diffs.length > 0)
									{
										var diffName:String = diffs[0];
										diffs.remove(diffName);
										if (!pack.difficulties.exists(diffName))
											continue;

										var diffPostfix:String = (diffName != defaultDiff) ? '-$diffName' : '';
										var chartData:SwagSong = pack.difficulties.get(diffName);
										var chartName:String = Paths.formatToSongPath(chartData.song) + diffPostfix + '.json';
										overwriteCheck(path + chartName, chartName, PsychJsonPrinter.print(chartData, ['sectionNotes', 'events']), nextChart,
											true);
										return;
									}

									if (pack.events != null)
									{
										overwriteCheck(path + 'events.json', 'events.json', PsychJsonPrinter.print(pack.events, ['events']), function()
										{
											if (overwriteSavedSomething)
												showOutput(chartPhrase('messages.files_saved_to', 'Files saved successfully to: {1}!', [fileDialog.path]));
										}, true);
									}
									else if (overwriteSavedSomething)
									showOutput(chartPhrase('messages.files_saved_to', 'Files saved successfully to: {1}!', [fileDialog.path]));
								}

								overwriteSavedSomething = false;
								nextChart();
							});
						}
						else
							showOutput(chartPhrase('messages.error_no_difficulties_found', 'Error: No difficulties found.'));
					}
					catch (e:Exception)
					{
						showOutput(chartPhrase('messages.error_details', 'Error: {1}', [e.message]), true);
						trace(e.stack);
					}
				});
			});
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.update_legacy', '  Update (Legacy)...'), function()
		{
			if (!fileDialog.completed)
				return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			fileDialog.open(function()
			{
				var oldSong = PlayState.SONG;
				try
				{
					var filePath:String = fileDialog.path.replace('\\', '/');
					filePath = filePath.substring(filePath.lastIndexOf('/') + 1, filePath.lastIndexOf('.'));

					var loadedChart:SwagSong = Song.parseJSON(fileDialog.data, filePath, '');
					if (loadedChart == null || !Reflect.hasField(loadedChart, 'song')) // Check if chart is ACTUALLY a chart and valid
					{
						showOutput(chartPhrase('messages.invalid_legacy_chart', 'Error: File loaded is not a Psych Engine 0.x.x/FNF 0.2.x.x chart.'), true);
						return;
					}

					var fmt:String = loadedChart.format;
					if (fmt == null || fmt.length < 1)
						fmt = loadedChart.format = 'unknown';

					if (!fmt.startsWith('psych_v1'))
					{
						loadedChart.format = 'psych_v1_convert';
						Song.convert(loadedChart);
						File.saveContent(fileDialog.path, PsychJsonPrinter.print(loadedChart, ['sectionNotes', 'events']));
						showOutput(chartPhrase('messages.updated_chart_format', 'Updated "{1}" from format "{2}" to "psych_v1" successfully!', [filePath, fmt]));
					}
					else
						showOutput(chartPhrase('messages.chart_format_up_to_date', 'Chart is already up-to-date! Format: "{1}"', [fmt]), true);
				}
				catch (e:Exception)
				{
					showOutput(chartPhrase('messages.error_details', 'Error: {1}', [e.message]), true);
					trace(e.stack);
				}
			});
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
		#end

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.preview_shortcut', '  Preview ({1})', [(controls.mobileC) ? 'C' : 'F12']), openEditorPlayState, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.playtest_shortcut', '  Playtest ({1})', [(controls.mobileC) ? 'A' : 'ENTER']), goToPlayState, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.exit', '  Exit'), function()
		{
			PlayState.chartingMode = false;
			MusicBeatState.switchStateFactory(() -> new states.editors.MasterEditorMenu(), states.editors.MasterEditorMenu);
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
			FlxG.mouse.visible = false;
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
	}

	var lockedEvents:Bool = false;

	function addEditTab()
	{
		var tab = upperBox.getTab('Edit');
		var tab_group = tab.menu;
		var btnX = tab.x - upperBox.x;
		var btnY = 1;
		var btnWid = Std.int(tab.width);

		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.undo', '  Undo'), undo, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.redo', '  Redo'), redo, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.select_all', '  Select All'), function()
		{
			var sel = selectedNotes;
			selectedNotes = curRenderedNotes.members.copy();
			addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
			onSelectNote();
			trace('Notes selected: ' + selectedNotes.length);
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		if (SHOW_EVENT_COLUMN)
		{
			btnY++;
			btnY += 20;
			var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.lock_events', '  Lock Events'), btnWid);
			btn.onClick = function()
			{
				lockedEvents = !lockedEvents;
				if (lockedEvents)
					btn.text.text = chartPhrase('ui.unlock_events', '  Unlock Events');
				else
					btn.text.text = chartPhrase('ui.lock_events', '  Lock Events');
				eventLockOverlay.visible = lockedEvents;

				if (selectedNotes.length >= 1)
				{
					var sel = selectedNotes;
					var onlyNotes = selectedNotes.filter((note:MetaNote) -> !note.isEvent);
					resetSelectedNotes();
					selectedNotes = onlyNotes;
					addUndoAction(SELECT_NOTE, {old: sel, current: selectedNotes.copy()});
					if (selectedNotes.length == 1)
						onSelectNote();
				}
				softReloadNotes();
			};
			btn.text.alignment = LEFT;
			tab_group.add(btn);
		}

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.autosave_settings', '  Autosave Settings...'), btnWid);
		btn.onClick = function()
		{
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;
			openSubState(new BasePrompt(400, 160, chartPhrase('ui.autosave_settings_2', 'Autosave Settings'), function(state:BasePrompt)
			{
				var btn:PsychUIButton = new PsychUIButton(state.bg.x + state.bg.width - 40, state.bg.y, 'X', state.close, 40);
				btn.cameras = state.cameras;
				state.add(btn);

				var checkbox:PsychUICheckBox = null;
				var timeStepper:PsychUINumericStepper = null;

				timeStepper = new PsychUINumericStepper(state.bg.x + 50, state.bg.y + 90, 1, autoSaveCap, 1, 30, 0);
				timeStepper.onValueChange = function()
				{
					autoSaveTime = 0;
					checkbox.checked = true;
					autoSaveCap = chartEditorSave.data.autoSave = Std.int(timeStepper.value);
				};
				timeStepper.cameras = state.cameras;

				checkbox = new PsychUICheckBox(timeStepper.x + 80, timeStepper.y, chartPhrase('ui.enabled', 'Enabled'), 60, function()
				{
					autoSaveTime = 0;
					autoSaveCap = chartEditorSave.data.autoSave = checkbox.checked ? Std.int(timeStepper.value) : 0;
				});
				checkbox.checked = (autoSaveCap > 0);
				checkbox.cameras = state.cameras;

				var maxFileStepper:PsychUINumericStepper = new PsychUINumericStepper(checkbox.x + 140, checkbox.y, 1, backupLimit, 0, 50, 0);
				maxFileStepper.onValueChange = function()
				{
					autoSaveTime = 0;
					checkbox.checked = true;
					chartEditorSave.data.backupLimit = backupLimit = Std.int(maxFileStepper.value);
				};
				maxFileStepper.cameras = state.cameras;

				var txt1:FlxText = new EditorText(timeStepper.x, timeStepper.y - 15, 100, chartPhrase('ui.time_in_minutes', 'Time (in minutes):'));
				txt1.cameras = state.cameras;
				var txt2:FlxText = new EditorText(maxFileStepper.x, maxFileStepper.y - 15, 100, chartPhrase('ui.file_limit', 'File Limit:'));
				txt2.cameras = state.cameras;

				state.add(txt1);
				state.add(txt2);
				state.add(checkbox);
				state.add(timeStepper);
				state.add(maxFileStepper);
			}));
		};
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.clear_all_notes', '  Clear All Notes'), function()
		{
			var func:Void->Void = function()
			{
				resetSelectedNotes();
				addUndoAction(DELETE_NOTE, {notes: notes.copy()});
				notes = [];
				loadSection();
			}

			if (!ignoreProgressCheckBox.checked)
				openSubState(new Prompt(chartPhrase('ui.delete_all_notes_in_the_song', 'Delete all Notes in the song?'), func));
			else
				func();
		}, btnWid);
		btn.normalStyle.bgColor = FlxColor.RED;
		btn.normalStyle.textColor = FlxColor.WHITE;
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		if (SHOW_EVENT_COLUMN)
		{
			btnY += 20;
			var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.clear_all_events', '  Clear All Events'), function()
			{
				var func:Void->Void = function()
				{
					resetSelectedNotes();
					addUndoAction(DELETE_NOTE, {events: events.copy()});
					events = [];
					loadSection();
				}

				if (!ignoreProgressCheckBox.checked)
					openSubState(new Prompt(chartPhrase('ui.delete_all_events_in_the_song', 'Delete all Events in the song?'), func));
				else
					func();
			}, btnWid);
			btn.normalStyle.bgColor = FlxColor.RED;
			btn.normalStyle.textColor = FlxColor.WHITE;
			btn.text.alignment = LEFT;
			tab_group.add(btn);
		}
	}

	var showLastGridButton:PsychUIButton;
	var showNextGridButton:PsychUIButton;
	var noteTypeLabelsButton:PsychUIButton;
	var vortexEditorButton:PsychUIButton;

	function addViewTab()
	{
		var tab = upperBox.getTab('View');
		var tab_group = tab.menu;
		var btnX = tab.x - upperBox.x;
		var btnY = 1;
		var btnWid = Std.int(tab.width);

		if (chartEditorSave.data.waveformEnabled != null)
			waveformEnabled = chartEditorSave.data.waveformEnabled;
		if (chartEditorSave.data.waveformTargets != null && Std.isOfType(chartEditorSave.data.waveformTargets, Array))
		{
			waveformTargets = [];
			for (value in cast(chartEditorSave.data.waveformTargets, Array<Dynamic>))
			{
				var target:WaveformTarget = cast Std.string(value);
				if ([INST, PLAYER, OPPONENT].indexOf(target) >= 0 && waveformTargets.indexOf(target) < 0)
					waveformTargets.push(target);
			}
		}
		else if (chartEditorSave.data.waveformTarget != null)
		{
			waveformTarget = chartEditorSave.data.waveformTarget;
			waveformTargets = [waveformTarget];
		}
		if (chartEditorSave.data.waveformColor != null)
			setWaveformColor(chartEditorSave.data.waveformColor);

		showLastGridButton = new PsychUIButton(btnX, btnY, '', function()
		{
			showPreviousSection = !showPreviousSection;
			updateGridVisibility();
		}, btnWid);
		showLastGridButton.text.alignment = LEFT;
		tab_group.add(showLastGridButton);

		btnY += 20;
		showNextGridButton = new PsychUIButton(btnX, btnY, '', function()
		{
			showNextSection = !showNextSection;
			updateGridVisibility();
		}, btnWid);
		showNextGridButton.text.alignment = LEFT;
		tab_group.add(showNextGridButton);

		btnY++;
		btnY += 20;
		noteTypeLabelsButton = new PsychUIButton(btnX, btnY, '', function()
		{
			showNoteTypeLabels = !showNoteTypeLabels;
			updateGridVisibility();
		}, btnWid);
		noteTypeLabelsButton.text.alignment = LEFT;
		tab_group.add(noteTypeLabelsButton);

		btnY++;
		btnY += 20;
		vortexEditorButton = new PsychUIButton(btnX, btnY, chartPhrase(vortexEnabled ? 'ui.vortex_editor_on' : 'ui.vortex_editor_off',
			vortexEnabled ? '  Vortex Editor ON' : '  Vortex Editor OFF'), function()
		{
			vortexEnabled = !vortexEnabled;
			chartEditorSave.data.vortex = vortexEnabled;
			vortexIndicator.visible = strumLineNotes.visible = strumLineNotes.active = vortexEnabled;
			updateHeads(true);
			updateVortexIndicatorPosition();
			vortexEditorButton.text.text = chartPhrase(vortexEnabled ? 'ui.vortex_editor_on' : 'ui.vortex_editor_off',
				vortexEnabled ? '  Vortex Editor ON' : '  Vortex Editor OFF');

			for (note in strumLineNotes)
			{
				note.playAnim('static');
				note.resetAnim = 0;
			}
			prevGridBg.vortexLineEnabled = gridBg.vortexLineEnabled = nextGridBg.vortexLineEnabled = vortexEnabled;
		}, btnWid);
		vortexEditorButton.text.alignment = LEFT;
		tab_group.add(vortexEditorButton);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.waveform', '  Waveform...'), function()
		{
			ClientPrefs.toggleVolumeKeys(false);
			openSubState(new BasePrompt(320, 240, chartPhrase('ui.waveform_settings', 'Waveform Settings'), function(state:BasePrompt)
			{
				upperBox.isMinimized = true;
				upperBox.bg.visible = false;

				var btn:PsychUIButton = new PsychUIButton(state.bg.x + state.bg.width - 40, state.bg.y, 'X', state.close, 40);
				btn.cameras = state.cameras;
				state.add(btn);

				var check:PsychUICheckBox = new PsychUICheckBox(state.bg.x + 40, state.bg.y + 80, chartPhrase('ui.enabled', 'Enabled'), 60);
				check.onClick = function()
				{
					chartEditorSave.data.waveformEnabled = waveformEnabled = check.checked;
					updateWaveform();
				};
				check.cameras = state.cameras;
				check.checked = waveformEnabled;
				state.add(check);

				var waveformC:String = '0000FF';
				if (chartEditorSave.data.waveformColor != null)
					waveformC = chartEditorSave.data.waveformColor;

				var input:PsychUIInputText = new PsychUIInputText(check.x, check.y + 50, 60, waveformC, 10);
				input.onChange = function(old:String, cur:String)
				{
					chartEditorSave.data.waveformColor = cur;
					setWaveformColor(cur);
				}
				input.maxLength = 6;
				input.filterMode = ONLY_HEXADECIMAL;
				input.cameras = state.cameras;
				input.forceCase = UPPER_CASE;

				var options:Array<WaveformTarget> = [INST, PLAYER, OPPONENT];
				var labels:Array<String> = [
					chartPhrase('waveform.instrumental', 'Instrumental'),
					chartPhrase('waveform.main_vocals', 'Main Vocals'),
					chartPhrase('waveform.opponent_vocals', 'Opponent Vocals')
				];
				for (i in 0...options.length)
				{
					final target = options[i];
					var targetCheck = new PsychUICheckBox(check.x + 120, check.y + i * 25, labels[i], 110);
					targetCheck.cameras = state.cameras;
					targetCheck.checked = waveformTargets.indexOf(target) >= 0;
					targetCheck.onClick = function()
					{
						if (targetCheck.checked)
						{
							if (waveformTargets.indexOf(target) < 0)
								waveformTargets.push(target);
						}
						else
							waveformTargets.remove(target);
						waveformTarget = waveformTargets.length > 0 ? waveformTargets[0] : INST;
						chartEditorSave.data.waveformTargets = waveformTargets.copy();
						chartEditorSave.data.waveformTarget = waveformTarget;
						updateWaveform();
					};
					state.add(targetCheck);
				}

				var txt1:FlxText = new EditorText(input.x, input.y - 15, 80, chartPhrase('ui.color_hex', 'Color (Hex):'));
				txt1.cameras = state.cameras;
				state.add(txt1);
				state.add(input);
			}));
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.go_to', '  Go to...'), function()
		{
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;
			openSubState(new BasePrompt(420, 200, chartPhrase('ui.go_to_time_section', 'Go to Time/Section:'), function(state:BasePrompt)
			{
				var curTime:Float = Conductor.songPosition;
				var currentSec:Int = curSec;

				var timeStepper:PsychUINumericStepper = new PsychUINumericStepper(state.bg.x + 100, state.bg.y + 90, 1, Math.floor(curTime) / 1000, 0,
					FlxG.sound.music.length / 1000 - 0.01, 2, 80);
				timeStepper.cameras = state.cameras;
				var sectionStepper:PsychUINumericStepper = new PsychUINumericStepper(timeStepper.x + 160, timeStepper.y, 1, currentSec, 0,
					PlayState.SONG.notes.length - 1, 0);
				sectionStepper.cameras = state.cameras;

				var txt1:FlxText = new EditorText(timeStepper.x, timeStepper.y - 15, 100, chartPhrase('ui.time_in_seconds', 'Time (in seconds):'));
				var txt2:FlxText = new EditorText(sectionStepper.x, sectionStepper.y - 15, 100, chartPhrase('ui.section', 'Section:'));
				txt1.cameras = state.cameras;
				txt2.cameras = state.cameras;
				state.add(txt1);
				state.add(txt2);
				state.add(timeStepper);
				state.add(sectionStepper);

				var timeTxt:FlxText = new EditorText(15, state.bg.y + state.bg.height - 75, 230, '', 16);
				timeTxt.alignment = CENTER;
				timeTxt.screenCenter(X);
				timeTxt.cameras = state.cameras;
				state.add(timeTxt);
				function updateTime()
				{
					var tm:String = FlxStringUtil.formatTime(curTime / 1000, true);
					var ln:String = FlxStringUtil.formatTime(FlxG.sound.music.length / 1000, true);
					timeTxt.text = '$tm / $ln';
				}
				updateTime();

				timeStepper.onValueChange = function()
				{
					curTime = timeStepper.value * 1000;
					for (i => time in cachedSectionTimes)
					{
						if (time <= curTime)
							currentSec = i;
						else
							break;
					}
					updateTime();
				};
				sectionStepper.onValueChange = function()
				{
					currentSec = Std.int(sectionStepper.value);
					curTime = cachedSectionTimes[currentSec] + 0.000001;
					updateTime();
				};

				var btn:PsychUIButton = new PsychUIButton(0, timeTxt.y + 30, chartPhrase('ui.go_to_2', 'Go To'), function()
				{
					curSec = currentSec;
					FlxG.sound.music.time = FlxMath.bound(curTime, 0, FlxG.sound.music.length - 1);
					loadSection();
					state.close();
				});
				btn.cameras = state.cameras;
				btn.screenCenter(X);
				btn.x -= 60;
				state.add(btn);

				var btn:PsychUIButton = new PsychUIButton(0, btn.y, chartPhrase('ui.cancel', 'Cancel'), state.close);
				btn.cameras = state.cameras;
				btn.screenCenter(X);
				btn.x += 60;
				state.add(btn);
			}));
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY++;
		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.theme', '  Theme...'), function()
		{
			if (!fileDialog.completed)
				return;
			upperBox.isMinimized = true;
			upperBox.bg.visible = false;

			openSubState(new BasePrompt(500, 260, chartPhrase('ui.chart_editor_theme', 'Chart Editor Theme'), function(state:BasePrompt)
			{
				var btn:PsychUIButton = new PsychUIButton(state.bg.x + state.bg.width - 40, state.bg.y, 'X', state.close, 40);
				btn.cameras = state.cameras;
				state.add(btn);

				var btnY = 320;
			var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.light', 'Light'), #if (haxe_ver >= 5.0) () -> changeTheme(LIGHT) #else changeTheme.bind(LIGHT) #end);
				btn.screenCenter(X);
				btn.x -= 180;
				btn.cameras = state.cameras;
				state.add(btn);

			var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.dark', 'Dark'), #if (haxe_ver >= 5.0) () -> changeTheme(DARK) #else changeTheme.bind(DARK) #end);
				btn.screenCenter(X);
				btn.x -= 60;
				btn.cameras = state.cameras;
				state.add(btn);

			var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.default', 'Default'), #if (haxe_ver >= 5.0) () -> changeTheme(DEFAULT) #else changeTheme.bind(DEFAULT) #end);
				btn.screenCenter(X);
				btn.cameras = state.cameras;
				btn.x += 60;
				state.add(btn);

			var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.v_slice', 'V-Slice'), #if (haxe_ver >= 5.0) () -> changeTheme(VSLICE) #else changeTheme.bind(VSLICE) #end);
				btn.screenCenter(X);
				btn.x += 180;
				btn.cameras = state.cameras;
				state.add(btn);

				btnY += 60;
			var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.custom', 'Custom'), #if (haxe_ver >= 5.0) () -> changeTheme(CUSTOM) #else changeTheme.bind(CUSTOM) #end);
				btn.screenCenter(X);
				btn.x -= 180;
				btn.cameras = state.cameras;
				state.add(btn);

				var customBgC:String = '303030';
				if (chartEditorSave.data.customBgColor != null)
					customBgC = chartEditorSave.data.customBgColor;

				var input:PsychUIInputText = new PsychUIInputText(0, btnY, 80, customBgC, 10);
				input.maxLength = 6;
				input.filterMode = ONLY_HEXADECIMAL;
				input.forceCase = UPPER_CASE;
				input.screenCenter(X);
				input.x -= 60;
				input.cameras = state.cameras;
				input.onChange = function(old:String, cur:String)
				{
					chartEditorSave.data.customBgColor = cur;
					changeTheme(CUSTOM);
				}

				var txt:FlxText = new EditorText(input.x, input.y - 15, 120, chartPhrase('ui.bg_color', 'BG Color:'));
				txt.cameras = state.cameras;
				state.add(txt);
				state.add(input);

				var customGridC:Array<String> = ['DFDFDF', 'BFBFBF'];
				if (chartEditorSave.data.customGridColors != null && chartEditorSave.data.customGridColors.length > 1)
					customGridC = chartEditorSave.data.customGridColors;

				var input:PsychUIInputText = new PsychUIInputText(0, btnY, 80, customGridC[0], 10);
				input.maxLength = 6;
				input.filterMode = ONLY_HEXADECIMAL;
				input.forceCase = UPPER_CASE;
				input.screenCenter(X);
				input.x += 60;
				input.cameras = state.cameras;
				input.onChange = function(old:String, cur:String)
				{
					chartEditorSave.data.customGridColors[0] = cur;
					changeTheme(CUSTOM);
				}

				var txt:FlxText = new EditorText(input.x, input.y - 15, 120, chartPhrase('ui.grid_colors', 'Grid Colors:'));
				txt.cameras = state.cameras;
				state.add(txt);
				state.add(input);

				var input:PsychUIInputText = new PsychUIInputText(0, btnY + 30, 80, customGridC[1], 10);
				input.maxLength = 6;
				input.filterMode = ONLY_HEXADECIMAL;
				input.forceCase = UPPER_CASE;
				input.screenCenter(X);
				input.x += 60;
				input.cameras = state.cameras;
				input.onChange = function(old:String, cur:String)
				{
					chartEditorSave.data.customGridColors[1] = cur;
					changeTheme(CUSTOM);
				}
				state.add(input);

				var customGridOtherC:Array<String> = ['5F5F5F', '4A4A4A'];
				if (chartEditorSave.data.customNextGridColors != null && chartEditorSave.data.customNextGridColors.length > 1)
					customGridOtherC = chartEditorSave.data.customNextGridColors;

				var input:PsychUIInputText = new PsychUIInputText(0, btnY, 80, customGridOtherC[0], 10);
				input.maxLength = 6;
				input.filterMode = ONLY_HEXADECIMAL;
				input.forceCase = UPPER_CASE;
				input.screenCenter(X);
				input.x += 180;
				input.cameras = state.cameras;
				input.onChange = function(old:String, cur:String)
				{
					chartEditorSave.data.customNextGridColors[0] = cur;
					changeTheme(CUSTOM);
				}

				var txt:FlxText = new EditorText(input.x, input.y - 15, 120, chartPhrase('ui.next_grid_colors', 'Next Grid Colors:'));
				txt.cameras = state.cameras;
				state.add(txt);
				state.add(input);

				var input:PsychUIInputText = new PsychUIInputText(0, btnY + 30, 80, customGridOtherC[1], 10);
				input.maxLength = 6;
				input.filterMode = ONLY_HEXADECIMAL;
				input.forceCase = UPPER_CASE;
				input.screenCenter(X);
				input.x += 180;
				input.cameras = state.cameras;
				input.onChange = function(old:String, cur:String)
				{
					chartEditorSave.data.customNextGridColors[1] = cur;
					changeTheme(CUSTOM);
				}
				state.add(input);
			}));
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);

		btnY += 20;
		var btn:PsychUIButton = new PsychUIButton(btnX, btnY, chartPhrase('ui.reset_ui_boxes', '  Reset UI Boxes'), function()
		{
			mainBox.setPosition(mainBoxPosition.x, mainBoxPosition.y);
			infoBox.setPosition(infoBoxPosition.x, infoBoxPosition.y);
			UIEvent(PsychUIBox.DROP_EVENT, btn); // to force a save
		}, btnWid);
		btn.text.alignment = LEFT;
		tab_group.add(btn);
	}

	function updateChartData()
	{
		ChartEditorTiming.ensureSongBasics(PlayState.SONG);
		if (cachedSectionTimes == null || cachedSectionTimes.length < 2)
			_cacheSections();

		for (secNum => section in PlayState.SONG.notes)
		{
			PlayState.SONG.notes[secNum].sectionNotes = [];
			// Extra strum lines are song-wide. Remove obsolete per-section markers
			// when an older chart is saved in the editor.
			Reflect.deleteField(section, 'addStrumLine');
		}
		if (PlayState.SONG.extraStrumLines != null)
			for (line in PlayState.SONG.extraStrumLines)
				if (line != null) line.notes = [];

		notes.sort(PlayState.sortByTime);
		for (num => note in notes)
		{
			if (note == null)
				continue;

			if (note.strumLineIndex >= 2 && PlayState.SONG.extraStrumLines != null)
			{
				var extra = note.strumLineIndex - 2;
				if (extra >= 0 && extra < PlayState.SONG.extraStrumLines.length)
				{
					var copy = note.songData.copy();
					copy[0] = note.strumTime;
					copy[1] = note.noteData;
					PlayState.SONG.extraStrumLines[extra].notes.push(copy);
				}
			}
			else
			{
				var noteSec:Int = sectionIndexForTime(note.strumTime);
				PlayState.SONG.notes[noteSec].sectionNotes.push(note.songData);
			}
		}

		events.sort(PlayState.sortByTime);
		PlayState.SONG.events = [];
		for (event in events)
			PlayState.SONG.events.push(event.songData);
	}

	function openEditorDocument(callback:Void->Void):Void
	{
		#if android
		if (chartSavePending) return;
		try {
			chartDocumentAction = 'open';
			chartDocumentCallback = callback;
			chartSavePending = lime.system.JNI.createStaticMethod('com/leninasto/plusengine/ChartSaveActivity', 'beginOpen', '()Z')();
			if (!chartSavePending) { chartDocumentCallback = null; showOutput('Could not open the document picker.', true); }
		} catch (e:Dynamic) { chartDocumentCallback = null; showOutput('Could not open the document picker: ' + Std.string(e), true); }
		#else
		fileDialog.open(callback);
		#end
	}

	#if android
	function beginAndroidDocumentSave(name:String, data:String, action:String):Void
	{
		if (chartSavePending) return;
		try {
			chartDocumentAction = action;
			chartSavePending = lime.system.JNI.createStaticMethod('com/leninasto/plusengine/ChartSaveActivity', 'begin',
				'(Ljava/lang/String;Ljava/lang/String;)Z')(name, data);
			if (!chartSavePending) showOutput('Could not open the document picker.', true);
		} catch (e:Dynamic) showOutput('Could not open the document picker: ' + Std.string(e), true);
	}
	#end

	function saveChart(canQuickSave:Bool = true)
	{
		#if android
		if (chartSavePending) return;
		#end
		updateChartData();
		var chartData:String = PsychJsonPrinter.print(PlayState.SONG, ['sectionNotes', 'events']);
		#if android
		var chartName = Paths.formatToSongPath(PlayState.SONG.song) + '.json';
		beginAndroidDocumentSave(chartName, chartData, 'chart');
		return;
		#end
		if (canQuickSave && Song.chartPath != null)
		{
			try
			{
				File.saveContent(Song.chartPath, chartData);
				Song.invalidateChartCache(Song.chartPath);
				saveSongMetaForEditor();
				showOutput(chartPhrase('messages.chart_saved_to', 'Chart saved successfully to: {1}', [Song.chartPath]));
			}
			catch (e:Dynamic)
			{
				showOutput(chartPhrase('messages.error_saving_chart_to', 'Error on saving chart to {1}: {2}', [Song.chartPath, Std.string(e)]), true);
			}
		}
		else
		{
			var chartName:String = Paths.formatToSongPath(PlayState.SONG.song) + '.json';
			if (Song.chartPath != null)
				chartName = Song.chartPath.substr(Song.chartPath.lastIndexOf('/') + 1).trim();
			#if android
			try
			{
				chartSavePending = lime.system.JNI.createStaticMethod('com/leninasto/plusengine/ChartSaveActivity', 'begin',
					'(Ljava/lang/String;Ljava/lang/String;)Z')(chartName, chartData);
				if (!chartSavePending)
					showOutput(chartPhrase('messages.error_on_saving_chart', 'Error on saving chart!'), true);
			}
			catch (e:Dynamic)
			{
				showOutput(chartPhrase('messages.error_on_saving_chart', 'Error on saving chart!') + ' ' + Std.string(e), true);
			}
			#elseif mobile
			var savePath = haxe.io.Path.join([StorageUtil.getSavesDirectory(), chartName]);
			try
			{
				if (!FileSystem.exists(StorageUtil.getSavesDirectory()))
					FileSystem.createDirectory(StorageUtil.getSavesDirectory());
				var suffix = 1;
				while (FileSystem.exists(savePath))
				{
					var name = haxe.io.Path.withoutExtension(chartName);
					savePath = haxe.io.Path.join([StorageUtil.getSavesDirectory(), '$name-$suffix.json']);
					suffix++;
				}
				File.saveContent(savePath, chartData);
				Song.chartPath = savePath;
				Song.invalidateChartCache(savePath);
				saveSongMetaForEditor();
				reloadNotesDropdowns();
				showOutput(chartPhrase('messages.chart_saved_to', 'Chart saved successfully to: {1}', [savePath]));
			}
			catch (e:Dynamic)
			{
				showOutput(chartPhrase('messages.error_saving_chart_to', 'Error on saving chart to {1}: {2}', [savePath, Std.string(e)]), true);
			}
			#else
			fileDialog.save(chartName, chartData, function()
			{
				var newPath:String = fileDialog.path;
				if (newPath != null && !newPath.startsWith('/document/'))
				{
					Song.chartPath = newPath.replace('\\', '/');
					Song.invalidateChartCache(Song.chartPath);
				}
				saveSongMetaForEditor();
				reloadNotesDropdowns();
				showOutput(chartPhrase('messages.chart_saved_to', 'Chart saved successfully to: {1}', [newPath]));
			}, null, function() showOutput(chartPhrase('messages.error_on_saving_chart', 'Error on saving chart!'), true));
			#end
		}
	}

	inline function getCurChartSection()
	{
		return PlayState.SONG.notes != null ? PlayState.SONG.notes[curSec] : null;
	}

	function sectionIndexForTime(time:Float):Int
	{
		if (PlayState.SONG == null || PlayState.SONG.notes == null || PlayState.SONG.notes.length < 1 || cachedSectionTimes == null || cachedSectionTimes.length < 2)
			return 0;

		var maxSection:Int = Std.int(Math.min(PlayState.SONG.notes.length - 1, cachedSectionTimes.length - 2));
		var section:Int = 0;
		while (section < maxSection && cachedSectionTimes[section + 1] <= time)
			section++;
		return section;
	}

	function updateNotesRGB()
	{
		PlayState.SONG.disableNoteRGB = noRGBCheckBox.checked;

		for (note in notes)
		{
			if (note == null)
				continue;

			note.rgbShader.enabled = !noRGBCheckBox.checked;
			if (note.rgbShader.enabled)
			{
				var data = backend.NoteTypesConfig.loadNoteTypeData(note.noteType);
				if (data == null || data.length < 1)
					continue;

				for (line in data)
				{
					var prop:String = line.property.join('.');
					if (prop == 'rgbShader.enabled')
						note.rgbShader.enabled = line.value;
				}
			}
		}

		for (note in strumLineNotes)
			note.rgbShader.enabled = !noRGBCheckBox.checked;
	}

	function updateGridVisibility()
	{
		showLastGridButton.text.text = chartPhrase(showPreviousSection ? 'ui.hide_last_section' : 'ui.show_last_section',
			showPreviousSection ? '  Hide Last Section' : '  Show Last Section');
		showNextGridButton.text.text = chartPhrase(showNextSection ? 'ui.hide_next_section' : 'ui.show_next_section',
			showNextSection ? '  Hide Next Section' : '  Show Next Section');

		prevGridBg.visible = (curSec > 0 && showPreviousSection);
		nextGridBg.visible = (curSec < PlayState.SONG.notes.length - 1 && showNextSection);

		noteTypeLabelsButton.text.text = chartPhrase(showNoteTypeLabels ? 'ui.hide_note_labels' : 'ui.show_note_labels',
			showNoteTypeLabels ? '  Hide Note Labels' : '  Show Note Labels');
		for (num => text in MetaNote.noteTypeTexts)
			text.visible = showNoteTypeLabels;
		softReloadNotes();
	}

	function adaptNotesToNewTimes(oldTimes:Array<Float>)
	{
		undoActions = [];
		setSongPlaying(false);
		var gridLerp:Float = FlxMath.bound((scrollY + FlxG.height / 2 - gridBg.y) / gridBg.height, 0.000001, 0.999999);
		notes.sort(PlayState.sortByTime);
		_cacheSections();
		if (oldTimes == null || oldTimes.length < 2 || cachedSectionTimes == null || cachedSectionTimes.length < 2)
			return;

		var noteSec:Int = 0;
		var oldNextSectionTime:Float = oldTimes[noteSec + 1];
		var oldCurSectionTime:Float = oldTimes[noteSec];
		var nextSectionTime:Float = cachedSectionTimes[noteSec + 1];
		var curSectionTime:Float = cachedSectionTimes[noteSec];

		for (num => note in notes)
		{
			if (note == null || note.strumTime <= 0)
				continue;

			while (noteSec + 2 < oldTimes.length && oldTimes[noteSec + 1] <= note.strumTime)
			{
				noteSec++;
				oldNextSectionTime = oldTimes[noteSec + 1];
				oldCurSectionTime = oldTimes[noteSec];
				nextSectionTime = cachedSectionTimes[noteSec + 1];
				curSectionTime = cachedSectionTimes[noteSec];

				if (noteSec + 1 >= cachedSectionTimes.length)
				{
					trace('failsafe, cancel early and delete notes after this');
					var changedSelected:Bool = false;
					var doomedNotes:Array<MetaNote> = notes.slice(num);
					for (n in doomedNotes)
					{
						if (n != null)
						{
							if (selectedNotes.contains(n))
							{
								selectedNotes.remove(n);
								changedSelected = true;
							}
							notes.remove(n);
							n.destroy();
						}
					}
					if (changedSelected)
						onSelectNote();
					loadSection();
					return;
				}
			}

			var shouldBound:Bool = (note.strumTime >= oldCurSectionTime && note.strumTime < oldNextSectionTime);
			var strumTime:Float = note.strumTime;

			var ratio:Float = (nextSectionTime - curSectionTime) / (oldNextSectionTime - oldCurSectionTime);
			var adaptedStrumTime:Float = ((note.strumTime - oldCurSectionTime) * ratio) + curSectionTime;
			note.setStrumTime(adaptedStrumTime);
			if (shouldBound)
				note.setStrumTime(FlxMath.bound(note.strumTime, curSectionTime, nextSectionTime));

			positionNoteYOnTime(note, noteSec);
			note.updateSustainToStepCrochet(cachedSectionCrochets[noteSec] / 4);
		}

		for (event in events)
		{
			var secNum:Int = sectionIndexForTime(event.strumTime);
			positionNoteYOnTime(event, secNum);
		}

		var time:Float = FlxMath.remapToRange(gridLerp, 0, 1, cachedSectionTimes[curSec], cachedSectionTimes[curSec + 1]);
		if (Math.isNaN(time))
		{
			time = 0;
			curSec = 0;
		}

		if (FlxG.sound.music != null && time >= FlxG.sound.music.length)
		{
			time = FlxG.sound.music.length - 1;
			curSec = PlayState.SONG.notes.length - 1;
		}
		FlxG.sound.music.time = time;
		Conductor.songPosition = time;
		forceDataUpdate = true;
		loadSection();
	}

	public function UIEvent(id:String, sender:Dynamic)
	{
		switch (id)
		{
			case PsychUIButton.CLICK_EVENT, PsychUIDropDownMenu.CLICK_EVENT:
				ignoreClickForThisFrame = true;

			case PsychUIBox.CLICK_EVENT:
				ignoreClickForThisFrame = true;
				if (sender == upperBox)
					updateUpperBoxBg();

			case PsychUIBox.MINIMIZE_EVENT:
				if (sender == upperBox)
				{
					upperBox.bg.visible = !upperBox.isMinimized;
					updateUpperBoxBg();
				}

			case PsychUIBox.DROP_EVENT:
				keepEditorPanelsSeparate();
				chartEditorSave.data.mainBoxPosition = [mainBox.x, mainBox.y];
				chartEditorSave.data.infoBoxPosition = [infoBox.x, infoBox.y];
		}
	}

	function keepEditorPanelsSeparate():Void
	{
		mainBox.setPosition(FlxMath.bound(mainBox.x, 0, Math.max(0, FlxG.width - mainBox.bg.width)),
			FlxMath.bound(mainBox.y, 0, Math.max(0, FlxG.height - mainBox.bg.height)));
		infoBox.setPosition(FlxMath.bound(infoBox.x, 0, Math.max(0, FlxG.width - infoBox.bg.width)),
			FlxMath.bound(infoBox.y, 0, Math.max(0, FlxG.height - infoBox.bg.height)));
		if (mainBox.x < infoBox.x + infoBox.bg.width && mainBox.x + mainBox.bg.width > infoBox.x
			&& mainBox.y < infoBox.y + infoBox.bg.height && mainBox.y + mainBox.bg.height > infoBox.y)
		{
			var below = mainBox.y + mainBox.bg.height + 8;
			var above = mainBox.y - infoBox.bg.height - 8;
			if (below + infoBox.bg.height <= FlxG.height) infoBox.y = below;
			else if (above >= 0) infoBox.y = above;
			else if (mainBox.x >= infoBox.bg.width + 8) infoBox.x = mainBox.x - infoBox.bg.width - 8;
			else if (mainBox.x + mainBox.bg.width + infoBox.bg.width + 8 <= FlxG.width) infoBox.x = mainBox.x + mainBox.bg.width + 8;
		}
	}

	function updateUpperBoxBg()
	{
		if (upperBox.selectedTab != null)
		{
			var menu = upperBox.selectedTab.menu;
			var layout = upperMenuLayouts.get(upperBox.selectedTab.name);
			if (layout != null) layout.refresh();
			upperBox.bg.x = upperBox.selectedTab.x;
			upperBox.bg.setGraphicSize(upperBox.selectedTab.width, (layout != null ? layout.contentHeight : menu.height) + upperBox.tabHeight);
			upperBox.bg.updateHitbox();
		}
	}

	function openEditorPlayState()
	{
		if (FlxG.sound.music == null)
		{
			showOutput(chartPhrase('messages.load_a_valid_song_to_preview', 'Load a valid song to preview!'), true);
			return;
		}
		setSongPlaying(false);
		chartEditorSave.flush(); // just in case a random crash happens before loading

		openSubState(new EditorPlayState(cast notes, [vocals, opponentVocals]));
		upperBox.isMinimized = true;
		upperBox.visible = mainBox.visible = infoBox.visible = false;
	}

	function goToPlayState()
	{
		persistentUpdate = false;
		FlxG.mouse.visible = false;
		chartEditorSave.flush();

		setSongPlaying(false);
		updateChartData();
		StageData.loadDirectory(PlayState.SONG);
		backend.SongLoadPlan.clear();
		LoadingState.loadAndSwitchState(new PlayState());
		ClientPrefs.toggleVolumeKeys(true);
	}

	override function openSubState(SubState:FlxSubState)
	{
		if (!persistentUpdate)
			setSongPlaying(false);
		super.openSubState(SubState);
	}

	override function closeSubState()
	{
		ClientPrefs.toggleVolumeKeys(true);
		super.closeSubState();
		upperBox.isMinimized = true;
		upperBox.visible = mainBox.visible = infoBox.visible = true;
		upperBox.bg.visible = false;
		updateAudioVolume();
	}

	override function destroy()
	{
		#if desktop
		@:privateAccess
		if (FlxG.stage != null && FlxG.stage.window != null)
		{
			FlxG.stage.window.onDropFile.remove(onDropFile);
		}
		#end

		Note.globalRgbShaders = [];
		backend.NoteTypesConfig.clearNoteTypesData();
		for (sound in [vocals, opponentVocals])
		{
			if (sound == null) continue;
			sound.stop();
			FlxG.sound.list.remove(sound, true);
			sound.destroy();
		}
		vocals = opponentVocals = null;

		for (num => text in MetaNote.noteTypeTexts)
			text.destroy();

		MetaNote.noteTypeTexts = [];
		fileDialog.destroy();
		super.destroy();
	}

	#if desktop
	function onDropFile(path:String):Void
	{
		if (path == null || path.length < 1)
			return;

		path = path.replace('\\', '/');
		if (!path.toLowerCase().endsWith('.json'))
		{
			showOutput(chartPhrase('messages.error_only_json_files_are_supported', 'Error: Only JSON files are supported!'), true);
			return;
		}

		droppedFilePath = path;

		openSubState(new BasePrompt(chartPhrase('ui.what_type_of_file_is_this', 'What type of file is this?'), function(state:BasePrompt)
		{
			var btnY = 390;

			var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.chart', 'Chart'), function()
			{
				loadDroppedChart();
				state.close();
			});
			btn.screenCenter(X);
			btn.x -= 100;
			btn.cameras = state.cameras;
			state.add(btn);

			var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.events', 'Events'), function()
			{
				loadDroppedEvents();
				state.close();
			});
			btn.screenCenter(X);
			btn.x += 100;
			btn.cameras = state.cameras;
			state.add(btn);
		}));
	}

	function loadDroppedChart():Void
	{
		if (droppedFilePath == null)
			return;

		try
		{
			var fileName:String = droppedFilePath.substring(droppedFilePath.lastIndexOf('/') + 1);
			var fileContent:String = sys.io.File.getContent(droppedFilePath);
			var jsonData:Dynamic = Json.parse(fileContent);

			if (jsonData == null || !Reflect.hasField(jsonData, 'song'))
			{
				showOutput(chartPhrase('messages.error_invalid_chart_format', 'Error: Invalid chart format!'), true);
				droppedFilePath = null;
				return;
			}

			var loadedChart:SwagSong = Song.parseJSON(Json.stringify(jsonData), fileName);
			if (loadedChart == null)
			{
				showOutput(chartPhrase('messages.error_failed_to_parse_chart', 'Error: Failed to parse chart!'), true);
				droppedFilePath = null;
				return;
			}

			var func:Void->Void = function()
			{
				loadChart(loadedChart);
				Song.chartPath = droppedFilePath;
				reloadNotesDropdowns();
				prepareReload();
				showOutput(chartPhrase('messages.chart_loaded', 'Chart loaded: {1}', [fileName]));
				droppedFilePath = null;
			}

			if (!ignoreProgressCheckBox.checked)
				openSubState(new Prompt(chartPhrase('ui.warning_any_unsaved_progress_will_be_lost', 'Warning: Any unsaved progress\nwill be lost.'), func));
			else
				func();
		}
		catch (e:haxe.Exception)
		{
			showOutput(chartPhrase('messages.error_loading_chart', 'Error loading chart: {1}', [e.message]), true);
			trace(e.stack);
			droppedFilePath = null;
		}
	}

	function loadDroppedEvents():Void
	{
		if (droppedFilePath == null)
			return;

		try
		{
			var fileName:String = droppedFilePath.substring(droppedFilePath.lastIndexOf('/') + 1);
			var fileContent:String = sys.io.File.getContent(droppedFilePath);
			var jsonData:Dynamic = Json.parse(fileContent);

			var eventsChart:SwagSong = Song.parseJSON(Json.stringify(jsonData), fileName);
			if (eventsChart == null || eventsChart.events == null || eventsChart.events.length < 1)
			{
				showOutput(chartPhrase('messages.error_no_events_found_in_file', 'Error: No events found in file!'), true);
				droppedFilePath = null;
				return;
			}

			var loadedEvents:Array<Dynamic> = eventsChart.events;

			openSubState(new BasePrompt(chartPhrase('messages.events_found_choose_action', '{1} Events found!\nChoose an action:', [loadedEvents.length]), function(state:BasePrompt)
			{
				var btnY = 390;

				var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.replace_all', 'Replace All'), function()
				{
					for (event in events)
					{
						if (event != null)
						{
							event.destroy();
							selectedNotes.remove(event);
						}
					}
					undoActions = [];
					events = [];

					for (event in loadedEvents)
						events.push(createEvent(event));

					softReloadNotes();
					state.close();
					showOutput(chartPhrase('messages.events_replaced', 'Events replaced: {1}', [fileName]));
					droppedFilePath = null;
				});
				btn.normalStyle.bgColor = FlxColor.RED;
				btn.normalStyle.textColor = FlxColor.WHITE;
				btn.screenCenter(X);
				btn.x -= 125;
				btn.cameras = state.cameras;
				state.add(btn);

				var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.add', 'Add'), function()
				{
					for (event in loadedEvents)
						events.push(createEvent(event));

					softReloadNotes();
					state.close();
					showOutput(chartPhrase('messages.events_added_file', 'Events added: {1}', [fileName]));
					droppedFilePath = null;
				});
				btn.screenCenter(X);
				btn.cameras = state.cameras;
				state.add(btn);

				var btn:PsychUIButton = new PsychUIButton(0, btnY, chartPhrase('ui.cancel', 'Cancel'), function()
				{
					droppedFilePath = null;
					state.close();
				});
				btn.screenCenter(X);
				btn.x += 125;
				btn.cameras = state.cameras;
				state.add(btn);
			}));
		}
		catch (e:haxe.Exception)
		{
			showOutput(chartPhrase('messages.error_loading_events', 'Error loading events: {1}', [e.message]), true);
			trace(e.stack);
			droppedFilePath = null;
		}
	}
	#end

	function loadFileList(mainFolder:String, ?optionalList:String = null, ?fileTypes:Array<String> = null)
	{
		if (fileTypes == null)
			fileTypes = ['.json'];

		var fileList:Array<String> = [];
		if (optionalList != null)
		{
			for (file in Mods.mergeAllTextsNamed(optionalList))
			{
				file = file.trim();
				if (file.length > 0 && !fileList.contains(file))
					fileList.push(file);
			}
		}

		for (directory in Mods.directoriesWithFile(Paths.getSharedPath(), mainFolder))
		{
			for (file in Paths.readDirectory(directory))
			{
				var path = haxe.io.Path.join([directory, file.trim()]);
				if (!FileSystem.isDirectory(path) && !file.startsWith('readme.'))
				{
					for (fileType in fileTypes)
					{
						var fileToCheck:String = file.substr(0, file.length - fileType.length);
						if (fileToCheck.length > 0 && path.endsWith(fileType) && !fileList.contains(fileToCheck))
						{
							fileList.push(fileToCheck);
							break;
						}
					}
				}
			}
		}
		return fileList;
	}

	function loadCharacterFile(char:String):CharacterFile
	{
		if (char != null)
		{
			try
			{
				var path:String = Paths.getPath('characters/' + char + '.json', TEXT);
				// File.getContent works for loose desktop mods, but Android assets are
				// packed inside the APK and must go through OpenFL's asset loader.
				// AssetLoader supports both locations, matching Character itself.
				var unparsedJson = AssetLoader.loadText(path);
				if (unparsedJson == null || unparsedJson.length == 0)
					return null;
				return cast Json.parse(unparsedJson);
			}
			catch (e:Dynamic)
			{
			}
		}
		return null;
	}

	var overwriteSavedSomething:Bool = false;

	function overwriteCheck(savePath:String, overwriteName:String, saveData:String, continueFunc:Void->Void = null, ?continueOnCancel:Bool = false)
	{
		if (FileSystem.exists(savePath))
		{
			openSubState(new Prompt(chartPhrase('messages.overwrite_file', 'Overwrite: "{1}"?', [overwriteName]), function()
			{
				try
				{
					File.saveContent(savePath, saveData);
					overwriteSavedSomething = true;
					if (continueFunc != null)
						continueFunc();
				}
				catch (e:Dynamic)
				{
					showOutput(chartPhrase('messages.error_saving_file', 'Error saving "{1}": {2}', [overwriteName, Std.string(e)]), true);
				}
			}, continueOnCancel ? (function() if (continueFunc != null)
					continueFunc()) : null));
		}
		else
		{
			try
			{
				File.saveContent(savePath, saveData);
				overwriteSavedSomething = true;
				if (continueFunc != null)
					continueFunc();
			}
			catch (e:Dynamic)
			{
				showOutput(chartPhrase('messages.error_saving_file', 'Error saving "{1}": {2}', [overwriteName, Std.string(e)]), true);
			}
		}
	}

	// Undo/Redo stuff
	var undoActions:Array<UndoStruct> = [];
	var currentUndo:Int = 0;

	function addUndoAction(action:UndoAction, data:Dynamic)
	{
		function destroyIfOrphaned(note:MetaNote)
		{
			if (note == null || !note.exists)
				return;
			if ((!note.isEvent && notes.contains(note)) || (note.isEvent && events.contains(cast note)))
				return;
			note.destroy();
		}

		function destroyFromArr(arr:Array<MetaNote>)
		{
			if (arr == null || arr.length < 1)
				return;
			for (note in arr)
				destroyIfOrphaned(note);
		}

		if (currentUndo > 0)
			undoActions = undoActions.slice(currentUndo);
		currentUndo = 0;
		undoActions.insert(0, {action: action, data: data});
		while (undoActions.length > 15)
		{
			var lastAction:UndoStruct = undoActions.pop();
			if (lastAction != null)
			{
				switch (lastAction.action)
				{
					case DELETE_NOTE:
						destroyFromArr(lastAction.data.notes);
						destroyFromArr(lastAction.data.events);
					case MOVE_NOTE:
						destroyFromArr(lastAction.data.originalNotes);
						destroyFromArr(lastAction.data.originalEvents);
					case ADD_NOTE:
						destroyFromArr(lastAction.data.notes);
						destroyFromArr(lastAction.data.events);
					case SELECT_NOTE:
					default:
				}
			}
		}
	}

	function undo()
	{
		if (isMovingNotes || currentUndo >= undoActions.length)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
			return;
		}

		var action:UndoStruct = undoActions[currentUndo];
		switch (action.action)
		{
			case ADD_NOTE:
				actionRemoveNotes(action.data.notes, action.data.events);

			case DELETE_NOTE:
				actionPushNotes(action.data.notes, action.data.events);

			case MOVE_NOTE:
				actionRemoveNotes(action.data.movedNotes, action.data.movedEvents);
				actionPushNotes(action.data.originalNotes, action.data.originalEvents);
				onSelectNote();

			case SELECT_NOTE:
				resetSelectedNotes();
				selectedNotes = action.data.old;
				if (lockedEvents)
					selectedNotes = selectedNotes.filter((note:MetaNote) -> !note.isEvent);
				onSelectNote();
		}
		showOutput(chartPhrase('messages.undo_action', 'Undo #{1}: {2}', [currentUndo + 1, action.action]));
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		currentUndo++;
	}

	function redo()
	{
		if (isMovingNotes || currentUndo < 1)
		{
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.4);
			return;
		}

		currentUndo--;
		var action:UndoStruct = undoActions[currentUndo];
		switch (action.action)
		{
			case ADD_NOTE:
				actionPushNotes(action.data.notes, action.data.events);

			case DELETE_NOTE:
				actionRemoveNotes(action.data.notes, action.data.events);

			case MOVE_NOTE:
				actionRemoveNotes(action.data.originalNotes, action.data.originalEvents);
				actionPushNotes(action.data.movedNotes, action.data.movedEvents);
				onSelectNote();

			case SELECT_NOTE:
				resetSelectedNotes();
				selectedNotes = action.data.current;
				if (lockedEvents)
					selectedNotes = selectedNotes.filter((note:MetaNote) -> !note.isEvent);
				onSelectNote();
		}
		showOutput(chartPhrase('messages.redo_action', 'Redo #{1}: {2}', [currentUndo + 1, action.action]));
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
	}

	function actionPushNotes(dataNotes:Array<MetaNote>, dataEvents:Array<EventMetaNote>)
	{
		resetSelectedNotes();
		if (dataNotes != null && dataNotes.length > 0)
		{
			for (note in dataNotes)
			{
				if (note != null)
				{
					notes.push(note);
					selectedNotes.push(note);
					note.songData[0] = note.strumTime;
					note.songData[1] = note.chartNoteData;
				}
			}
			notes.sort(PlayState.sortByTime);
		}
		if (dataEvents != null && dataEvents.length > 0)
		{
			for (event in dataEvents)
			{
				if (event != null)
				{
					events.push(event);
					selectedNotes.push(event);
					event.songData[0] = event.strumTime;
				}
			}
			events.sort(PlayState.sortByTime);
		}
		softReloadNotes();
	}

	function actionRemoveNotes(dataNotes:Array<MetaNote>, dataEvents:Array<EventMetaNote>)
	{
		if (dataNotes != null && dataNotes.length > 0)
		{
			for (note in dataNotes)
			{
				if (note != null)
				{
					notes.remove(note);
					selectedNotes.remove(note);

					if (note.exists)
					{
						note.colorTransform.redMultiplier = note.colorTransform.greenMultiplier = note.colorTransform.blueMultiplier = 1;
						if (note.animation.curAnim != null)
							note.animation.curAnim.curFrame = 0;
					}
				}
			}
		}
		if (dataEvents != null && dataEvents.length > 0)
		{
			for (event in dataEvents)
			{
				if (event != null)
				{
					trace(events.remove(event));
					selectedNotes.remove(event);

					if (event.exists)
					{
						event.colorTransform.redMultiplier = event.colorTransform.greenMultiplier = event.colorTransform.blueMultiplier = 1;
						if (event.animation.curAnim != null)
							event.animation.curAnim.curFrame = 0;
					}
				}
			}
		}
		softReloadNotes();
	}

	function actionReplaceNotes(oldNote:MetaNote, newNote:MetaNote)
	{
		for (act in undoActions)
		{
			for (field in Reflect.fields(act.data))
			{
				var fld:Array<MetaNote> = cast Reflect.field(act.data, field);
				if (fld != null && fld.length > 0)
					for (num => actNote in fld)
						if (actNote == oldNote)
							fld[num] = newNote;
			}
		}
	}

	var waveformPeakBuffer:Float32Array;
	static inline final MAX_WAVEFORM_BITMAP_HEIGHT:Int = 4096;

	var waveformCaches:Map<WaveformTarget, WaveformCache> = new Map();
	var waveformRetryPending:Bool = false;
	var waveformRetryTimer:Float = 0;

	function createWaveformSprite(target:WaveformTarget):FlxSprite
	{
		var sprite = new FlxSprite().makeGraphic(1, 1, 0x00FFFFFF);
		sprite.scrollFactor.x = 0;
		sprite.visible = false;
		waveformSprites.set(target, sprite);
		add(sprite);
		return sprite;
	}

	function setWaveformColor(value:String):Void
	{
		var color = CoolUtil.colorFromString(value);
		for (sprite in waveformSprites)
			sprite.color = color;
	}

	function updateWaveform()
	{
		try
		{
			updateWaveformUnsafe();
		}
		catch (e:Dynamic)
		{
			hideWaveforms();
		}
	}

	function updateWaveformUnsafe():Void
	{
		if (!waveformEnabled || waveformSprite == null || gridBg == null || cachedSectionTimes == null || curSec < 0
			|| curSec + 1 >= cachedSectionTimes.length)
		{
			hideWaveforms();
			return;
		}

		var displayHeight:Int = Std.int(gridBg.height);
		if (displayHeight < 1)
		{
			hideWaveforms();
			return;
		}
		var bitmapHeight:Int = Std.int(Math.min(displayHeight, MAX_WAVEFORM_BITMAP_HEIGHT));
		var startTime:Float = cachedSectionTimes[curSec] - Conductor.offset;
		var endTime:Float = cachedSectionTimes[curSec + 1] - Conductor.offset;
		waveformRetryPending = false;
		for (target => sprite in waveformSprites)
		{
			if (waveformTargets.indexOf(target) < 0)
			{
				sprite.visible = false;
				continue;
			}
			renderWaveform(target, sprite, startTime, endTime, bitmapHeight, displayHeight);
		}
	}

	function hideWaveforms():Void
		for (sprite in waveformSprites)
			sprite.visible = false;

	function renderWaveform(target:WaveformTarget, sprite:FlxSprite, startTime:Float, endTime:Float,
		bitmapHeight:Int, displayHeight:Int):Void
	{
		var sound:FlxSound = switch (target)
		{
			case INST: FlxG.sound.music;
			case PLAYER: vocals;
			case OPPONENT: opponentVocals;
			default: null;
		}
		@:privateAccess var baseSound:Sound = sound != null ? sound._sound : null;
		var buffer:AudioBuffer = AssetLoader.analyzerBuffer(baseSound);
		if (buffer == null || buffer.data == null)
		{
			if (sound != null)
				waveformRetryPending = true;
			sprite.visible = false;
			return;
		}

		var bytes:Bytes = buffer.data.toBytes();
		if (bytes == null || bytes.length < 2)
		{
			sprite.visible = false;
			return;
		}

		var noteGridX:Float = gridBg.x + (SHOW_EVENT_COLUMN ? GRID_SIZE : 0);
		var isGeneralVoices:Bool = target == PLAYER && waveformGeneralVoices;
		var width:Int = (target == INST || isGeneralVoices) ? GRID_SIZE * GRID_COLUMNS_PER_PLAYER * GRID_PLAYERS : GRID_SIZE * GRID_COLUMNS_PER_PLAYER;
		var laneOffset:Int = target == PLAYER && !isGeneralVoices ? GRID_COLUMNS_PER_PLAYER : 0;
		sprite.x = noteGridX + GRID_SIZE * laneOffset;
		sprite.y = gridBg.y;
		if (width < 1)
		{
			sprite.visible = false;
			return;
		}

		var khz:Float = buffer.sampleRate / 1000;
		var bytesPerFrame:Int = buffer.channels * 2;
		var frameCount:Int = Std.int(bytes.length / bytesPerFrame);
		var startIndex:Int = Std.int(Math.max(0, startTime * khz));
		var endIndex:Int = Std.int(Math.min(frameCount, Math.ceil(endTime * khz)));
		var cache:WaveformCache = waveformCaches.get(target);
		if (cache == null || cache.buffer != buffer || cache.start != startIndex || cache.end != endIndex || cache.rows != bitmapHeight)
		{
			var data = waveformData(buffer, bytes, startTime, endTime, 1, [[[], []], [[], []]], bitmapHeight);
			cache = {buffer: buffer, start: startIndex, end: endIndex, rows: bitmapHeight, data: data};
			waveformCaches.set(target, cache);
		}

		var pixels = sprite.pixels;
		if (pixels == null || pixels.width != width || pixels.height != bitmapHeight)
		{
			sprite.makeGraphic(width, bitmapHeight, 0x00FFFFFF, true);
			pixels = sprite.pixels;
		}
		if (pixels == null)
		{
			sprite.visible = false;
			return;
		}
		sprite.setGraphicSize(width, displayHeight);
		sprite.updateHitbox();
		pixels.fillRect(new Rectangle(0, 0, width, bitmapHeight), 0x00FFFFFF);

		var halfWidth:Float = width * 0.5;
		var amplitude:Float = halfWidth / 1.12;
		var data = cache.data;
		var leftLength:Int = Std.int(Math.max(data[0][0].length, data[0][1].length));
		var rightLength:Int = Std.int(Math.max(data[1][0].length, data[1][1].length));
		var length:Int = Std.int(Math.max(leftLength, rightLength));
		for (index in 0...length)
		{
			var lmin:Float = FlxMath.bound((index < data[0][0].length ? data[0][0][index] : 0) * amplitude, -halfWidth, halfWidth);
			var lmax:Float = FlxMath.bound((index < data[0][1].length ? data[0][1][index] : 0) * amplitude, -halfWidth, halfWidth);
			var rmin:Float = FlxMath.bound((index < data[1][0].length ? data[1][0][index] : 0) * amplitude, -halfWidth, halfWidth);
			var rmax:Float = FlxMath.bound((index < data[1][1].length ? data[1][1][index] : 0) * amplitude, -halfWidth, halfWidth);
			var left:Float = halfWidth - (lmin + rmin) * 0.5;
			var right:Float = halfWidth + (lmax + rmax) * 0.5;
			pixels.fillRect(new Rectangle(Std.int(left), index, Math.max(1, Std.int(right - left)), 1), FlxColor.WHITE);
		}
		// BitmapData changes are CPU-side until Flixel uploads the texture again.
		sprite.dirty = true;
		sprite.visible = true;
	}

	function waveformData(buffer:AudioBuffer, bytes:Bytes, time:Float, endTime:Float, multiply:Float = 1, ?array:Array<Array<Array<Float>>>,
			?steps:Float):Array<Array<Array<Float>>>
	{
		if (buffer == null || buffer.data == null || bytes == null || bytes.length < 2 || buffer.sampleRate <= 0 || buffer.channels <= 0
			|| Math.isNaN(time) || Math.isNaN(endTime) || endTime <= time)
			return [[[0], [0]], [[0], [0]]];

		var khz:Float = (buffer.sampleRate / 1000);
		var channels:Int = buffer.channels;
		var bytesPerFrame:Int = channels * 2;
		var frameCount:Int = Std.int(bytes.length / bytesPerFrame);

		var index:Int = Std.int(Math.max(0, time * khz));
		var endIndex:Int = Std.int(Math.min(frameCount, Math.ceil(endTime * khz)));
		if (index >= endIndex)
			return array != null ? array : [[[0], [0]], [[0], [0]]];

		var maxRows:Int = Std.int(Math.max(1, steps == null ? 1280 : steps));
		if (array == null)
			array = [[[], []], [[], []]];
		var required:Int = (maxRows + 1) * NativeAudio.OUTPUT_STRIDE;
		if (waveformPeakBuffer == null || waveformPeakBuffer.length < required)
			waveformPeakBuffer = new Float32Array(required);
		var rowCount:Int = NativeAudio.waveformPeaks(bytes, channels, index, endIndex,
			maxRows, multiply, waveformPeakBuffer);
		for (row in 0...rowCount)
		{
			var offset:Int = row * NativeAudio.OUTPUT_STRIDE;
			array[0][0].push(waveformPeakBuffer[offset]);
			array[0][1].push(waveformPeakBuffer[offset + 1]);
			array[1][0].push(waveformPeakBuffer[offset + 2]);
			array[1][1].push(waveformPeakBuffer[offset + 3]);
		}
		return array;
	}
}

