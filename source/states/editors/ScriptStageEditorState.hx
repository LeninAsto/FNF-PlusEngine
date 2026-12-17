package states.editors;

import backend.AssetLoader;
import backend.StageData;
import backend.StageData.StageFile;
import backend.ui.PsychUIButton;
import backend.ui.PsychUIInputText;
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
		createEditorUI();
		FlxG.mouse.visible = true;
		oldSystemCursor = FlxG.mouse.useSystemCursor;
		FlxG.mouse.useSystemCursor = true;
		super.create();
		scriptPanel = new StageScriptPanel(stageName, autoLoadScripts && stageChosen, scriptSources);
		scriptPanel.onExport = exportScript;
		scriptPanel.onImport = importScript;
		scriptPanel.onPreview = updateScriptPreview;
		panelHost = new Sprite();
		panelHost.addChild(scriptPanel);
		FlxG.game.addChild(panelHost);
		updatePanelScale();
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
		if (language != 'lua') { scriptPanel.report('HScript syntax OK; HScript preview is not available yet.'); return; }
		var candidate = new StageLuaPreview(camGame, camHUD, camOther);
		if (!candidate.run(code))
		{
			trace('[ScriptStageEditor] Lua preview failed: ${candidate.error}');
			scriptPanel.report('Lua preview: ${candidate.error}');
			candidate.destroy();
			return;
		}
		if (luaPreview != null)
		{
			remove(luaPreview.behind, true); remove(luaPreview.front, true);
			luaPreview.destroy();
		}
		luaPreview = candidate;
		candidate.behind.cameras = [camGame]; candidate.front.cameras = [camGame];
		var index = members.indexOf(gfGroup);
		if (index < 0) index = 0;
		insert(index, candidate.behind);
		add(candidate.front);
		trace('[ScriptStageEditor] Lua preview applied behind=${candidate.behind.length} front=${candidate.front.length}');
		scriptPanel.report('Lua preview applied. Stage sprite API is partial.');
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
		gfGroup = new FlxSpriteGroup();
		dadGroup = new FlxSpriteGroup();
		boyfriendGroup = new FlxSpriteGroup();
		try createNativeStage() catch (error:Dynamic) trace('[ScriptStageEditor] native stage $stageName create failed: $error');
		var meta:Dynamic = stageData._editorMeta;
		var gfId:String = meta != null && meta.gf != null ? meta.gf : (previewSong.gfVersion != null && previewSong.gfVersion != '' ? previewSong.gfVersion : 'gf');
		var dadId:String = meta != null && meta.dad != null ? meta.dad : (previewSong.player2 != null ? previewSong.player2 : defaultOpponent(stageName));
		var bfId:String = meta != null && meta.boyfriend != null ? meta.boyfriend : (previewSong.player1 != null ? previewSong.player1 : defaultPlayer(stageName));
		trace('[ScriptStageEditor] preview stage=$stageName jsonObjects=${stageData.objects == null ? 0 : stageData.objects.length} gf=$gfId dad=$dadId bf=$bfId');
		gf = new Character(0, 0, gfId);
		dad = new Character(0, 0, dadId);
		boyfriend = new Character(0, 0, bfId, true);
		gf.setPosition(stageData.girlfriend[0] + gf.positionArray[0], stageData.girlfriend[1] + gf.positionArray[1]);
		dad.setPosition(stageData.opponent[0] + dad.positionArray[0], stageData.opponent[1] + dad.positionArray[1]);
		boyfriend.setPosition(stageData.boyfriend[0] + boyfriend.positionArray[0], stageData.boyfriend[1] + boyfriend.positionArray[1]);
		gf.visible = !stageData.hide_girlfriend;
		gf.scrollFactor.set(0.95, 0.95);
		gfGroup.add(gf); dadGroup.add(dad); boyfriendGroup.add(boyfriend);
		var objects = StageData.addObjectsToState(stageData.objects == null ? [] : stageData.objects, gfGroup, dadGroup, boyfriendGroup, this, true);
		if (!objects.exists('gf')) add(gfGroup);
		if (!objects.exists('dad')) add(dadGroup);
		if (!objects.exists('boyfriend')) add(boyfriendGroup);
		for (stage in stages)
			try stage.createPost() catch (error:Dynamic) trace('[ScriptStageEditor] native stage $stageName createPost failed: $error');
		PlayState.SONG = oldSong;
		PlayState.isStoryMode = oldStory;
		camGame.zoom = stageData.defaultZoom;
		camGame.scroll.set(boyfriend.getMidpoint().x - FlxG.width / 2, boyfriend.getMidpoint().y - FlxG.height / 2);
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
		for (name in [gf.curCharacter, dad.curCharacter, boyfriend.curCharacter])
			if (!characters.contains(name)) characters.push(name);
		characters.sort(Reflect.compare);
		characters.insert(0, 'none');
		addCharacterSelector('GF', 12, characters, stageData.hide_girlfriend ? 'none' : gf.curCharacter, 'gf');
		addCharacterSelector('Dad', 220, characters, dad.curCharacter, 'dad');
		addCharacterSelector('BF', 428, characters, boyfriend.curCharacter, 'boyfriend');
	}

	function addCharacterSelector(label:String, x:Float, names:Array<String>, selected:String, role:String):Void
	{
		var title = new FlxText(x, 70, 42, label, 12);
		title.cameras = [camEditor]; add(title);
		var dropdown = new PsychUIDropDownMenu(x + 42, 75, names, function(_, name) changePreviewCharacter(role, name), 155);
		dropdown.cameras = [camEditor];
		dropdown.selectedLabel = selected;
		add(dropdown);
	}

	function changePreviewCharacter(role:String, name:String):Void
	{
		var group = switch (role) { case 'gf': gfGroup; case 'dad': dadGroup; default: boyfriendGroup; };
		var previous = switch (role) { case 'gf': gf; case 'dad': dad; default: boyfriend; };
		if (previous != null) { group.remove(previous, true); previous.destroy(); }
		var character:Character = null;
		if (name != 'none')
		{
			character = new Character(0, 0, name, role == 'boyfriend');
			var pos = switch (role) { case 'gf': stageData.girlfriend; case 'dad': stageData.opponent; default: stageData.boyfriend; };
			character.setPosition(pos[0] + character.positionArray[0], pos[1] + character.positionArray[1]);
			if (role == 'gf') character.scrollFactor.set(0.95, 0.95);
			group.add(character);
		}
		switch (role) { case 'gf': gf = character; case 'dad': dad = character; default: boyfriend = character; }
		trace('[ScriptStageEditor] preview character $role=$name');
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
			MusicBeatState.switchStateFactory(() -> new ScriptStageEditorState(name, data, loadScripts, sources), ScriptStageEditorState);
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
		var suffix = ext == null ? 'json' : ext;
		if (!importFile.browse([new FileFilter('Stage $suffix', '*.$suffix')]))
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
		else if (!scriptPanel.importCode(ext, Paths.stripBOM(raw)))
			status.text = 'Export modified $ext before importing another script.';
		else status.text = 'Imported $ext script.';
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

	function exportScript(ext:String, code:String):Void
	{
		trace('[ScriptStageEditor] export script .$ext length=${code.length}');
		var name = checkedName();
		if (name == null || exportFile != null) return;
		#if mobile
		StorageUtil.saveContent('$name.$ext', code);
		status.text = 'Script export requested.';
		#else
		exportingLanguage = ext;
		exportingCode = code;
		exportFile = new FileReference();
		exportFile.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onExportFinished);
		exportFile.addEventListener(Event.CANCEL, onExportFinished);
		exportFile.addEventListener(IOErrorEvent.IO_ERROR, onExportError);
		exportFile.save(code, '$name.$ext');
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
		super.update(elapsed);
		updatePanelScale();
		if (discardCountdown > 0) discardCountdown -= elapsed;
		if (scriptPanel != null) scriptPanel.update(elapsed);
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
		if (FlxG.keys.pressed.Q) camGame.zoom = Math.max(0.1, camGame.zoom - elapsed);
		if (FlxG.keys.pressed.E) camGame.zoom = Math.min(2, camGame.zoom + elapsed);
	}

	override function destroy():Void
	{
		clearExport();
		clearImport();
		if (scriptPanel != null) scriptPanel.dispose();
		if (panelHost != null && panelHost.parent != null) panelHost.parent.removeChild(panelHost);
		if (luaPreview != null) { remove(luaPreview.behind, true); remove(luaPreview.front, true); luaPreview.destroy(); }
		FlxG.mouse.useSystemCursor = oldSystemCursor;
		super.destroy();
	}
}
