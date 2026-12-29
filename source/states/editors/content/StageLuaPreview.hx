package states.editors.content;

import flixel.FlxBasic;
import flixel.group.FlxGroup.FlxTypedGroup;
import states.editors.ScriptStageEditorState;

class StageLuaPreview {
	public var behind:FlxTypedGroup<FlxBasic> = new FlxTypedGroup();
	public var front:FlxTypedGroup<FlxBasic> = new FlxTypedGroup();
	public var error(default, null):String;
	var host:PlayState;
	var editor:ScriptStageEditorState;
	var variables:Map<String, Dynamic> = [];
	var owned:Array<FlxBasic> = [];
	var originalMembers:Array<FlxBasic>;
	var originalVariables:Array<Dynamic> = [];
	var lastDisplayOrder:Array<FlxBasic> = [];
	#if LUA_ALLOWED
	var contexts:Array<psychlua.backend.LuaHostContext> = [];
	#end
	#if HSCRIPT_ALLOWED
	var hscripts:Array<psychlua.backend.HScript> = [];
	#end

	public function new(camGame:FlxCamera, camHUD:FlxCamera, camOther:FlxCamera, host:PlayState) {
		this.host = host;
		editor = cast FlxG.state;
		originalMembers = host.members.copy();
		for (name => value in editor.variables) { variables.set(name, value); originalVariables.push(value); }
	}

	function scoped(action:Void->Void):Void {
		var oldInstance = PlayState.instance;
		var oldSong = PlayState.SONG;
		var oldStory = PlayState.isStoryMode;
		var oldStage = PlayState.curStage;
		var oldVariables = editor.variables;
		#if LUA_ALLOWED
		var oldScript = psychlua.backend.FunkinLua.lastCalledScript;
		#end
		PlayState.instance = host;
		PlayState.SONG = editor.previewSong;
		PlayState.isStoryMode = false;
		PlayState.curStage = editor.previewStageName;
		editor.variables = variables;
		try action() catch (e:Dynamic) error = Std.string(e);
		collectObjects();
		editor.variables = oldVariables;
		PlayState.instance = oldInstance;
		PlayState.SONG = oldSong;
		PlayState.isStoryMode = oldStory;
		PlayState.curStage = oldStage;
		#if LUA_ALLOWED
		psychlua.backend.FunkinLua.lastCalledScript = oldScript;
		#end
	}

	function collectObjects():Void {
		var changed = lastDisplayOrder.length != host.members.length;
		for (index in 0...host.members.length) {
			var object = host.members[index];
			if (!changed && lastDisplayOrder[index] != object) changed = true;
			if (object == null || originalMembers.indexOf(object) >= 0 || owned.indexOf(object) >= 0) continue;
			owned.push(object);
		}
		if (changed) { lastDisplayOrder = host.members.copy(); syncDisplay(); }
	}

	public function syncDisplay():Void {
		if (editor.members.indexOf(front) < 0) return;
		for (object in owned) editor.remove(object, true);
		for (index in 0...host.members.length) {
			var object = host.members[index];
			if (object == null || owned.indexOf(object) < 0) continue;
			var anchor:FlxBasic = front;
			for (next in index + 1...host.members.length) {
				var member = host.members[next];
				if (member == host.gfGroup || member == host.dadGroup || member == host.boyfriendGroup) { anchor = member; break; }
			}
			var position = editor.members.indexOf(anchor);
			if (position < 0) position = editor.members.indexOf(front);
			editor.insert(position, object);
		}
	}

	public function run(code:String, fileName:String):Bool {
		#if LUA_ALLOWED
		scoped(function() {
			var isCharacter = StringTools.startsWith(fileName, 'characters/');
			var path = Paths.getPath(isCharacter ? fileName : 'stages/$fileName', openfl.utils.AssetType.TEXT, null, true);
			#if MODS_ALLOWED
			if (!isCharacter && Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0) {
				var stageJson = Mods.resolveModPath(Mods.currentModDirectory, 'stages/${editor.previewStageName}.json');
				if (stageJson != null && haxe.io.Path.withoutDirectory(stageJson).toLowerCase() == 'stage.json')
					path = haxe.io.Path.join([haxe.io.Path.directory(stageJson), 'scripts', fileName]);
			}
			#end
			var identity = path.toLowerCase().split('\\').join('/');
			for (existing in host.luaArray)
				if (existing != null && existing.scriptName.toLowerCase().split('\\').join('/') == identity) return;
			var context = new psychlua.backend.LuaHostContext(PLAYSTATE, 'stage-preview', host, editor, variables, host.luaArray);
			context.preview = true;
			contexts.push(context);
			var luaScript = new psychlua.backend.FunkinLua(path, context, false, code);
			context.previewDispatch = function(script, name, args) {
				var result:Dynamic = null;
				context.previewDispatching = true;
				scoped(function() {
					script.resetPreviewInstructionLimit();
					result = script.call(name, args);
				});
				context.previewDispatching = false;
				return result;
			};
			if (luaScript.previewError != null) { error = luaScript.previewError; return; }
			luaScript.set('bpm', editor.previewSong.bpm);
			luaScript.set('curBpm', editor.previewSong.bpm);
			luaScript.set('crochet', 60000 / editor.previewSong.bpm);
			luaScript.set('stepCrochet', 15000 / editor.previewSong.bpm);
			for (i in 0...4) {
				var player = host.playerStrums.members[i];
				var opponent = host.opponentStrums.members[i];
				if (player != null) { luaScript.set('defaultPlayerStrumX' + i, player.x); luaScript.set('defaultPlayerStrumY' + i, player.y); }
				if (opponent != null) { luaScript.set('defaultOpponentStrumX' + i, opponent.x); luaScript.set('defaultOpponentStrumY' + i, opponent.y); }
			}
			luaScript.call('onCreate', []);
			error = luaScript.previewError;
		});
		return error == null;
		#else
		error = 'Lua support is disabled'; return false;
		#end
	}

	public function runHScript(code:String, fileName:String):Bool {
		#if HSCRIPT_ALLOWED
		scoped(function() {
			var hscript = new psychlua.backend.HScript(null, code, null, true);
			hscripts.push(hscript);
			host.hscriptArray.push(hscript);
			hscript.set('game', host);
			hscript.set('state', host);
			hscript.execute();
			invokeHScript(hscript, 'onCreate');
		});
		return error == null;
		#else
		error = 'HScript support is disabled'; return false;
		#end
	}

	#if HSCRIPT_ALLOWED
	function invokeHScript(hscript:psychlua.backend.HScript, name:String, ?args:Array<Dynamic>):Void {
		@:privateAccess var callback:Dynamic = hscript.interp.variables.get(name);
		if (callback != null && Reflect.isFunction(callback)) Reflect.callMethod(null, callback, args == null ? [] : args);
	}
	#end

	public function frame(name:String, elapsed:Float, position:Float, step:Int, beat:Int, section:Int, bpm:Float):Void {
		scoped(function() {
			#if LUA_ALLOWED
			for (luaScript in host.luaArray.copy()) if (luaScript != null && luaScript.lua != null) {
				luaScript.set('curStep', step); luaScript.set('curBeat', beat); luaScript.set('curSection', section);
				luaScript.set('songPosition', position); luaScript.set('bpm', bpm); luaScript.set('curBpm', bpm);
				luaScript.set('crochet', 60000 / bpm); luaScript.set('stepCrochet', 15000 / bpm);
				luaScript.resetPreviewInstructionLimit();
				luaScript.call(name, [elapsed]);
				if (luaScript.previewError != null) error = luaScript.previewError;
			}
			#end
			#if HSCRIPT_ALLOWED
			for (hscript in host.hscriptArray.copy()) if (hscript != null) {
				hscript.set('curStep', step); hscript.set('curBeat', beat); hscript.set('curSection', section);
				hscript.set('songPosition', position); hscript.set('curBpm', bpm);
				invokeHScript(hscript, name, [elapsed]);
			}
			#end
		});
	}

	public function sectionHit(section:Int):Void {
		scoped(function() {
			#if LUA_ALLOWED
			for (luaScript in host.luaArray.copy()) if (luaScript != null && luaScript.lua != null) {
				luaScript.set('curSection', section);
				luaScript.resetPreviewInstructionLimit();
				luaScript.call('onSectionHit', []);
			}
			#end
			#if HSCRIPT_ALLOWED
			for (hscript in host.hscriptArray.copy()) if (hscript != null) { hscript.set('curSection', section); invokeHScript(hscript, 'onSectionHit'); }
			#end
		});
	}

	public function beatHit(beat:Int, bpm:Float):Void {
		scoped(function() {
			#if LUA_ALLOWED
			for (luaScript in host.luaArray.copy()) if (luaScript != null && luaScript.lua != null) {
				luaScript.set('curBeat', beat);
				luaScript.set('bpm', bpm);
				luaScript.set('curBpm', bpm);
				luaScript.set('crochet', 60000 / bpm);
				luaScript.set('stepCrochet', 15000 / bpm);
				luaScript.resetPreviewInstructionLimit();
				luaScript.call('onBeatHit', []);
			}
			#end
			#if HSCRIPT_ALLOWED
			for (hscript in host.hscriptArray.copy()) if (hscript != null) { hscript.set('curBeat', beat); invokeHScript(hscript, 'onBeatHit'); }
			#end
		});
	}

	public function stepHit(step:Int, position:Float):Void {
		scoped(function() {
			host.curStep = step;
			#if LUA_ALLOWED
			for (luaScript in host.luaArray.copy()) if (luaScript != null && luaScript.lua != null) {
				luaScript.set('curStep', step);
				luaScript.set('curBeat', Std.int(step / 4));
				luaScript.set('songPosition', position);
				luaScript.resetPreviewInstructionLimit();
				luaScript.call('onStepHit', []);
			}
			#end
			#if HSCRIPT_ALLOWED
			for (hscript in host.hscriptArray.copy()) if (hscript != null) { hscript.set('curStep', step); hscript.set('curBeat', Std.int(step / 4)); invokeHScript(hscript, 'onStepHit'); }
			#end
		});
	}

	public function start():Void {
		scoped(function() {
			#if HSCRIPT_ALLOWED
			for (script in host.hscriptArray.copy()) if (script != null) invokeHScript(script, 'onLoad');
			#end
			#if LUA_ALLOWED
			for (script in host.luaArray.copy()) if (script != null && script.lua != null) script.call('onCreatePost', []);
			#end
			#if HSCRIPT_ALLOWED
			for (script in host.hscriptArray.copy()) if (script != null) invokeHScript(script, 'onCreatePost');
			#end
			#if LUA_ALLOWED
			for (script in host.luaArray.copy()) if (script != null && script.lua != null) script.call('onSongStart', []);
			#end
			#if HSCRIPT_ALLOWED
			for (script in host.hscriptArray.copy()) if (script != null) invokeHScript(script, 'onSongStart');
			#end
		});
	}

	public function event(name:String, value1:String, value2:String, time:Float):Void {
		scoped(function() {
			#if LUA_ALLOWED
			for (script in host.luaArray.copy()) if (script != null && script.lua != null)
				script.call('onEvent', [name, value1, value2, time]);
			#end
			#if HSCRIPT_ALLOWED
			for (script in host.hscriptArray.copy()) if (script != null)
				invokeHScript(script, 'onEvent', [name, value1, value2, time]);
			#end
		});
	}

	public function destroy():Void {
		#if LUA_ALLOWED
		for (script in host.luaArray.copy()) if (script != null) { host.luaArray.remove(script); script.stop(); }
		var index = contexts.length;
		while (index > 0) contexts[--index].restorePreviewProperties();
		contexts.resize(0);
		#end
		#if HSCRIPT_ALLOWED
		for (script in host.hscriptArray.copy()) if (script != null) { host.hscriptArray.remove(script); script.destroy(); }
		hscripts.resize(0);
		#end
		for (value in variables) {
			if (originalVariables.indexOf(value) >= 0) continue;
			if (Std.isOfType(value, FlxTween)) { var tween:FlxTween = cast value; tween.cancel(); }
			else if (Std.isOfType(value, FlxTimer)) { var timer:FlxTimer = cast value; timer.cancel(); }
			else if (Std.isOfType(value, FlxSound)) { var sound:FlxSound = cast value; sound.stop(); sound.destroy(); }
			else if (Std.isOfType(value, FlxBasic) && originalMembers.indexOf(cast value) < 0 && owned.indexOf(cast value) < 0)
				owned.push(cast value);
		}
		behind.clear(); front.clear();
		for (object in owned) { editor.remove(object, true); host.remove(object, true); object.destroy(); }
		owned.resize(0);
		behind.destroy(); front.destroy();
	}
}
