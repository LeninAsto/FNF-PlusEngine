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
	#if LUA_ALLOWED
	var luaScript:psychlua.backend.FunkinLua;
	#end
	#if HSCRIPT_ALLOWED
	var hscript:psychlua.backend.HScript;
	#end

	public function new(camGame:FlxCamera, camHUD:FlxCamera, camOther:FlxCamera, host:PlayState) {
		this.host = host;
		editor = cast FlxG.state;
		originalMembers = host.members.copy();
	}

	function scoped(action:Void->Void):Void {
		var oldInstance = PlayState.instance;
		var oldSong = PlayState.SONG;
		var oldStory = PlayState.isStoryMode;
		var oldVariables = editor.variables;
		#if LUA_ALLOWED
		var oldScript = psychlua.backend.FunkinLua.lastCalledScript;
		#end
		PlayState.instance = host;
		PlayState.SONG = editor.previewSong;
		PlayState.isStoryMode = false;
		editor.variables = variables;
		try action() catch (e:Dynamic) error = Std.string(e);
		collectObjects();
		editor.variables = oldVariables;
		PlayState.instance = oldInstance;
		PlayState.SONG = oldSong;
		PlayState.isStoryMode = oldStory;
		#if LUA_ALLOWED
		psychlua.backend.FunkinLua.lastCalledScript = oldScript;
		#end
	}

	function collectObjects():Void {
		for (index in 0...host.members.length) {
			var object = host.members[index];
			if (object == null || originalMembers.indexOf(object) >= 0 || owned.indexOf(object) >= 0) continue;
			owned.push(object);
		}
		syncDisplay();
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

	public function run(code:String):Bool {
		#if LUA_ALLOWED
		scoped(function() {
			var path = Paths.getPath('stages/${editor.previewStageName}.lua', openfl.utils.AssetType.TEXT, null, true);
			var context = new psychlua.backend.LuaHostContext(PLAYSTATE, 'stage-preview', host, editor, variables, host.luaArray);
			context.preview = true;
			luaScript = new psychlua.backend.FunkinLua(path, context, false, code);
			context.previewDispatch = function(name, args) {
				var result:Dynamic = null;
				context.previewDispatching = true;
				scoped(function() {
					luaScript.resetPreviewInstructionLimit();
					result = luaScript.call(name, args);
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
			if (luaScript.previewError == null) luaScript.call('onCreatePost', []);
			error = luaScript.previewError;
		});
		return error == null;
		#else
		error = 'Lua support is disabled'; return false;
		#end
	}

	public function runHScript(code:String):Bool {
		#if HSCRIPT_ALLOWED
		scoped(function() {
			hscript = new psychlua.backend.HScript(null, code, null, true);
			hscript.set('game', host);
			hscript.set('state', host);
			hscript.execute();
			for (name in ['onCreate', 'onCreatePost']) invokeHScript(name);
		});
		return error == null;
		#else
		error = 'HScript support is disabled'; return false;
		#end
	}

	#if HSCRIPT_ALLOWED
	function invokeHScript(name:String, ?args:Array<Dynamic>):Void {
		@:privateAccess var callback:Dynamic = hscript.interp.variables.get(name);
		if (callback != null && Reflect.isFunction(callback)) Reflect.callMethod(null, callback, args == null ? [] : args);
	}
	#end

	public function frame(name:String, elapsed:Float, position:Float, step:Int, beat:Int, section:Int, bpm:Float):Void {
		scoped(function() {
			#if LUA_ALLOWED
			if (luaScript != null && luaScript.lua != null) {
				luaScript.set('curStep', step); luaScript.set('curBeat', beat); luaScript.set('curSection', section);
				luaScript.set('songPosition', position); luaScript.set('bpm', bpm); luaScript.set('curBpm', bpm);
				luaScript.set('crochet', 60000 / bpm); luaScript.set('stepCrochet', 15000 / bpm);
				luaScript.resetPreviewInstructionLimit();
				luaScript.call(name, [elapsed]);
				if (luaScript.previewError != null) error = luaScript.previewError;
			}
			#end
			#if HSCRIPT_ALLOWED
			if (hscript != null) {
				hscript.set('curStep', step); hscript.set('curBeat', beat); hscript.set('curSection', section);
				hscript.set('songPosition', position); hscript.set('curBpm', bpm);
				invokeHScript(name, [elapsed]);
			}
			#end
		});
	}

	public function sectionHit(section:Int):Void {
		scoped(function() {
			#if LUA_ALLOWED
			if (luaScript != null && luaScript.lua != null) {
				luaScript.set('curSection', section);
				luaScript.resetPreviewInstructionLimit();
				luaScript.call('onSectionHit', []);
			}
			#end
			#if HSCRIPT_ALLOWED
			if (hscript != null) { hscript.set('curSection', section); invokeHScript('onSectionHit'); }
			#end
		});
	}

	public function beatHit(beat:Int, bpm:Float):Void {
		scoped(function() {
			#if LUA_ALLOWED
			if (luaScript != null && luaScript.lua != null) {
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
			if (hscript != null) { hscript.set('curBeat', beat); invokeHScript('onBeatHit'); }
			#end
		});
	}

	public function stepHit(step:Int, position:Float):Void {
		scoped(function() {
			host.curStep = step;
			#if LUA_ALLOWED
			if (luaScript != null && luaScript.lua != null) {
				luaScript.set('curStep', step);
				luaScript.set('curBeat', Std.int(step / 4));
				luaScript.set('songPosition', position);
				luaScript.resetPreviewInstructionLimit();
				luaScript.call('onStepHit', []);
			}
			#end
			#if HSCRIPT_ALLOWED
			if (hscript != null) { hscript.set('curStep', step); hscript.set('curBeat', Std.int(step / 4)); invokeHScript('onStepHit'); }
			#end
		});
	}

	public function destroy():Void {
		#if LUA_ALLOWED
		if (luaScript != null) {
			host.luaArray.remove(luaScript);
			if (luaScript.context != null) luaScript.context.restorePreviewProperties();
			luaScript.stop(); luaScript = null;
		}
		#end
		#if HSCRIPT_ALLOWED
		if (hscript != null) { hscript.destroy(); hscript = null; }
		#end
		for (value in variables) {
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
