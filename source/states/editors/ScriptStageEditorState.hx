package states.editors;

import backend.AssetLoader;
import backend.StageData;
import backend.StageData.StageFile;
import backend.ui.PsychUIButton;
import backend.ui.PsychUIInputText;
import backend.ui.PsychUINumericStepper;
import backend.ui.PsychUISlider;
import flixel.FlxBasic;
import flixel.group.FlxGroup.FlxTypedGroup;
import objects.Character;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.net.FileReference;
import openfl.net.FileFilter;
import openfl.utils.AssetType;
import states.editors.content.StageScriptPanel;
import states.editors.content.StageScriptSources;
import states.editors.content.StageLuaPreview;
import states.editors.content.StagePreviewHost;
import states.stages.*;
import openfl.display.Sprite;

class ScriptStageEditorState extends MusicBeatState
{
	public var camGame:FlxCamera;
	public var camHUD:FlxCamera;
	public var camOther:FlxCamera;
	var camScript:FlxCamera;
	var camEditor:FlxCamera;
	var stageName:String;
	var stageData:StageFile;
	var nameInput:PsychUIInputText;
	var status:FlxText;
	var exportFile:FileReference;
	var scriptPanel:StageScriptPanel;
	var exportingLanguage:String;
	var exportingCode:String;
	var discardCountdown:Float = 0;
	var importFile:FileReference;
	var importLanguage:String;
	var stageChosen:Bool;
	var autoLoadScripts:Bool;
	var stageDropdown:PsychUIDropDownMenu;
	var scriptSources:Map<String, String>;
	var importPath:String;
	var luaPreview:StageLuaPreview;
	var previewHost:StagePreviewHost;
	var oldSystemCursor:Bool;
	var panelHost:Sprite;
	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;
	public var boyfriend:Character;
	public var dad:Character;
	public var gf:Character;
	public var songName:String = '';
	public var unspawnNotes:Array<objects.Note> = [];
	public var defaultCamZoom:Float = 1;
	public var previewSong(get, never):backend.Song.SwagSong;
	function get_previewSong():backend.Song.SwagSong return previewHost.song;
	public var previewStageName(get, never):String;
	function get_previewStageName():String return stageName;
	var previewBpm:Float = 100;
	var previewBeat:Int = 0;
	var previewStep:Int = 0;
	var previewSection:Int = 0;
	var previewPosition:Float = 0;
	var previewDuration:Float = 60000;
	var previewPlaying:Bool = true;
	var previewAudio:FlxSound;
	var pausedMenuMusic:Bool = false;
	var timelineSlider:PsychUISlider;
	var timelineLabel:FlxText;
	var timelineSongInput:PsychUIInputText;
	var timelinePlayButton:PsychUIButton;
	var timelineRefresh:Float = 0;
	var pendingSeek:Bool = false;
	var pausedForSeek:Bool = false;
	var seekDelay:Float = 0;
	var previewChanges:Array<backend.Conductor.BPMChangeEvent> = [];
	var hasPreviewChart:Bool = false;
	var cameraBaseZoom:Float = 1;
	var characterSelectors:Map<String, PsychUIDropDownMenu> = [];
	var previewEvents:Array<{time:Float, name:String, value1:String, value2:String}> = [];
	var previewEventIndex:Int = 0;
	var previousBpm:Float;
	var previousSongPosition:Float;
	var previousBpmChanges:Array<backend.Conductor.BPMChangeEvent>;
	var replayTarget:Float = -1;

	public function new(stageName:String = 'stage', ?stageData:StageFile, autoLoadScripts:Bool = true, ?scriptSources:Map<String, String>)
	{
		super();
		this.stageName = stageName;
		this.stageData = stageData;
		stageChosen = stageData != null;
		this.autoLoadScripts = autoLoadScripts;
		this.scriptSources = scriptSources;
	}

	override function create():Void
	{
		previousBpm = Conductor.bpm;
		previousSongPosition = Conductor.songPosition;
		previousBpmChanges = Conductor.bpmChangeMap;
		camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camOther = new FlxCamera();
		camScript = new FlxCamera();
		camEditor = new FlxCamera();
		for (camera in [camHUD, camOther, camScript, camEditor])
		{
			camera.bgColor.alpha = 0;
			FlxG.cameras.add(camera, false);
		}
		if (stageData == null) stageData = StageData.getStageFile(stageName);
		Paths.setCurrentLevel(stageData.directory != null && stageData.directory.length > 0 ? stageData.directory : 'shared');
		createPreview();
		previewHost = new StagePreviewHost(this, stageName);
		createEditorUI();
		FlxG.mouse.visible = true;
		oldSystemCursor = FlxG.mouse.useSystemCursor;
		FlxG.mouse.useSystemCursor = true;
		super.create();
		scriptPanel = new StageScriptPanel(stageName, autoLoadScripts && stageChosen, scriptSources);
		scriptPanel.onExport = exportScript;
		scriptPanel.onImport = importScript;
		scriptPanel.onPreview = updateScriptPreview;
		syncCharacterScripts();
		panelHost = new Sprite();
		panelHost.addChild(scriptPanel);
		FlxG.game.addChild(panelHost);
		updatePanelScale();
		if (songName.length > 0) loadTimelineSong(songName);
		trace('[ScriptStageEditor] panel created stage=$stageName chosen=$stageChosen mod=${Mods.currentModDirectory}');
	}

	function updatePanelScale():Void
	{
		if (panelHost == null) return;
		panelHost.scaleX = FlxG.scaleMode.scale.x;
		panelHost.scaleY = FlxG.scaleMode.scale.y;
	}

	function updateScriptPreview(language:String, code:String):Void
	{
		var target = previewPosition;
		if (previewAudio != null && previewAudio.playing) {
			previewAudio.pause();
			pausedForSeek = true;
		}
		previewPosition = 0;
		previewStep = previewBeat = previewSection = 0;
		previewEventIndex = 0;
		syncPreviewClock();
		if (luaPreview != null) {
			remove(luaPreview.behind, true); remove(luaPreview.front, true);
			luaPreview.destroy(); luaPreview = null;
		}
		previewHost.resetPreview();
		var candidate = new StageLuaPreview(camGame, camHUD, camOther, previewHost.game);
		var oldInstance = PlayState.instance;
		var oldSong = PlayState.SONG;
		var oldStory = PlayState.isStoryMode;
		PlayState.instance = previewHost.game;
		PlayState.SONG = previewHost.song;
		PlayState.isStoryMode = false;
		var succeeded = true;
		var failedFile = '';
		try {
			for (source in scriptPanel.sources()) {
				failedFile = source.name;
				var ext = haxe.io.Path.extension(source.name).toLowerCase();
				if (!(ext == 'lua' ? candidate.run(source.code, source.name) : candidate.runHScript(source.code, source.name))) {
					succeeded = false; break;
				}
			}
			if (succeeded) { candidate.start(); succeeded = candidate.error == null; }
		} catch (e:Dynamic) { succeeded = false; trace('[ScriptStageEditor] preview exception: $e'); }
		PlayState.instance = oldInstance;
		PlayState.SONG = oldSong;
		PlayState.isStoryMode = oldStory;
		if (!succeeded)
		{
			trace('[ScriptStageEditor] Lua preview failed: ${candidate.error}');
			scriptPanel.report('$failedFile: ${candidate.error != null ? candidate.error : "execution failed"}');
			candidate.destroy();
			previewHost.resetPreview();
			previewPosition = target;
			replayTarget = -1;
			syncPreviewClock();
			if (pausedForSeek && previewAudio != null && previewPlaying) previewAudio.play();
			pausedForSeek = false;
			return;
		}
		luaPreview = candidate;
		if (Math.isFinite(previewHost.game.defaultCamZoom) && previewHost.game.defaultCamZoom > 0)
			cameraBaseZoom = previewHost.game.defaultCamZoom;
		candidate.behind.cameras = [camGame]; candidate.front.cameras = [camGame];
		var index = members.indexOf(gfGroup);
		if (index < 0) index = 0;
		insert(index, candidate.behind);
		add(candidate.front);
		candidate.syncDisplay();
		replayTarget = target;
		dispatchPreviewEvents(0);
		trace('[ScriptStageEditor] Lua preview applied behind=${candidate.behind.length} front=${candidate.front.length}');
		scriptPanel.report('Preview: ${scriptPanel.sources().length} script(s) loaded.');
	}

	function createPreview():Void
	{
		var oldSong = PlayState.SONG;
		var oldStory = PlayState.isStoryMode;
		var previewSong:Dynamic = oldSong != null && oldSong.stage == stageName ? haxe.Json.parse(haxe.Json.stringify(oldSong)) : {};
		if (previewSong.song == null) previewSong.song = '';
		previewSong.stage = stageName;
		PlayState.SONG = cast previewSong;
		PlayState.isStoryMode = false;
		songName = Paths.formatToSongPath(previewSong.song);
		defaultCamZoom = stageData.defaultZoom;
		gfGroup = new FlxSpriteGroup(stageData.girlfriend[0], stageData.girlfriend[1]);
		dadGroup = new FlxSpriteGroup(stageData.opponent[0], stageData.opponent[1]);
		boyfriendGroup = new FlxSpriteGroup(stageData.boyfriend[0], stageData.boyfriend[1]);
		gfGroup.scrollFactor.set(0.95, 0.95);
		gfGroup.cameras = dadGroup.cameras = boyfriendGroup.cameras = [camGame];
		try createNativeStage() catch (error:Dynamic) trace('[ScriptStageEditor] native stage $stageName create failed: $error');
		var meta:Dynamic = stageData._editorMeta;
		var gfId:String = meta != null && meta.gf != null ? meta.gf : (previewSong.gfVersion != null && previewSong.gfVersion != '' ? previewSong.gfVersion : 'gf');
		var dadId:String = meta != null && meta.dad != null ? meta.dad : (previewSong.player2 != null ? previewSong.player2 : defaultOpponent(stageName));
		var bfId:String = meta != null && meta.boyfriend != null ? meta.boyfriend : (previewSong.player1 != null ? previewSong.player1 : defaultPlayer(stageName));
		trace('[ScriptStageEditor] preview stage=$stageName jsonObjects=${stageData.objects == null ? 0 : stageData.objects.length} gf=$gfId dad=$dadId bf=$bfId');
		gf = gfId == 'none' ? null : new Character(0, 0, gfId);
		dad = dadId == 'none' ? null : new Character(0, 0, dadId);
		boyfriend = bfId == 'none' ? null : new Character(0, 0, bfId, true);
		if (gf != null) {
			gf.setPosition(gf.positionArray[0], gf.positionArray[1]);
			gf.visible = !stageData.hide_girlfriend;
			gfGroup.add(gf);
			gf.scrollFactor.set(0.95, 0.95);
		}
		if (dad != null) { dad.setPosition(dad.positionArray[0], dad.positionArray[1]); dadGroup.add(dad); }
		if (boyfriend != null) { boyfriend.setPosition(boyfriend.positionArray[0], boyfriend.positionArray[1]); boyfriendGroup.add(boyfriend); }
		if (dad != null && dad.curCharacter.startsWith('gf')) {
			dad.setPosition(stageData.girlfriend[0] + dad.positionArray[0], stageData.girlfriend[1] + dad.positionArray[1]);
			dad.scrollFactor.set(0.95, 0.95);
			if (gf != null) gf.visible = false;
		}
		var objects = StageData.addObjectsToState(stageData.objects == null ? [] : stageData.objects, gfGroup, dadGroup, boyfriendGroup, this, true);
		for (name => object in objects) if (!StageData.reservedNames.contains(name)) variables.set(name, object);
		if (!objects.exists('gf')) add(gfGroup);
		if (!objects.exists('dad')) add(dadGroup);
		if (!objects.exists('boyfriend')) add(boyfriendGroup);
		for (stage in stages)
			try stage.createPost() catch (error:Dynamic) trace('[ScriptStageEditor] native stage $stageName createPost failed: $error');
		PlayState.SONG = oldSong;
		PlayState.isStoryMode = oldStory;
		camGame.zoom = stageData.defaultZoom;
		cameraBaseZoom = camGame.zoom;
		var centerX:Float = 0;
		var centerY:Float = 0;
		var count = 0;
		for (character in [gf, dad, boyfriend]) if (character != null && character.visible) {
			var midpoint = character.getMidpoint();
			centerX += midpoint.x; centerY += midpoint.y; count++;
			midpoint.put();
		}
		if (count > 0) camGame.scroll.set(centerX / count - FlxG.width / 2, centerY / count - FlxG.height / 2);
	}

	function createNativeStage():Void
	{
		trace('[ScriptStageEditor] create native stage=$stageName');
		switch (stageName)
		{
			case 'stage': new StageWeek1();
			case 'spooky': new Spooky();
			case 'philly': new Philly();
			case 'limo': new Limo();
			case 'mall': new Mall();
			case 'mallEvil': new MallEvil();
			case 'school': new School();
			case 'schoolEvil': new SchoolEvil();
			case 'tank': new Tank();
			case 'phillyStreets': new PhillyStreets();
			case 'phillyBlazin': new PhillyBlazin();
			default: trace('[ScriptStageEditor] no native stage class; JSON objects only');
		}
	}

	function defaultOpponent(stage:String):String return switch (stage) {
		case 'spooky': 'spooky'; case 'philly': 'pico'; case 'limo': 'mom';
		case 'mall': 'parents-christmas'; case 'mallEvil': 'monster-christmas';
		case 'school': 'senpai'; case 'schoolEvil': 'spirit'; case 'tank': 'tankman';
		case 'phillyStreets': 'darnell'; case 'phillyBlazin': 'darnell-blazin'; default: 'dad';
	};
	function defaultPlayer(stage:String):String return switch (stage) {
		case 'school' | 'schoolEvil': 'bf-pixel'; case 'phillyStreets' | 'phillyBlazin': 'pico-playable'; default: 'bf';
	};

	function createEditorUI():Void
	{
		var bar = new FlxSprite().makeGraphic(FlxG.width, 118, 0xEE20242D);
		bar.scrollFactor.set();
		bar.cameras = [camEditor];
		add(bar);
		var title = new FlxText(12, 5, 300, 'SCRIPT STAGE EDITOR', 16);
		title.cameras = [camEditor];
		add(title);
		nameInput = new PsychUIInputText(12, 35, 200, stageName, 12);
		nameInput.cameras = [camEditor];
		add(nameInput);
		addButton(225, 'Import JSON', browseStage);
		addButton(315, 'Export', exportStage);
		var stages = currentModStages();
		if (stages.length > 0)
		{
			stageDropdown = new PsychUIDropDownMenu(410, 35, stages, function(_, selected) {
				nameInput.text = selected;
				importStage();
			}, 160);
			stageDropdown.cameras = [camEditor];
			stageDropdown.selectedLabel = stageChosen && autoLoadScripts ? stageName : '';
			add(stageDropdown);
		}
		status = new FlxText(stages.length > 0 ? 580 : 410, 37, FlxG.width - (stages.length > 0 ? 590 : 420),
			stageChosen ? 'I/J/K/L: camera  Q/E: zoom' : 'Select a stage or import JSON.', 12);
		if (stageChosen && stages.length > 0 && stages.indexOf(stageName) >= 0 && stageData.objects == null && this.stages.length == 0)
			status.text = 'No JSON objects; loading Lua stage preview.';
		status.cameras = [camEditor];
		add(status);
		addCharacterSelectors();
		var bpmLabel = new FlxText(650, 70, 40, 'BPM', 12);
		bpmLabel.cameras = [camEditor]; add(bpmLabel);
		var bpmInput = new PsychUINumericStepper(690, 75, 1, 100, 30, 300, 0, 82);
		bpmInput.cameras = [camEditor];
		bpmInput.onValueChange = function() { previewBpm = bpmInput.value; previewHost.song.bpm = previewBpm; };
		add(bpmInput);
		createTimelineUI();
	}

	function createTimelineUI():Void
	{
		var y = FlxG.height - 54;
		var background = new FlxSprite(0, y - 5).makeGraphic(FlxG.width, 59, 0xEE20242D);
		background.cameras = [camEditor]; add(background);
		timelineSongInput = new PsychUIDropDownMenu(10, y + 10, availableSongs(), function(_, selected) loadTimelineSong(selected), 150);
		timelineSongInput.cameras = [camEditor]; add(timelineSongInput);
		var load = new PsychUIButton(170, y + 10, 'Load song', function() loadTimelineSong(timelineSongInput.text), 80, 22);
		load.cameras = [camEditor]; add(load);
		timelinePlayButton = new PsychUIButton(258, y + 10, 'Pause', toggleTimeline, 70, 22);
		timelinePlayButton.cameras = [camEditor]; add(timelinePlayButton);
		timelineSlider = new PsychUISlider(345, y + 17, function(value) {
			if (timelineSlider != null && timelineSlider.movingHandle && previewAudio != null && previewAudio.playing) {
				previewAudio.pause(); pausedForSeek = true;
			}
			previewPosition = value;
			if (previewAudio != null) previewAudio.time = Math.min(value, previewAudio.length);
			pendingSeek = true; seekDelay = 0.2;
		}, 0, 0, previewDuration, Math.max(100, FlxG.width - 510));
		timelineSlider.decimals = 0;
		timelineSlider.cameras = [camEditor]; add(timelineSlider);
		timelineLabel = new FlxText(FlxG.width - 150, y + 8, 145, '', 12);
		timelineLabel.cameras = [camEditor]; add(timelineLabel);
		refreshTimeline();
	}

	function availableSongs():Array<String>
	{
		var songs:Array<String> = [];
		var directories = ['assets/songs/', 'assets/shared/data/'];
		#if MODS_ALLOWED
		for (directory in Mods.directoriesWithFile(Paths.getSharedPath(), 'data/')) directories.push(directory);
		for (directory in Mods.directoriesWithFile('assets/', 'songs/')) directories.push(directory);
		#end
		for (directory in directories)
			for (name in Paths.readDirectory(directory)) {
				var path = haxe.io.Path.join([directory, name]);
				if (Paths.safeModIsDirectory(path) && name.length > 0 && !songs.contains(name)) songs.push(name);
			}
		songs.sort(Reflect.compare);
		return songs;
	}

	function loadTimelineSong(name:String):Void
	{
		name = Paths.formatToSongPath(name.trim());
		if (name.length == 0) { status.text = 'Enter a song name; the static timeline remains available.'; return; }
		var sound:FlxSound = null;
		try {
			var audio = Paths.inst(name);
			if (audio != null) sound = new FlxSound().load(audio);
		} catch (e:Dynamic) trace('[ScriptStageEditor] audio: $e');
		if (sound == null || sound.length <= 0) {
			if (sound != null) sound.destroy();
			status.text = 'Song audio not found: $name. Using static timeline.';
			return;
		}
		if (previewAudio != null) { FlxG.sound.list.remove(previewAudio); previewAudio.destroy(); }
		else if (FlxG.sound.music != null && FlxG.sound.music.playing) { pausedMenuMusic = true; FlxG.sound.music.pause(); }
		previewAudio = sound;
		FlxG.sound.list.add(previewAudio);
		previewDuration = sound.length;
		previewPosition = 0; previewStep = 0; previewBeat = 0; previewSection = 0;
		previewChanges = [];
		previewEvents = [];
		hasPreviewChart = false;
		previewHost.song.notes = [{sectionNotes: [], sectionBeats: 4, mustHitSection: true}];
		previewHost.song.events = [];
		previewHost.song.song = name;
		try {
			var chart = backend.Song.loadFromJson(name, name);
			if (chart != null && Math.isFinite(chart.bpm) && chart.bpm > 0) {
				previewBpm = chart.bpm;
				previewHost.song.bpm = chart.bpm;
				previewHost.song.notes = chart.notes;
				previewHost.song.events = chart.events;
				previewHost.song.song = chart.song;
				if (chart.events != null) for (entry in chart.events) {
					if (entry == null || entry.length < 2 || entry[1] == null) continue;
					var time = Std.parseFloat(Std.string(entry[0]));
					if (!Math.isFinite(time)) continue;
					for (item in (cast entry[1]:Array<Dynamic>)) if (item != null && item.length > 0)
						previewEvents.push({time: time + ClientPrefs.data.noteOffset, name: Std.string(item[0]),
							value1: item.length > 1 && item[1] != null ? Std.string(item[1]) : '',
							value2: item.length > 2 && item[2] != null ? Std.string(item[2]) : ''});
				}
				previewEvents.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : 0));
				for (role => id in ['gf' => chart.gfVersion, 'dad' => chart.player2, 'boyfriend' => chart.player1])
					if (id != null && id.length > 0) selectPreviewCharacter(role, id);
				syncCharacterScripts();
				previewChanges = Conductor.buildBPMChanges(chart);
				hasPreviewChart = true;
			}
		} catch (error:Dynamic) trace('[ScriptStageEditor] chart preview: $error');
		timelineSongInput.text = name;
		timelineSlider.max = previewDuration;
		if (previewPlaying) previewAudio.play();
		pendingSeek = true; seekDelay = 0;
		status.text = 'Timeline: $name';
		refreshTimeline();
	}

	function toggleTimeline():Void
	{
		previewPlaying = !previewPlaying;
		timelinePlayButton.label = previewPlaying ? 'Pause' : 'Play';
		if (previewAudio != null) {
			if (previewPlaying && !pendingSeek && replayTarget < 0) previewAudio.play(); else previewAudio.pause();
		}
	}

	function refreshTimeline():Void
	{
		if (timelineSlider == null) return;
		if (!timelineSlider.movingHandle) timelineSlider.value = previewPosition;
		timelineLabel.text = '${formatTimelineTime(previewPosition)} / ${formatTimelineTime(previewDuration)}\nBeat $previewBeat';
	}

	function formatTimelineTime(ms:Float):String
	{
		var seconds = Std.int(Math.max(0, ms) / 1000);
		return Std.int(seconds / 60) + ':' + StringTools.lpad(Std.string(seconds % 60), '0', 2);
	}

	function currentModStages():Array<String>
	{
		var result:Array<String> = [];
		for (entry in Mods.mergeAllTextsNamed('data/stageList.txt'))
		{
			var name = entry.trim();
			if (name.length > 0 && !result.contains(name)) result.push(name);
		}
		for (name in ['stage', 'spooky', 'philly', 'limo', 'mall', 'mallEvil', 'school', 'schoolEvil', 'tank', 'phillyStreets', 'phillyBlazin'])
			if (!result.contains(name)) result.push(name);
		for (name in Mods.listPackContentIds('stages'))
			if (!result.contains(name)) result.push(name);
		#if MODS_ALLOWED
		if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
			for (directory in Mods.getModPathCandidates(Mods.currentModDirectory, 'stages/'))
				for (file in Paths.readDirectory(directory))
				{
					var path = haxe.io.Path.join([directory, file]);
					if (Paths.safeModIsDirectory(path))
					{
						if (AssetLoader.exists(haxe.io.Path.join([path, 'stage.json']), AssetType.TEXT) && !result.contains(file))
							result.push(file);
					}
					else if (file.toLowerCase().endsWith('.json') && !file.toLowerCase().startsWith('readme.'))
					{
						var name = file.substr(0, file.length - 5);
						if (!result.contains(name)) result.push(name);
					}
				}
		#end
		result.sort(Reflect.compare);
		trace('[ScriptStageEditor] stage list mod=${Mods.currentModDirectory} count=${result.length}');
		return result;
	}

	function addCharacterSelectors():Void
	{
		var characters:Array<String> = [];
		for (entry in Mods.mergeAllTextsNamed('data/characterList.txt'))
		{
			var name = entry.trim();
			if (name.length > 0 && !name.endsWith('-dead') && !name.endsWith('-death') && !characters.contains(name)) characters.push(name);
		}
		for (name in Mods.listPackContentIds('characters'))
			if (!name.endsWith('-dead') && !name.endsWith('-death') && !characters.contains(name)) characters.push(name);
		for (name in [gf != null ? gf.curCharacter : 'none', dad != null ? dad.curCharacter : 'none', boyfriend != null ? boyfriend.curCharacter : 'none'])
			if (!characters.contains(name)) characters.push(name);
		characters.sort(Reflect.compare);
		characters.remove('none');
		characters.insert(0, 'none');
		addCharacterSelector('GF', 12, characters, stageData.hide_girlfriend || gf == null ? 'none' : gf.curCharacter, 'gf');
		addCharacterSelector('Dad', 220, characters, dad != null ? dad.curCharacter : 'none', 'dad');
		addCharacterSelector('BF', 428, characters, boyfriend != null ? boyfriend.curCharacter : 'none', 'boyfriend');
	}

	function addCharacterSelector(label:String, x:Float, names:Array<String>, selected:String, role:String):Void
	{
		var title = new FlxText(x, 70, 42, label, 12);
		title.cameras = [camEditor]; add(title);
		var dropdown = new PsychUIDropDownMenu(x + 42, 75, names, function(_, name) changePreviewCharacter(role, name), 155);
		dropdown.cameras = [camEditor];
		dropdown.selectedLabel = selected;
		characterSelectors.set(role, dropdown);
		add(dropdown);
	}

	function selectPreviewCharacter(role:String, name:String):Void
	{
		var dropdown = characterSelectors.get(role);
		if (dropdown != null) {
			if (!dropdown.list.contains(name)) dropdown.list = dropdown.list.concat([name]);
			dropdown.selectedLabel = name;
		}
		changePreviewCharacter(role, name, false);
	}

	function changePreviewCharacter(role:String, name:String, refreshScripts:Bool = true):Void
	{
		if (luaPreview != null) {
			remove(luaPreview.behind, true); remove(luaPreview.front, true);
			luaPreview.destroy(); luaPreview = null;
			previewHost.resetPreview();
		}
		var group = switch (role) { case 'gf': gfGroup; case 'dad': dadGroup; default: boyfriendGroup; };
		var previous = switch (role) { case 'gf': gf; case 'dad': dad; default: boyfriend; };
		if (previous != null) { group.remove(previous, true); previous.destroy(); }
		var character:Character = null;
		if (name != 'none')
		{
			character = new Character(0, 0, name, role == 'boyfriend');
			character.setPosition(character.positionArray[0], character.positionArray[1]);
			group.add(character);
			if (role == 'gf') character.scrollFactor.set(0.95, 0.95);
		}
		switch (role) { case 'gf': gf = character; case 'dad': dad = character; default: boyfriend = character; }
		if (dad != null && dad.curCharacter.startsWith('gf')) {
			dad.setPosition(stageData.girlfriend[0] + dad.positionArray[0], stageData.girlfriend[1] + dad.positionArray[1]);
			dad.scrollFactor.set(0.95, 0.95);
		}
		if (gf != null) gf.visible = !stageData.hide_girlfriend && (dad == null || !dad.curCharacter.startsWith('gf'));
		if (previewHost != null) previewHost.syncCharacters(this);
		if (refreshScripts && scriptPanel != null) { syncCharacterScripts(); updateScriptPreview('', ''); }
		trace('[ScriptStageEditor] preview character $role=$name');
	}

	function syncCharacterScripts():Void
	{
		if (scriptPanel != null) scriptPanel.updateCharacters([gf != null ? gf.curCharacter : null,
			dad != null ? dad.curCharacter : null, boyfriend != null ? boyfriend.curCharacter : null]);
	}

	function addButton(x:Float, label:String, callback:Void->Void):Void
	{
		var button = new PsychUIButton(x, 35, label, callback, 80, 22);
		button.cameras = [camEditor];
		add(button);
	}

	function checkedName():String
	{
		var name = StringTools.trim(nameInput.text);
		if (name.length == 0 || name == '.' || name == '..' || ~/[\\\/:*?"<>|\x00-\x1F]/.match(name))
		{
			status.text = 'Enter a valid stage file name.';
			return null;
		}
		return name;
	}

	function importStage():Void
	{
		if (scriptPanel != null && scriptPanel.hasChanges())
		{
			status.text = 'Export modified scripts before changing stage.';
			return;
		}
		var name = checkedName();
		if (name == null) return;
		var path = Paths.getPath('stages/$name.json', AssetType.TEXT, null, true);
		trace('[ScriptStageEditor] selected stage=$name json=$path mod=${Mods.currentModDirectory}');
		var raw = AssetLoader.loadText(path);
		if (raw == null || raw.length == 0)
		{
			status.text = 'Stage not found: $name.json';
			return;
		}
		var sources = Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0 ? StageScriptSources.forMod(Mods.currentModDirectory, name) : null;
		loadStageJson(name, raw, true, sources);
	}

	function loadStageJson(name:String, raw:String, loadScripts:Bool, ?sources:Map<String, String>):Void
	{
		try
		{
			var data:StageFile = cast jsonmod.Json.parse(Paths.stripBOM(raw));
			trace('[ScriptStageEditor] parsed stage=$name objects=${data == null || data.objects == null ? 0 : data.objects.length}');
			if (data == null || data.boyfriend == null || data.boyfriend.length < 2 || data.girlfriend == null
				|| data.girlfriend.length < 2 || data.opponent == null || data.opponent.length < 2)
				throw 'Missing character positions';
			FlxG.switchState(() -> new ScriptStageEditorState(name, data, loadScripts, sources));
		}
		catch (error:Dynamic)
			status.text = 'Invalid stage JSON: $error';
	}

	function browseStage():Void
	{
		if (scriptPanel != null && scriptPanel.hasChanges())
		{
			status.text = 'Export modified scripts before changing stage.';
			return;
		}
		browseFile(null);
	}

	function importScript(ext:String):Void
	{
		trace('[ScriptStageEditor] import script .$ext');
		browseFile(ext);
	}

	function browseFile(ext:String):Void
	{
		if (importFile != null) return;
		importLanguage = ext;
		importFile = new FileReference();
		importFile.addEventListener(Event.SELECT, onImportSelected);
		importFile.addEventListener(Event.COMPLETE, onImportComplete);
		importFile.addEventListener(Event.CANCEL, onImportCancelled);
		importFile.addEventListener(IOErrorEvent.IO_ERROR, onImportError);
		var suffix = ext == null ? 'json' : 'lua;*.hx';
		if (!importFile.browse([new FileFilter(ext == null ? 'Stage JSON' : 'Stage scripts', '*.$suffix')]))
		{
			clearImport();
			status.text = 'File picker is not available on this platform.';
		}
	}

	function onImportSelected(_:Event):Void
	{
		#if sys
		@:privateAccess importPath = importFile.__path;
		#end
		importFile.load();
	}

	function onImportComplete(_:Event):Void
	{
		var raw = importFile.data.toString();
		var name = importFile.name;
		var ext = importLanguage;
		var path = importPath;
		clearImport();
		if (ext == null)
		{
			var sources = StageScriptSources.forImportedJson(path, name);
			name = StageScriptSources.importedName(path, name);
			loadStageJson(name, raw, false, sources);
		}
		else if (!['lua', 'hx'].contains(haxe.io.Path.extension(name).toLowerCase()))
			status.text = 'Choose a Lua or HScript file.';
		else if (!scriptPanel.importCode(name, Paths.stripBOM(raw)))
			status.text = 'Export modified $name before replacing it.';
		else status.text = 'Imported $name.';
	}

	function onImportCancelled(_:Event):Void { clearImport(); status.text = 'Import cancelled.'; }
	function onImportError(event:IOErrorEvent):Void { var message = event.text; clearImport(); status.text = 'Import failed: $message'; }
	function clearImport():Void
	{
		if (importFile == null) return;
		importFile.removeEventListener(Event.SELECT, onImportSelected);
		importFile.removeEventListener(Event.COMPLETE, onImportComplete);
		importFile.removeEventListener(Event.CANCEL, onImportCancelled);
		importFile.removeEventListener(IOErrorEvent.IO_ERROR, onImportError);
		importFile = null;
		importLanguage = null;
		importPath = null;
	}

	function exportStage():Void
	{
		if (!stageChosen) { status.text = 'Select or import a stage first.'; return; }
		var name = checkedName();
		if (name == null || exportFile != null) return;
		var data = haxe.Json.stringify(stageData, '\t');
		#if mobile
		StorageUtil.saveContent('$name.json', data);
		#else
		exportFile = new FileReference();
		exportFile.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onExportFinished);
		exportFile.addEventListener(Event.CANCEL, onExportFinished);
		exportFile.addEventListener(IOErrorEvent.IO_ERROR, onExportError);
		exportFile.save(data, '$name.json');
		#end
	}

	function onExportFinished(event:Event):Void
	{
		var completed = event.type == (#if desktop Event.SELECT #else Event.COMPLETE #end);
		status.text = completed ? 'Stage exported.' : 'Export cancelled.';
		if (completed && exportingLanguage != null)
		{
			scriptPanel.markSaved(exportingLanguage, exportingCode);
			status.text = 'Script exported.';
		}
		clearExport();
	}

	function exportScript(fileName:String, code:String):Void
	{
		if (exportFile != null) return;
		#if mobile
		StorageUtil.saveContent(haxe.io.Path.withoutDirectory(fileName), code);
		status.text = 'Script export requested.';
		#else
		exportingLanguage = fileName;
		exportingCode = code;
		exportFile = new FileReference();
		exportFile.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onExportFinished);
		exportFile.addEventListener(Event.CANCEL, onExportFinished);
		exportFile.addEventListener(IOErrorEvent.IO_ERROR, onExportError);
		exportFile.save(code, haxe.io.Path.withoutDirectory(fileName));
		#end
	}

	function onExportError(event:IOErrorEvent):Void
	{
		status.text = 'Export failed: ${event.text}';
		clearExport();
	}

	function clearExport():Void
	{
		if (exportFile == null) return;
		exportFile.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onExportFinished);
		exportFile.removeEventListener(Event.CANCEL, onExportFinished);
		exportFile.removeEventListener(IOErrorEvent.IO_ERROR, onExportError);
		exportFile = null;
		exportingLanguage = null;
		exportingCode = null;
	}

	override function update(elapsed:Float):Void
	{
		syncPreviewClock();
		if (luaPreview != null && previewPlaying && !pendingSeek && replayTarget < 0)
			luaPreview.frame('onUpdate', elapsed, previewPosition, previewStep, previewBeat, previewSection, bpmAt(previewPosition));
		super.update(elapsed);
		updatePanelScale();
		if (discardCountdown > 0) discardCountdown -= elapsed;
		if (scriptPanel != null) scriptPanel.update(elapsed);
		updatePreviewBeat(elapsed);
		if (luaPreview != null && previewPlaying && !pendingSeek && replayTarget < 0)
			luaPreview.frame('onUpdatePost', elapsed, previewPosition, previewStep, previewBeat, previewSection, bpmAt(previewPosition));
		if (luaPreview != null && luaPreview.error != null && (previewPlaying || replayTarget >= 0)) {
			status.text = 'Preview stopped: ${luaPreview.error}';
			previewPlaying = false;
			replayTarget = -1;
			timelinePlayButton.label = 'Play';
			if (previewAudio != null) previewAudio.pause();
		}
		if (PsychUIInputText.focusOn != null) return;
		if (scriptPanel != null && scriptPanel.hasFocus()) return;
		if (controls.BACK #if android || FlxG.android.justReleased.BACK #end)
		{
			if (scriptPanel != null && scriptPanel.hasChanges() && discardCountdown <= 0)
			{
				status.text = 'Unsaved scripts: press Back again within 3 seconds to discard.';
				discardCountdown = 3;
				return;
			}
			MusicBeatState.switchStateFactory(() -> new MasterEditorMenu(), MasterEditorMenu);
			return;
		}
		var speed = 600 * elapsed / camGame.zoom;
		if (FlxG.keys.pressed.J) camGame.scroll.x -= speed;
		if (FlxG.keys.pressed.L) camGame.scroll.x += speed;
		if (FlxG.keys.pressed.I) camGame.scroll.y -= speed;
		if (FlxG.keys.pressed.K) camGame.scroll.y += speed;
		if (FlxG.keys.pressed.Q) cameraBaseZoom = Math.max(0.1, cameraBaseZoom - elapsed);
		if (FlxG.keys.pressed.E) cameraBaseZoom = Math.min(2, cameraBaseZoom + elapsed);
	}

	function updatePreviewBeat(elapsed:Float):Void
	{
		camGame.zoom = FlxMath.lerp(cameraBaseZoom, camGame.zoom, Math.exp(-elapsed * 3.125));
		camHUD.zoom = FlxMath.lerp(1, camHUD.zoom, Math.exp(-elapsed * 3.125));
		for (icon in [previewHost.game.iconP1, previewHost.game.iconP2]) if (icon != null) {
			var scale = icon.isAnimated ? icon.baseScale : 1;
			icon.scale.set(FlxMath.lerp(scale, icon.scale.x, Math.exp(-elapsed * 9)), FlxMath.lerp(scale, icon.scale.y, Math.exp(-elapsed * 9)));
		}
		if (pendingSeek) {
			seekDelay -= elapsed;
			if (seekDelay <= 0 && !timelineSlider.movingHandle) {
				pendingSeek = false;
				updateScriptPreview('', '');
			}
		} else if (replayTarget >= 0) {
			var iterations = 0;
			var deadline = haxe.Timer.stamp() + 0.004;
			while (previewPosition < replayTarget && iterations++ < 60 && (iterations == 1 || haxe.Timer.stamp() < deadline)) {
				var next = Math.min(replayTarget, previewPosition + 1000 / 30);
				var dt = (next - previewPosition) / 1000;
				previewPosition = next;
				syncPreviewClock();
				if (luaPreview != null) luaPreview.frame('onUpdate', dt, next, previewStep, previewBeat, previewSection, bpmAt(next));
				var targetStep = timelineStepAt(next);
				while (previewStep < targetStep) dispatchPreviewStep(++previewStep);
				dispatchPreviewEvents(next);
				if (luaPreview != null) luaPreview.frame('onUpdatePost', dt, next, previewStep, previewBeat, previewSection, bpmAt(next));
			}
			if (previewPosition >= replayTarget) {
				replayTarget = -1;
				if (previewAudio != null) {
					previewAudio.time = Math.min(previewPosition, previewAudio.length);
					if (previewPlaying) previewAudio.play();
				}
				pausedForSeek = false;
			}
		} else if (previewPlaying) {
			previewPosition = previewAudio != null && previewAudio.playing ? previewAudio.time : previewPosition + elapsed * 1000;
			if (previewPosition >= previewDuration) {
				previewPosition = previewDuration; previewPlaying = false;
				timelinePlayButton.label = 'Play';
				if (previewAudio != null) previewAudio.pause();
			}
			var targetStep = timelineStepAt(previewPosition);
			syncPreviewClock();
			while (previewStep < targetStep) dispatchPreviewStep(++previewStep);
			dispatchPreviewEvents(previewPosition);
		}
		timelineRefresh += elapsed;
		if (timelineRefresh >= 0.1) { timelineRefresh = 0; refreshTimeline(); }
	}

	function dispatchPreviewEvents(position:Float):Void
	{
		while (previewEventIndex < previewEvents.length && previewEvents[previewEventIndex].time <= position) {
			var event = previewEvents[previewEventIndex++];
			var v1 = Std.parseFloat(event.value1), v2 = Std.parseFloat(event.value2);
			for (stage in stages) if (stage != null && stage.exists && stage.active)
				try stage.eventCalled(event.name, event.value1, event.value2, Math.isNaN(v1) ? null : v1,
					Math.isNaN(v2) ? null : v2, event.time) catch (error:Dynamic) trace('[ScriptStageEditor] stage event: $error');
			if (luaPreview != null) luaPreview.event(event.name, event.value1, event.value2, event.time);
		}
	}

	function syncPreviewClock():Void
	{
		Conductor.bpmChangeMap = previewChanges;
		Conductor.songPosition = previewPosition;
		Conductor.bpm = bpmAt(previewPosition);
	}

	function bpmAt(position:Float):Float
	{
		var bpm = previewBpm;
		for (entry in previewChanges) { if (entry.songTime > position) break; bpm = entry.bpm; }
		return bpm;
	}

	function sectionAt(step:Int):Int
	{
		if (!hasPreviewChart) return Std.int(step / 16);
		var sections = previewHost.song.notes;
		if (sections == null || sections.length == 0) return Std.int(step / 16);
		var start = 0;
		for (i in 0...sections.length) {
			var section = sections[i];
			var beats:Float = section != null && section.sectionBeats > 0 ? section.sectionBeats : 4;
			start += Math.round(beats * 4);
			if (step < start) return i;
		}
		return sections.length - 1;
	}

	function timelineStepAt(position:Float):Int
	{
		var change:backend.Conductor.BPMChangeEvent = null;
		for (entry in previewChanges) { if (entry.songTime > position) break; change = entry; }
		return change == null ? Math.floor(position * previewBpm / 15000)
			: Math.floor(change.stepTime + (position - change.songTime) / (15000 / change.bpm));
	}

	function dispatchPreviewStep(step:Int):Void
	{
		previewHost.game.curStep = step;
		for (stage in stages) if (stage != null && stage.exists && stage.active) {
			stage.curStep = step; stage.curDecStep = step;
			try stage.stepHit() catch (e:Dynamic) trace('[ScriptStageEditor] stage step: $e');
		}
		if (luaPreview != null) luaPreview.stepHit(step, previewPosition);
		if (step % 4 == 0) {
			previewBeat = Std.int(step / 4);
			previewHost.game.curBeat = previewBeat;
			for (stage in stages) if (stage != null && stage.exists && stage.active) {
				stage.curBeat = previewBeat;
				stage.curDecBeat = previewBeat;
				try stage.beatHit() catch (e:Dynamic) trace('[ScriptStageEditor] stage beat: $e');
			}
			if (luaPreview != null) luaPreview.beatHit(previewBeat, bpmAt(previewPosition));
			for (character in [gf, dad, boyfriend])
				if (character != null && character.danceEveryNumBeats > 0 && previewBeat % character.danceEveryNumBeats == 0 && !character.stunned)
					character.dance();
			if (previewBeat % 4 == 0 && ClientPrefs.data.camZooms) { camGame.zoom += 0.015; camHUD.zoom += 0.03; }
			for (icon in [previewHost.game.iconP1, previewHost.game.iconP2]) if (icon != null) {
				var scale = (icon.isAnimated ? icon.baseScale : 1) * 1.2;
				icon.scale.set(scale, scale);
			}
		}
		var nextSection = sectionAt(step);
		if (nextSection != previewSection) {
			previewSection = nextSection; previewHost.game.curSection = nextSection;
			for (stage in stages) if (stage != null && stage.exists && stage.active) {
				stage.curSection = nextSection;
				try stage.sectionHit() catch (e:Dynamic) trace('[ScriptStageEditor] stage section: $e');
			}
			if (luaPreview != null) luaPreview.sectionHit(nextSection);
		}
	}

	override public function beatHit():Void {}
	override public function stepHit():Void {}
	override public function sectionHit():Void {}

	override function destroy():Void
	{
		clearExport();
		clearImport();
		if (scriptPanel != null) scriptPanel.dispose();
		if (panelHost != null && panelHost.parent != null) panelHost.parent.removeChild(panelHost);
		if (luaPreview != null) { remove(luaPreview.behind, true); remove(luaPreview.front, true); luaPreview.destroy(); }
		if (previewAudio != null) { FlxG.sound.list.remove(previewAudio); previewAudio.destroy(); }
		if (pausedMenuMusic && FlxG.sound.music != null) FlxG.sound.music.resume();
		if (previewHost != null) previewHost.destroy(this);
		Conductor.bpmChangeMap = previousBpmChanges;
		Conductor.bpm = previousBpm;
		Conductor.songPosition = previousSongPosition;
		FlxG.mouse.useSystemCursor = oldSystemCursor;
		super.destroy();
	}
}
