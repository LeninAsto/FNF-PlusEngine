#if LUA_ALLOWED
package psychlua.backend;

import backend.AssetLoader;
import backend.Language;
import backend.Mods;
import backend.WeekData;
import backend.Highscore;
import backend.Song;
import flixel.FlxBasic;
import flixel.FlxObject;
import cutscenes.DialogueBoxPsych;
import objects.StrumNote;
import objects.Note;
import objects.NoteSplash;
import debug.TraceDisplay;
import states.MainMenuState;
import states.StoryMenuState;
import states.FreeplayState;
import states.FreeplayStateSelector;
import substates.PauseSubState;
import substates.GameOverSubstate;
import psychlua.backend.LuaUtils;
import psychlua.backend.LuaUtils.LuaTweenOptions;
import modchart.theoh.Manager;
#if HSCRIPT_ALLOWED
import psychlua.backend.HScript;
#end
import psychlua.backend.ModchartSprite;
import mobile.psychlua.Functions;
#if mobile
import mobile.backend.MobileScaleMode;
#end

class FunkinLua
{
	public var lua:State = null;
	public var camTarget:FlxCamera;
	public var scriptName:String = '';
	public var modFolder:String = null;
	public var hidesNativeSplashes:Bool = false;
	public var closed:Bool = false;
	public var context:LuaHostContext = null;
	public var luaMode(default, null):String = 'compat';
	public var rawLua(default, null):Bool = false;
	public var autoCallOnCreate:Bool = true;
	public var previewError(default, null):String;
	var previewMode:Bool = false;
	var hookCache:Map<String, Bool> = new Map();
	static final modifierPositionFields:Array<String> = ['x', 'y', 'z'];

	static function pushModifierArgument(lua:State, value:Dynamic):Void
	{
		if (Type.typeof(value) != TObject)
		{
			Convert.toLua(lua, value);
			return;
		}
		final fields = Reflect.fields(value);
		Lua.createtable(lua, fields.length, 0);
		for (field in fields)
		{
			Convert.toLua(lua, Reflect.field(value, field));
			Lua.setfield(lua, -2, field);
		}
	}

	public static var lua_Errors:Int = 0;

	#if HSCRIPT_ALLOWED
	public var hscript:HScript = null;
	#end

	public var callbacks:Map<String, Dynamic> = new Map<String, Dynamic>();

	public static var customFunctions:Map<String, Dynamic> = new Map<String, Dynamic>();
	static var scriptsByState:Array<FunkinLua> = [];

	public function new(scriptName:String, ?context:LuaHostContext = null, ?autoCallOnCreate:Bool = true, ?previewCode:String = null)
	{
		previewMode = previewCode != null || (context != null && context.preview);
		if (previewMode && previewCode == null) previewCode = AssetLoader.loadText(scriptName);
		lua = LuaL.newstate();
		LuaL.openlibs(lua);
		scriptsByState.push(this);


		// LuaL.dostring(lua, CLENSE);

		this.scriptName = scriptName.trim();
		var game:PlayState = PlayState.instance;
		this.autoCallOnCreate = autoCallOnCreate;
		if (context == null)
		{
			var host:Dynamic = game != null ? (game.isDead ? GameOverSubstate.instance : game) : MusicBeatState.getState();
			context = new LuaHostContext(game != null ? LuaHostKind.PLAYSTATE : LuaHostKind.NONE, this.scriptName, host, MusicBeatState.getState(),
				MusicBeatState.getVariables(), game != null ? game.luaArray : null);
		}
		this.context = context;
		if (context.scriptList != null)
		{
			if (!context.scriptList.contains(this))
				context.scriptList.push(this);
		}
		else if (game != null && context.isPlayState())
			game.luaArray.push(this);

		#if MODS_ALLOWED
		// Paths can arrive absolute/relative and with either slash style. Let
		// Paths resolve the owning mod instead of assuming "mods/name/...".
		this.modFolder = Paths.getModFolderNameFromPath(this.scriptName);

		if (this.modFolder != null && backend.ModSecurity.isBlocked(this.modFolder))
		{
			trace('Skipping Lua script "$scriptName" from blocked/untrusted mod "${this.modFolder}"');
			stop();
			return;
		}
		#end

		luaMode = resolveLuaMode();
		rawLua = false; // Real Lua/proxy mode is not enabled yet; luaMode is exposed as the requested mode.
		context.modFolder = this.modFolder;
		context.luaMode = luaMode;

		// Lua shit
		set('Function_StopLua', LuaUtils.Function_StopLua);
		set('Function_StopHScript', LuaUtils.Function_StopHScript);
		set('Function_StopAll', LuaUtils.Function_StopAll);
		set('Function_Stop', LuaUtils.Function_Stop);
		set('Function_Continue', LuaUtils.Function_Continue);
		set('luaDebugMode', false);
		set('luaDeprecatedWarnings', ClientPrefs.data.scriptWarns);
		set('version', '1.0.4');
		set('inChartEditor', false);
		set('cameraX', 0);
		set('cameraY', 0);

		set('PsychVersion', MainMenuState.psychEngineVersion.trim());

		set('PlusVersion', MainMenuState.plusEngineVersion.trim());
		set('modFolder', this.modFolder);
		set('luaMode', luaMode);
		set('requestedLuaMode', luaMode);
		set('rawLua', rawLua);
		set('scriptHostType', Std.string(context.kind));
		set('inPlayState', context.isPlayState() && game != null);
		set('stateName', context.name);
		set('parentStateName', context.parentState != null ? Type.getClassName(Type.getClass(context.parentState)).split('.').pop() : '');

		// Song/Week shit
		var hasSong:Bool = PlayState.SONG != null;
		set('curBpm', Conductor.bpm);
		set('bpm', hasSong ? PlayState.SONG.bpm : Conductor.bpm);
		set('scrollSpeed', hasSong ? PlayState.SONG.speed : 1);
		set('crochet', Conductor.crochet);
		set('stepCrochet', Conductor.stepCrochet);
		set('songLength', FlxG.sound.music != null ? FlxG.sound.music.length : 0);
		set('songName', hasSong ? PlayState.SONG.song : '');
		set('songPath', hasSong ? Paths.formatToSongPath(PlayState.SONG.song) : '');
		set('loadedSongName', Song.loadedSongName);
		set('loadedSongPath', Paths.formatToSongPath(Song.loadedSongName));
		set('chartPath', Song.chartPath);
		set('startedCountdown', false);
		set('curStage', hasSong ? PlayState.SONG.stage : '');

		set('isStoryMode', PlayState.isStoryMode);
		set('difficulty', PlayState.storyDifficulty);

		set('difficultyName', Difficulty.getString(null, false));
		set('difficultyPath', Difficulty.getFilePath());
		set('difficultyNameTranslation', Difficulty.getString(null, true));
		set('weekRaw', PlayState.storyWeek);
		set('week', WeekData.weeksList[PlayState.storyWeek]);
		set('seenCutscene', PlayState.seenCutscene);
		set('hasVocals', hasSong ? PlayState.SONG.needsVoices : false);

		// Screen stuff
		#if mobile
		set('screenWidth', MobileScaleMode.getSafeWidth());
		set('screenHeight', MobileScaleMode.getSafeHeight());
		set('displayWidth', MobileScaleMode.getSafeWidth());
		set('displayHeight', MobileScaleMode.getSafeHeight());
		set('screenOffsetX', MobileScaleMode.getHorizontalOffset());
		set('screenOffsetY', MobileScaleMode.getVerticalOffset());
		#else
		set('screenWidth', FlxG.width);
		set('screenHeight', FlxG.height);
		set('displayWidth', FlxG.width);
		set('displayHeight', FlxG.height);
		set('screenOffsetX', 0);
		set('screenOffsetY', 0);
		#end

		// PlayState-only variables
		if (game != null)
			@:privateAccess
		{
			var curSection:SwagSection = PlayState.SONG.notes[game.curSection];
			set('curSection', game.curSection);
			set('curBeat', game.curBeat);
			set('curStep', game.curStep);
			set('curDecBeat', game.curDecBeat);
			set('curDecStep', game.curDecStep);

			set('score', game.songScore);
			set('misses', game.songMisses);
			set('hits', game.songHits);
			set('combo', game.combo);
			set('deaths', PlayState.deathCounter);

			set('rating', game.ratingPercent);
			set('ratingName', game.ratingName);
			set('ratingFC', game.ratingFC);
			set('totalPlayed', game.totalPlayed);
			set('totalNotesHit', game.totalNotesHit);

			set('inGameOver', GameOverSubstate.instance != null);
			set('mustHitSection', curSection != null ? (curSection.mustHitSection == true) : false);
			set('altAnim', curSection != null ? (curSection.altAnim == true) : false);
			set('gfSection', curSection != null ? (curSection.gfSection == true) : false);

			set('healthGainMult', game.healthGain);
			set('healthLossMult', game.healthLoss);

			#if FLX_PITCH
			set('playbackRate', game.playbackRate);
			#else
			set('playbackRate', 1);
			#end

			set('guitarHeroSustains', game.guitarHeroSustains);
			set('instakillOnMiss', game.instakillOnMiss);
			set('botPlay', game.cpuControlled);
			set('practice', game.practiceMode);

			for (i in 0...4)
			{
				set('defaultPlayerStrumX' + i, 0);
				set('defaultPlayerStrumY' + i, 0);
				set('defaultOpponentStrumX' + i, 0);
				set('defaultOpponentStrumY' + i, 0);
			}
			for (i in 0...20)
			{
				set('defaultExtraStrumX' + i, 0);
				set('defaultExtraStrumY' + i, 0);
			}
			for (i in 0...28)
			{
				set('defaultStrumX' + i, 0);
				set('defaultStrumY' + i, 0);
			}

			// Default character data
			set('defaultBoyfriendX', game.BF_X);
			set('defaultBoyfriendY', game.BF_Y);
			set('defaultOpponentX', game.DAD_X);
			set('defaultOpponentY', game.DAD_Y);
			set('defaultGirlfriendX', game.GF_X);
			set('defaultGirlfriendY', game.GF_Y);

			set('boyfriendName', game.boyfriend != null ? game.boyfriend.curCharacter : (hasSong ? PlayState.SONG.player1 : ''));
			set('dadName', game.dad != null ? game.dad.curCharacter : (hasSong ? PlayState.SONG.player2 : ''));
			set('gfName', game.gf != null ? game.gf.curCharacter : (hasSong ? PlayState.SONG.gfVersion : ''));
		}

		// Other settings
		set('downscroll', ClientPrefs.data.downScroll);
		set('middlescroll', ClientPrefs.data.middleScroll);
		set('initialMiddlescroll', game != null ? game.initialMiddleScroll : ClientPrefs.data.middleScroll);
		set('initialDownscroll', game != null ? game.initialDownScroll : ClientPrefs.data.downScroll);
		set('framerate', ClientPrefs.data.framerate);
		set('ghostTapping', ClientPrefs.data.ghostTapping);
		set('hideHud', ClientPrefs.data.hideHud);
		set('timeBarType', ClientPrefs.data.timeBarType);
		set('scoreZoom', ClientPrefs.data.scoreZoom);
		set('cameraZoomOnBeat', ClientPrefs.data.camZooms);
		set('flashingLights', ClientPrefs.data.flashing);
		set('noteOffset', ClientPrefs.data.noteOffset);
		set('healthBarAlpha', ClientPrefs.data.healthBarAlpha);
		set('noResetButton', ClientPrefs.data.noReset);
		set('lowQuality', ClientPrefs.data.lowQuality);
		set('shadersEnabled', ClientPrefs.data.shaders);
		set('scriptName', scriptName);
		// A global mod script must read its own settings, not whichever gameplay
		// mod happened to become current after the script was discovered.
		set('currentModDirectory', this.modFolder != null ? this.modFolder : Mods.currentModDirectory);

		// Noteskin/Splash
		set('noteSkin', ClientPrefs.data.noteSkin);
		set('noteSkinPostfix', Note.getNoteSkinPostfix());
		set('splashSkin', ClientPrefs.data.splashSkin);
		set('splashSkinPostfix', NoteSplash.getSplashSkinPostfix());
		set('splashAlpha', ClientPrefs.data.splashAlpha);

		// build target (windows, mac, linux, etc.)
		set('buildTarget', LuaUtils.getBuildTarget());

		//
		Lua_helper.add_callback(lua, "getRunningScripts", function()
		{
			var runningScripts:Array<String> = [];
			for (script in getSiblingScripts())
				runningScripts.push(script.scriptName);

			return runningScripts;
		});
		#if MODS_ALLOWED
		Lua_helper.add_callback(lua, "setModTransition", function(name:String):Bool
		{
			return backend.TransitionManager.selectForMod(modFolder, name);
		});
		Lua_helper.add_callback(lua, "callModNativeLibrary", function(libraryName:String, entryPoint:String, ?args:Array<Dynamic>):Dynamic
		{
			return backend.ModNativeLibrary.callForMod(modFolder, libraryName, entryPoint, args);
		});
		#end

		// Freeze gameplay without opening a pause substate; debug hooks can still run.
		addLocalCallback("setModchartDebugFrozen", function(freeze:Bool):Bool
		{
			return context.isPlayState() && game != null ? game.setModchartDebugFrozen(freeze) : false;
		});

		addLocalCallback("setOnScripts", function(varName:String, arg:Dynamic, ?ignoreSelf:Bool = false, ?exclusions:Array<String> = null)
		{
			if (exclusions == null)
				exclusions = [];
			if (ignoreSelf && !exclusions.contains(scriptName))
				exclusions.push(scriptName);
			if (game != null)
				game.setOnScripts(varName, arg, exclusions);
			else
				setOnSiblingScripts(varName, arg, exclusions);
		});
		addLocalCallback("setOnHScript", function(varName:String, arg:Dynamic, ?ignoreSelf:Bool = false, ?exclusions:Array<String> = null)
		{
			if (exclusions == null)
				exclusions = [];
			if (ignoreSelf && !exclusions.contains(scriptName))
				exclusions.push(scriptName);
			if (game != null)
				game.setOnHScript(varName, arg, exclusions);
			else
				luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.setonhscript_requires_playstate', "setOnHScript is only available in PlayState for Lua scripts right now."), false, false, FlxColor.YELLOW);
		});
		addLocalCallback("setOnLuas", function(varName:String, arg:Dynamic, ?ignoreSelf:Bool = false, ?exclusions:Array<String> = null)
		{
			if (exclusions == null)
				exclusions = [];
			if (ignoreSelf && !exclusions.contains(scriptName))
				exclusions.push(scriptName);
			if (game != null)
				game.setOnLuas(varName, arg, exclusions);
			else
				setOnSiblingScripts(varName, arg, exclusions);
		});

		addLocalCallback("callOnScripts",
			function(funcName:String, ?args:Array<Dynamic> = null, ?ignoreStops = false, ?ignoreSelf:Bool = true, ?excludeScripts:Array<String> = null,
					?excludeValues:Array<Dynamic> = null)
			{
				if (excludeScripts == null)
					excludeScripts = [];
				if (ignoreSelf && !excludeScripts.contains(scriptName))
					excludeScripts.push(scriptName);
				if (game != null)
					return game.callOnScripts(funcName, args, ignoreStops, excludeScripts, excludeValues);
				return callOnSiblingScripts(funcName, args, ignoreStops, excludeScripts, excludeValues);
			});
		addLocalCallback("callOnLuas",
			function(funcName:String, ?args:Array<Dynamic> = null, ?ignoreStops = false, ?ignoreSelf:Bool = true, ?excludeScripts:Array<String> = null,
					?excludeValues:Array<Dynamic> = null)
			{
				if (excludeScripts == null)
					excludeScripts = [];
				if (ignoreSelf && !excludeScripts.contains(scriptName))
					excludeScripts.push(scriptName);
				if (game != null)
					return game.callOnLuas(funcName, args, ignoreStops, excludeScripts, excludeValues);
				return callOnSiblingScripts(funcName, args, ignoreStops, excludeScripts, excludeValues);
			});
		addLocalCallback("callOnHScript",
			function(funcName:String, ?args:Array<Dynamic> = null, ?ignoreStops = false, ?ignoreSelf:Bool = true, ?excludeScripts:Array<String> = null,
					?excludeValues:Array<Dynamic> = null)
			{
				if (excludeScripts == null)
					excludeScripts = [];
				if (ignoreSelf && !excludeScripts.contains(scriptName))
					excludeScripts.push(scriptName);
				if (game != null)
					return game.callOnHScript(funcName, args, ignoreStops, excludeScripts, excludeValues);
				luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.callonhscript_requires_playstate', "callOnHScript is only available in PlayState for Lua scripts right now."), false, false, FlxColor.YELLOW);
				return LuaUtils.Function_Continue;
			});

		Lua_helper.add_callback(lua, "callScript", function(luaFile:String, funcName:String, ?args:Array<Dynamic> = null)
		{
			if (args == null)
			{
				args = [];
			}

			var luaPath:String = findScript(luaFile);
			if (luaPath != null)
				for (luaInstance in getSiblingScripts())
					if (luaInstance.scriptName == luaPath)
						return luaInstance.call(funcName, args);

			return null;
		});
		Lua_helper.add_callback(lua, "isRunning", function(scriptFile:String)
		{
			var luaPath:String = findScript(scriptFile);
			if (luaPath != null)
			{
				for (luaInstance in game.luaArray)
					if (luaInstance.scriptName == luaPath)
						return true;
			}

			#if HSCRIPT_ALLOWED
			var hscriptPath:String = findScript(scriptFile, '.hx');
			if (hscriptPath != null && game != null)
			{
				for (hscriptInstance in game.hscriptArray)
					if (hscriptInstance.origin == hscriptPath)
						return true;
			}
			#end
			return false;
		});

		Lua_helper.add_callback(lua, "setVar", function(varName:String, value:Dynamic)
		{
			MusicBeatState.getVariables().set(varName, ReflectionFunctions.parseSingleInstance(value));
			return value;
		});
		Lua_helper.add_callback(lua, "getVar", function(varName:String)
		{
			return MusicBeatState.getVariables().get(varName);
		});
		Lua_helper.add_callback(lua, "getScriptHostType", function()
		{
			return Std.string(context.kind);
		});
		Lua_helper.add_callback(lua, "getLuaMode", function()
		{
			return luaMode;
		});
		Lua_helper.add_callback(lua, "isRawLua", function()
		{
			return rawLua;
		});
		Lua_helper.add_callback(lua, "getStateName", function()
		{
			return context.name;
		});
		Lua_helper.add_callback(lua, "getParentStateName", function()
		{
			if (context.parentState == null)
				return '';
			var fullName:String = Type.getClassName(Type.getClass(context.parentState));
			var parts:Array<String> = fullName.split('.');
			return parts[parts.length - 1];
		});
		Lua_helper.add_callback(lua, "setStateVar", function(varName:String, value:Dynamic)
		{
			context.variables.set(varName, ReflectionFunctions.parseSingleInstance(value));
			return value;
		});
		Lua_helper.add_callback(lua, "getStateVar", function(varName:String, ?defaultValue:Dynamic = null)
		{
			return context.variables.exists(varName) ? context.variables.get(varName) : defaultValue;
		});
		Lua_helper.add_callback(lua, "setGlobalVar", function(varName:String, value:Dynamic)
		{
			MusicBeatState.globalVariables.set(varName, ReflectionFunctions.parseSingleInstance(value));
			return value;
		});
		Lua_helper.add_callback(lua, "getGlobalVar", function(varName:String, ?defaultValue:Dynamic = null)
		{
			return MusicBeatState.globalVariables.exists(varName) ? MusicBeatState.globalVariables.get(varName) : defaultValue;
		});
		Lua_helper.add_callback(lua, "callStateFunction", function(funcName:String, ?args:Array<Dynamic> = null)
		{
			return callHostFunction(context.host, funcName, args);
		});
		Lua_helper.add_callback(lua, "callSubstateFunction", function(funcName:String, ?args:Array<Dynamic> = null)
		{
			if (context.host != null && Std.isOfType(context.host, flixel.FlxSubState))
				return callHostFunction(context.host, funcName, args);
			var parent:Dynamic = context.host;
			var sub:Dynamic = parent != null ? Reflect.getProperty(parent, 'subState') : null;
			return callHostFunction(sub, funcName, args);
		});

		#if HSCRIPT_ALLOWED
		Lua_helper.add_callback(lua, "switchToState", function(name:String, ?args:Array<Dynamic>)
		{
			return scripting.ScriptedStates.switchToState(name, args);
		});
		Lua_helper.add_callback(lua, "openScriptedSubstate", function(name:String, ?args:Array<Dynamic>)
		{
			return scripting.ScriptedStates.openSubstate(name, args);
		});
		Lua_helper.add_callback(lua, "launchMod", function(folder:String)
		{
			return scripting.ScriptedStates.launchMod(folder);
		});
		Lua_helper.add_callback(lua, "exitToEngine", function()
		{
			scripting.ScriptedStates.exitToEngine();
		});
		Lua_helper.add_callback(lua, "setExitTarget", function(name:String)
		{
			PlayState.setExitTarget(name);
		});
		Lua_helper.add_callback(lua, "exitToState", function(name:String)
		{
			PlayState.exitToState(name);
		});
		#end

		Lua_helper.add_callback(lua, "addLuaScript", function(luaFile:String, ?ignoreAlreadyRunning:Bool = false)
		{
			var luaPath:String = findScript(luaFile);
			if (luaPath != null)
			{
				if (!ignoreAlreadyRunning)
					for (luaInstance in getSiblingScripts())
						if (luaInstance.scriptName == luaPath)
						{
							luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.addlua_running', "addLuaScript: The script \"{1}\" is already running!", [luaPath]));
							return;
						}

				new FunkinLua(luaPath, context);
				return;
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.addluascript_script_doesn_t_exist', "addLuaScript: Script doesn't exist!"), false, false, FlxColor.RED);
		});
		Lua_helper.add_callback(lua, "addHScript", function(scriptFile:String, ?ignoreAlreadyRunning:Bool = false)
		{
			#if HSCRIPT_ALLOWED
			var scriptPath:String = findScript(scriptFile, '.hx');
			if (scriptPath != null)
			{
				if (!ignoreAlreadyRunning)
					for (script in game.hscriptArray)
						if (script.origin == scriptPath)
						{
							luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.addhscript_running', "addHScript: The script \"{1}\" is already running!", [scriptPath]));
							return;
						}

				PlayState.instance.initHScript(scriptPath);
				return;
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.addhscript_script_doesn_t_exist', "addHScript: Script doesn't exist!"), false, false, FlxColor.RED);
			#else
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.addhscript_unsupported', "addHScript: HScript is not supported on this platform!"), false, false, FlxColor.RED);
			#end
		});
		Lua_helper.add_callback(lua, "removeLuaScript", function(luaFile:String)
		{
			var luaPath:String = findScript(luaFile);
			if (luaPath != null)
			{
				var foundAny:Bool = false;
				for (luaInstance in getSiblingScripts())
				{
					if (luaInstance.scriptName == luaPath)
					{
						trace('Closing lua script $luaPath');
						luaInstance.stop();
						foundAny = true;
					}
				}
				if (foundAny)
					return true;
			}

			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.removelua_not_running', "removeLuaScript: Script {1} isn't running!", [luaFile]), false, false, FlxColor.RED);
			return false;
		});
		Lua_helper.add_callback(lua, "removeHScript", function(scriptFile:String)
		{
			#if HSCRIPT_ALLOWED
			var scriptPath:String = findScript(scriptFile, '.hx');
			if (scriptPath != null)
			{
				var foundAny:Bool = false;
				for (script in game.hscriptArray)
				{
					if (script.origin == scriptPath)
					{
						trace('Closing hscript $scriptPath');
						script.destroy();
						foundAny = true;
					}
				}
				if (foundAny)
					return true;
			}

			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.removehscript_script_value_isn_t_running', "removeHScript: Script {1} isn't running!", [scriptFile]), false, false, FlxColor.RED);
			return false;
			#else
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.removehscript_unsupported', "removeHScript: HScript is not supported on this platform!"), false, false, FlxColor.RED);
			#end
		});

		Lua_helper.add_callback(lua, "loadSong", function(?name:String = null, ?difficultyNum:Int = -1)
		{
			if (name == null || name.length < 1)
				name = Song.loadedSongName;
			if (difficultyNum == -1)
				difficultyNum = PlayState.storyDifficulty;

			var poop = Highscore.formatSong(name, difficultyNum);
			Song.loadFromJson(poop, name);
			PlayState.storyDifficulty = difficultyNum;
			FlxG.state.persistentUpdate = false;
			LoadingState.loadAndSwitchState(new PlayState());

			FlxG.sound.music.pause();
			FlxG.sound.music.volume = 0;
			if (game != null && game.vocals != null)
			{
				game.vocals.pause();
				game.vocals.volume = 0;
			}
			FlxG.camera.followLerp = 0;
		});

		Lua_helper.add_callback(lua, "loadGraphic", function(variable:String, image:String, ?gridX:Int = 0, ?gridY:Int = 0)
		{
			var split:Array<String> = variable.split('.');
			var spr:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			var animated = gridX != 0 || gridY != 0;

			if (split.length > 1)
			{
				spr = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (spr != null && image != null && image.length > 0)
			{
				spr.loadGraphic(Paths.image(image), animated, gridX, gridY);
			}
		});
		Lua_helper.add_callback(lua, "loadFrames", function(variable:String, image:String, spriteType:String = 'auto')
		{
			var split:Array<String> = variable.split('.');
			var spr:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				spr = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (spr != null && image != null && image.length > 0)
			{
				LuaUtils.loadFrames(spr, image, spriteType);
			}
		});
		Lua_helper.add_callback(lua, "loadMultipleFrames", function(variable:String, images:Array<String>)
		{
			var split:Array<String> = variable.split('.');
			var spr:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				spr = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (spr != null && images != null && images.length > 0)
			{
				spr.frames = Paths.getMultiAtlas(images);
			}
		});

		// shitass stuff for flawless coders like me B)  *image of obama giving himself a medal*
		Lua_helper.add_callback(lua, "getObjectOrder", function(obj:String, ?group:String = null)
		{
			var leObj:FlxBasic = LuaUtils.getObjectDirectly(obj);
			if (leObj != null)
			{
				if (group != null)
				{
					var groupOrArray:Dynamic = Reflect.getProperty(LuaUtils.getTargetInstance(), group);
					if (groupOrArray != null)
					{
						switch (Type.typeof(groupOrArray))
						{
							case TClass(Array): // Is Array
								return groupOrArray.indexOf(leObj);
							default: // Is Group
								return Reflect.getProperty(groupOrArray, 'members').indexOf(leObj); // Has to use a Reflect here because of FlxTypedSpriteGroup
						}
					}
					else
					{
						luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.getobjectorder_group_value_doesn_t_exist', "getObjectOrder: Group {1} doesn't exist!", [group]), false, false, FlxColor.RED);
						return -1;
					}
				}
				var groupOrArray:Dynamic = getOrderParentGroup(leObj, CustomSubstate.instance != null ? CustomSubstate.instance : LuaUtils.getTargetInstance());
				var members:Array<FlxBasic> = groupOrArray != null ? Reflect.getProperty(groupOrArray, 'members') : null;
				return members != null ? members.indexOf(leObj) : -1;
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.getobjectorder_object_value_doesn_t_exist', "getObjectOrder: Object {1} doesn't exist!", [obj]), false, false, FlxColor.RED);
			return -1;
		});
		Lua_helper.add_callback(lua, "setObjectOrder", function(obj:String, position:Int, ?group:String = null)
		{
			var leObj:FlxBasic = LuaUtils.getObjectDirectly(obj);
			if (leObj != null)
			{
				if (group != null)
				{
					var groupOrArray:Dynamic = Reflect.getProperty(LuaUtils.getTargetInstance(), group);
					if (groupOrArray != null)
					{
						switch (Type.typeof(groupOrArray))
						{
							case TClass(Array): // Is Array
								groupOrArray.remove(leObj);
								groupOrArray.insert(position, leObj);
							default: // Is Group
								groupOrArray.remove(leObj, true);
								groupOrArray.insert(position, leObj);
						}
					}
					else
						luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.setobjectorder_group_value_doesn_t_exist', "setObjectOrder: Group {1} doesn't exist!", [group]), false, false, FlxColor.RED);
				}
				else
				{
					var groupOrArray:Dynamic = getOrderParentGroup(leObj, CustomSubstate.instance != null ? CustomSubstate.instance : LuaUtils.getTargetInstance());
					groupOrArray.remove(leObj, true);
					groupOrArray.insert(position, leObj);
				}
				return;
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.setobjectorder_object_value_doesn_t_exist', "setObjectOrder: Object {1} doesn't exist!", [obj]), false, false, FlxColor.RED);
		});

		// gay ass tweens
		Lua_helper.add_callback(lua, "startTween", function(tag:String, vars:String, values:Any = null, duration:Float, ?options:Any = null)
		{
			var penisExam:Dynamic = LuaUtils.tweenPrepare(tag, vars);
			if (penisExam != null)
			{
				if (values != null)
				{
					var myOptions:LuaTweenOptions = LuaUtils.getLuaTween(options);
					if (tag != null)
					{
						var originalTag:String = tag;
						var storedTag:String = LuaUtils.formatVariable(tag);
						var callbackTag:String = 'tween_' + storedTag;
						var tween:FlxTween = FlxTween.tween(penisExam, values, duration, myOptions != null ? {
							type: myOptions.type,
							framerate: myOptions.framerate,
							ease: myOptions.ease,
							startDelay: myOptions.startDelay,
							loopDelay: myOptions.loopDelay,

							onUpdate: function(twn:FlxTween)
							{
								if (myOptions.onUpdate != null)
									game.callOnLuas(myOptions.onUpdate, [callbackTag, vars]);
							},
							onStart: function(twn:FlxTween)
							{
								if (myOptions.onStart != null)
									game.callOnLuas(myOptions.onStart, [callbackTag, vars]);
							},
							onComplete: function(twn:FlxTween)
							{
								if (twn.type == FlxTweenType.ONESHOT || twn.type == FlxTweenType.BACKWARD)
									LuaUtils.removeTween(storedTag);
								if (myOptions.onComplete != null)
									game.callOnLuas(myOptions.onComplete, [callbackTag, vars]);
							}
						} : {
							onComplete: function(twn:FlxTween)
							{
								if (twn.type == FlxTweenType.ONESHOT || twn.type == FlxTweenType.BACKWARD)
									LuaUtils.removeTween(storedTag);
							}
						});
						LuaUtils.storeTween(storedTag, tween);
						return originalTag;
					}
					else
						FlxTween.tween(penisExam, values, duration, myOptions != null ? {
							type: myOptions.type,
							framerate: myOptions.framerate,
							ease: myOptions.ease,
							startDelay: myOptions.startDelay,
							loopDelay: myOptions.loopDelay,

							onUpdate: function(twn:FlxTween)
							{
								if (myOptions.onUpdate != null)
									game.callOnLuas(myOptions.onUpdate, [null, vars]);
							},
							onStart: function(twn:FlxTween)
							{
								if (myOptions.onStart != null)
									game.callOnLuas(myOptions.onStart, [null, vars]);
							},
							onComplete: function(twn:FlxTween)
							{
								if (myOptions.onComplete != null)
									game.callOnLuas(myOptions.onComplete, [null, vars]);
							}
						} : null);
				}
				else
					luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.starttween_no_values_on_2nd_argument', "startTween: No values on 2nd argument!"), false, false, FlxColor.RED);
			}
			else
				luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.starttween_couldnt_find_object_value', "startTween: Couldnt find object: {1}", [vars]), false, false, FlxColor.RED);
			return null;
		});

		Lua_helper.add_callback(lua, "doTweenProperty", function(tag:String, propertyPath:String, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			if (propertyPath == null) return null;
			var path = propertyPath.trim();
			var separator = path.lastIndexOf('.');
			var objectPath = separator < 0 ? '' : path.substr(0, separator);
			var property = separator < 0 ? path : path.substr(separator + 1);
			if (property.length == 0) return null;
			var values:Dynamic = {};
			Reflect.setField(values, property, value);
			return oldTweenFunction(tag, objectPath, values, duration, ease, 'doTweenProperty');
		});
		Lua_helper.add_callback(lua, "doTweenX", function(tag:String, vars:String, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			return oldTweenFunction(tag, vars, {x: value}, duration, ease, 'doTweenX');
		});
		Lua_helper.add_callback(lua, "doTweenY", function(tag:String, vars:String, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			return oldTweenFunction(tag, vars, {y: value}, duration, ease, 'doTweenY');
		});
		Lua_helper.add_callback(lua, "doTweenAngle", function(tag:String, vars:String, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			return oldTweenFunction(tag, vars, {angle: value}, duration, ease, 'doTweenAngle');
		});
		Lua_helper.add_callback(lua, "doTweenAlpha", function(tag:String, vars:String, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			return oldTweenFunction(tag, vars, {alpha: value}, duration, ease, 'doTweenAlpha');
		});
		Lua_helper.add_callback(lua, "doTweenZoom", function(tag:String, camera:String, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			switch (camera.toLowerCase())
			{
				case 'camgame' | 'game':
					camera = 'camGame';
				case 'camhud' | 'hud':
					camera = 'camHUD';
				case 'camother' | 'other':
					camera = 'camOther';
				default:
					var cam:FlxCamera = MusicBeatState.getVariables().get(camera);
					if (cam == null || !Std.isOfType(cam, FlxCamera))
						camera = 'camGame';
			}
			return oldTweenFunction(tag, camera, {zoom: value}, duration, ease, 'doTweenZoom');
		});
		Lua_helper.add_callback(lua, "doTweenColor", function(tag:String, vars:String, targetColor:String, duration:Float, ?ease:String = 'linear')
		{
			var penisExam:Dynamic = LuaUtils.tweenPrepare(tag, vars);
			if (penisExam != null)
			{
				var curColor:FlxColor = penisExam.color;
				curColor.alphaFloat = penisExam.alpha;

				if (tag != null)
				{
					var originalTag:String = tag;
					var storedTag:String = LuaUtils.formatVariable(tag);
					var tween:FlxTween = FlxTween.color(penisExam, duration, curColor, CoolUtil.colorFromString(targetColor), {
						ease: LuaUtils.getTweenEaseByString(ease),
						onComplete: function(twn:FlxTween)
						{
							LuaUtils.removeTween(storedTag);
							if (game != null)
								game.callOnLuas('onTweenCompleted', [originalTag, vars]);
						}
					});
					LuaUtils.storeTween(storedTag, tween);
					return 'tween_' + storedTag;
				}
				else
					FlxTween.color(penisExam, duration, curColor, CoolUtil.colorFromString(targetColor), {ease: LuaUtils.getTweenEaseByString(ease)});
			}
			else
				luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.dotweencolor_couldnt_find_object_value', "doTweenColor: Couldnt find object: {1}", [vars]), false, false, FlxColor.RED);
			return null;
		});

		// Tween shit, but for strums
		Lua_helper.add_callback(lua, "noteTweenX", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			return noteTweenFunction(tag, note, {x: value}, duration, ease);
		});
		Lua_helper.add_callback(lua, "noteTweenY", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			return noteTweenFunction(tag, note, {y: value}, duration, ease);
		});
		Lua_helper.add_callback(lua, "noteTweenAngle", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			return noteTweenFunction(tag, note, {angle: value}, duration, ease);
		});
		Lua_helper.add_callback(lua, "noteTweenAlpha", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			return noteTweenFunction(tag, note, {alpha: value}, duration, ease);
		});
		Lua_helper.add_callback(lua, "noteTweenDirection", function(tag:String, note:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
		{
			return noteTweenFunction(tag, note, {direction: value}, duration, ease);
		});

		Lua_helper.add_callback(lua, "getStrumLineCount", function():Int
			return PlayState.instance == null ? 0 : PlayState.instance.strumLines.length);
		Lua_helper.add_callback(lua, "getExtraStrumLineCount", function():Int
			return PlayState.instance == null ? 0 : Std.int(Math.max(0, PlayState.instance.strumLines.length - 2)));
		// Runtime visual-only lanes for legacy/custom modcharts. Unlike chart
		// Extra StrumLines, these never receive notes or input ownership.
		Lua_helper.add_callback(lua, "makeLuaStrumLine", function(id:String, ?source:Dynamic = 'player'):Bool
		{
			if (PlayState.instance == null)
				return false;
			var sourceId = 'player';
			if (Std.isOfType(source, Int) || Std.isOfType(source, Float))
				sourceId = Std.int(cast source) == 0 ? 'opponent' : 'player';
			else if (source != null && Std.string(source).trim().length > 0)
				sourceId = Std.string(source);
			var created = PlayState.instance.makeLuaStrumLine(id, sourceId);
			if (!created)
				luaTrace('makeLuaStrumLine: could not create "$id" from "$sourceId"', false, false, FlxColor.YELLOW);
			return created;
		});
		Lua_helper.add_callback(lua, "makeModStrumLine", function(id:String, ?source:Dynamic = 'player'):Bool
		{
			if (PlayState.instance == null || Manager.instance == null)
				return false;
			if (Manager.instance.getNamedPlayfield(id) != null)
				return false;
			var sourceId = 'player';
			if (Std.isOfType(source, Int) || Std.isOfType(source, Float))
				sourceId = Std.int(cast source) == 0 ? 'opponent' : 'player';
			else if (source != null && Std.string(source).trim().length > 0)
				sourceId = Std.string(source);
			if (!PlayState.instance.makeLuaStrumLine(id, sourceId))
				return false;
			var line = PlayState.instance.getStrumLine(id);
			if (line == null || Manager.instance.addPlayerPlayfield(line.id, line.index) == null)
				return false;
			return true;
		});
		Lua_helper.add_callback(lua, "isLuaStrumLine", function(id:String):Bool
			return PlayState.instance != null && PlayState.instance.isLuaStrumLine(id));
		Lua_helper.add_callback(lua, "getStrumLineIndex", function(id:String):Int
		{
			var line = PlayState.instance == null ? null : PlayState.instance.getStrumLine(id);
			return line == null ? -1 : line.index;
		});
		Lua_helper.add_callback(lua, "getStrumLineStrumIndex", function(id:String, lane:Int):Int
		{
			var line = PlayState.instance == null ? null : PlayState.instance.getStrumLine(id);
			return line == null || lane < 0 || lane >= 4 ? -1 : line.index * 4 + lane;
		});
		Lua_helper.add_callback(lua, "getDefaultStrumLineX", function(id:String, lane:Int):Float
		{
			var line = PlayState.instance == null ? null : PlayState.instance.getStrumLine(id);
			return line == null || lane < 0 || lane >= line.defaultX.length ? 0 : line.defaultX[lane];
		});
		Lua_helper.add_callback(lua, "getDefaultStrumLineY", function(id:String, lane:Int):Float
		{
			var line = PlayState.instance == null ? null : PlayState.instance.getStrumLine(id);
			return line == null || lane < 0 || lane >= line.defaultY.length ? 0 : line.defaultY[lane];
		});
		Lua_helper.add_callback(lua, "getStrumLineX", function(id:String, lane:Int):Float
		{
			var line = PlayState.instance == null ? null : PlayState.instance.getStrumLine(id);
			var strum = line == null ? null : line.receptor(lane);
			return strum == null ? 0 : strum.x;
		});
		Lua_helper.add_callback(lua, "getStrumLineY", function(id:String, lane:Int):Float
		{
			var line = PlayState.instance == null ? null : PlayState.instance.getStrumLine(id);
			var strum = line == null ? null : line.receptor(lane);
			return strum == null ? 0 : strum.y;
		});
		Lua_helper.add_callback(lua, "setStrumLinePosition", function(id:String, x:Float, y:Float):Bool
			return PlayState.instance != null && PlayState.instance.setStrumLinePosition(id, x, y));
		Lua_helper.add_callback(lua, "setStrumLineScale", function(id:String, scale:Float):Bool
			return PlayState.instance != null && PlayState.instance.setStrumLineScale(id, scale));
		Lua_helper.add_callback(lua, "setStrumLineSpacing", function(id:String, spacing:Float):Bool
			return PlayState.instance != null && PlayState.instance.setStrumLineSpacing(id, spacing));
		Lua_helper.add_callback(lua, "setStrumLineVisible", function(id:String, visible:Bool):Bool
			return PlayState.instance != null && PlayState.instance.setStrumLineVisible(id, visible));
		Lua_helper.add_callback(lua, "setStrumLineStrumX", function(id:String, lane:Int, value:Float):Bool
		{
			var line = PlayState.instance == null ? null : PlayState.instance.getStrumLine(id);
			var strum = line == null ? null : line.receptor(lane);
			if (strum == null) return false;
			strum.x = value;
			return true;
		});
		Lua_helper.add_callback(lua, "setStrumLineStrumY", function(id:String, lane:Int, value:Float):Bool
		{
			var line = PlayState.instance == null ? null : PlayState.instance.getStrumLine(id);
			var strum = line == null ? null : line.receptor(lane);
			if (strum == null) return false;
			strum.y = value;
			return true;
		});

		Lua_helper.add_callback(lua, "strumLineTweenX", function(tag:String, id:String, lane:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
			return strumLineTweenFunction(tag, id, lane, {x: value}, duration, ease));
		Lua_helper.add_callback(lua, "strumLineTweenY", function(tag:String, id:String, lane:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
			return strumLineTweenFunction(tag, id, lane, {y: value}, duration, ease));
		Lua_helper.add_callback(lua, "strumLineTweenAngle", function(tag:String, id:String, lane:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
			return strumLineTweenFunction(tag, id, lane, {angle: value}, duration, ease));
		Lua_helper.add_callback(lua, "strumLineTweenAlpha", function(tag:String, id:String, lane:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
			return strumLineTweenFunction(tag, id, lane, {alpha: value}, duration, ease));
		Lua_helper.add_callback(lua, "strumLineTweenDirection", function(tag:String, id:String, lane:Int, value:Dynamic, duration:Float, ?ease:String = 'linear')
			return strumLineTweenFunction(tag, id, lane, {direction: value}, duration, ease));
		Lua_helper.add_callback(lua, "mouseClicked", function(?button:String = 'left')
		{
			var click:Bool = FlxG.mouse.justPressed;
			switch (button.trim().toLowerCase())
			{
				case 'middle':
					click = FlxG.mouse.justPressedMiddle;
				case 'right':
					click = FlxG.mouse.justPressedRight;
			}
			return click;
		});
		Lua_helper.add_callback(lua, "mousePressed", function(?button:String = 'left')
		{
			var press:Bool = FlxG.mouse.pressed;
			switch (button.trim().toLowerCase())
			{
				case 'middle':
					press = FlxG.mouse.pressedMiddle;
				case 'right':
					press = FlxG.mouse.pressedRight;
			}
			return press;
		});
		Lua_helper.add_callback(lua, "mouseReleased", function(?button:String = 'left')
		{
			var released:Bool = FlxG.mouse.justReleased;
			switch (button.trim().toLowerCase())
			{
				case 'middle':
					released = FlxG.mouse.justReleasedMiddle;
				case 'right':
					released = FlxG.mouse.justReleasedRight;
			}
			return released;
		});

		Lua_helper.add_callback(lua, "cancelTween", function(tag:String) LuaUtils.cancelTween(tag));

		Lua_helper.add_callback(lua, "runTimer", function(tag:String, time:Float = 1, loops:Int = 1)
		{
			LuaUtils.cancelTimer(tag);
			var variables = MusicBeatState.getVariables();

			var originalTag:String = tag;
			tag = LuaUtils.formatVariable('timer_$tag');
			variables.set(tag, new FlxTimer().start(time, function(tmr:FlxTimer)
			{
				if (tmr.finished)
					variables.remove(tag);
				game.callOnLuas('onTimerCompleted', [originalTag, tmr.loops, tmr.loopsLeft]);
			}, loops));
			return tag;
		});
		Lua_helper.add_callback(lua, "cancelTimer", function(tag:String) LuaUtils.cancelTimer(tag));

		// stupid bietch ass functions
		Lua_helper.add_callback(lua, "addScore", function(value:Int = 0)
		{
			game.songScore += value;
			game.RecalculateRating();
		});
		Lua_helper.add_callback(lua, "addMisses", function(value:Int = 0)
		{
			game.songMisses += value;
			game.RecalculateRating();
		});
		Lua_helper.add_callback(lua, "addHits", function(value:Int = 0)
		{
			game.songHits += value;
			game.RecalculateRating();
		});
		Lua_helper.add_callback(lua, "setScore", function(value:Int = 0)
		{
			game.songScore = value;
			game.RecalculateRating();
		});
		Lua_helper.add_callback(lua, "setMisses", function(value:Int = 0)
		{
			game.songMisses = value;
			game.RecalculateRating();
		});
		Lua_helper.add_callback(lua, "setHits", function(value:Int = 0)
		{
			game.songHits = value;
			game.RecalculateRating();
		});
		Lua_helper.add_callback(lua, "setHealth", function(value:Float = 1)
		{
			if (game == null)
				return warnPlayStateOnly('setHealth');
			game.health = value;
			return true;
		});
		Lua_helper.add_callback(lua, "addHealth", function(value:Float = 0)
		{
			if (game == null)
				return warnPlayStateOnly('addHealth');
			game.health += value;
			return true;
		});
		Lua_helper.add_callback(lua, "getHealth", function()
		{
			if (game == null)
			{
				warnPlayStateOnly('getHealth');
				return 0.0;
			}
			return game.health;
		});

		// Identical functions
		Lua_helper.add_callback(lua, "FlxColor", function(color:String) return FlxColor.fromString(color));
		Lua_helper.add_callback(lua, "getColorFromName", function(color:String) return FlxColor.fromString(color));
		Lua_helper.add_callback(lua, "getColorFromString", function(color:String) return FlxColor.fromString(color));
		Lua_helper.add_callback(lua, "getColorFromHex", function(color:String) return FlxColor.fromString('#$color'));

		// precaching
		Lua_helper.add_callback(lua, "addCharacterToList", function(name:String, type:String)
		{
			var charType:Int = 0;
			switch (type.toLowerCase())
			{
				case 'dad':
					charType = 1;
				case 'gf' | 'girlfriend':
					charType = 2;
			}
			game.addCharacterToList(name, charType);
		});
		Lua_helper.add_callback(lua, "precacheImage", function(name:String, ?allowGPU:Bool = true)
		{
			Paths.image(name, null, allowGPU);
		});
		Lua_helper.add_callback(lua, "precacheSound", function(name:String)
		{
			Paths.sound(name);
		});
		Lua_helper.add_callback(lua, "precacheMusic", function(name:String)
		{
			Paths.music(name);
		});

		// others
		Lua_helper.add_callback(lua, "triggerEvent", function(name:String, ?value1:String = '', ?value2:String = '')
		{
			if (game == null)
				return warnPlayStateOnly('triggerEvent');
			game.triggerEvent(name, value1, value2, Conductor.songPosition);
			return true;
		});

		Lua_helper.add_callback(lua, "startCountdown", function()
		{
			if (game == null)
				return warnPlayStateOnly('startCountdown');
			game.startCountdown();
			return true;
		});
		Lua_helper.add_callback(lua, "endSong", function()
		{
			if (game == null)
				return warnPlayStateOnly('endSong');
			game.KillNotes();
			game.endSong();
			return true;
		});
		Lua_helper.add_callback(lua, "restartSong", function(?skipTransition:Bool = false)
		{
			game.persistentUpdate = false;
			FlxG.camera.followLerp = 0;
			PauseSubState.restartSong(skipTransition);
			return true;
		});
		Lua_helper.add_callback(lua, "exitSong", function(?skipTransition:Bool = false)
		{
			if (skipTransition)
			{
				FlxTransitionableState.skipNextTransIn = true;
				FlxTransitionableState.skipNextTransOut = true;
			}

			if (PlayState.isStoryMode)
				MusicBeatState.switchStateFactory(() -> new StoryMenuState(), StoryMenuState);
			else
				MusicBeatState.switchState(FreeplayStateSelector.create());

			#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

			FlxG.sound.playMusic(Paths.music('freakyMenu'));
			PlayState.changedDifficulty = false;
			PlayState.chartingMode = false;
			game.transitioning = true;
			FlxG.camera.followLerp = 0;
			Mods.loadTopMod();
			return true;
		});
		Lua_helper.add_callback(lua, "getSongPosition", function()
		{
			return Conductor.songPosition;
		});

		Lua_helper.add_callback(lua, "getCharacterX", function(type:String)
		{
			if (game == null)
			{
				warnPlayStateOnly('getCharacterX');
				return 0.0;
			}
			switch (type.toLowerCase())
			{
				case 'dad' | 'opponent':
					return game.dadGroup.x;
				case 'gf' | 'girlfriend':
					return game.gfGroup.x;
				default:
					return game.boyfriendGroup.x;
			}
		});
		Lua_helper.add_callback(lua, "setCharacterX", function(type:String, value:Float)
		{
			if (game == null)
				return warnPlayStateOnly('setCharacterX');
			switch (type.toLowerCase())
			{
				case 'dad' | 'opponent':
					game.dadGroup.x = value;
				case 'gf' | 'girlfriend':
					game.gfGroup.x = value;
				default:
					game.boyfriendGroup.x = value;
			}
			return true;
		});
		Lua_helper.add_callback(lua, "getCharacterY", function(type:String)
		{
			if (game == null)
			{
				warnPlayStateOnly('getCharacterY');
				return 0.0;
			}
			switch (type.toLowerCase())
			{
				case 'dad' | 'opponent':
					return game.dadGroup.y;
				case 'gf' | 'girlfriend':
					return game.gfGroup.y;
				default:
					return game.boyfriendGroup.y;
			}
		});
		Lua_helper.add_callback(lua, "setCharacterY", function(type:String, value:Float)
		{
			if (game == null)
				return warnPlayStateOnly('setCharacterY');
			switch (type.toLowerCase())
			{
				case 'dad' | 'opponent':
					game.dadGroup.y = value;
				case 'gf' | 'girlfriend':
					game.gfGroup.y = value;
				default:
					game.boyfriendGroup.y = value;
			}
			return true;
		});
		Lua_helper.add_callback(lua, "cameraSetTarget", function(target:String)
		{
			switch (target.trim().toLowerCase())
			{
				case 'gf', 'girlfriend':
					game.moveCameraToGirlfriend();
				case 'dad', 'opponent':
					game.moveCamera(true);
				default:
					game.moveCamera(false);
			}
		});

		Lua_helper.add_callback(lua, "setCameraScroll", function(x:Float, y:Float)
		{
			#if mobile
			FlxG.camera.scroll.set(x - MobileScaleMode.getSafeWidth() / 2, y - MobileScaleMode.getSafeHeight() / 2);
			#else
			FlxG.camera.scroll.set(x - FlxG.width / 2, y - FlxG.height / 2);
			#end
		});
		Lua_helper.add_callback(lua, "setCameraFollowPoint", function(x:Float, y:Float) game.camFollow.setPosition(x, y));
		Lua_helper.add_callback(lua, "addCameraScroll", function(?x:Float = 0, ?y:Float = 0) FlxG.camera.scroll.add(x, y));
		Lua_helper.add_callback(lua, "addCameraFollowPoint", function(?x:Float = 0, ?y:Float = 0)
		{
			game.camFollow.x += x;
			game.camFollow.y += y;
		});
		Lua_helper.add_callback(lua, "getCameraScrollX", () -> {
			#if mobile
			return FlxG.camera.scroll.x + MobileScaleMode.getSafeWidth() / 2;
			#else
			return FlxG.camera.scroll.x + FlxG.width / 2;
			#end
		});
		Lua_helper.add_callback(lua, "getCameraScrollY", () -> {
			#if mobile
			return FlxG.camera.scroll.y + MobileScaleMode.getSafeHeight() / 2;
			#else
			return FlxG.camera.scroll.y + FlxG.height / 2;
			#end
		});
		Lua_helper.add_callback(lua, "getCameraFollowX", () -> game.camFollow.x);
		Lua_helper.add_callback(lua, "getCameraFollowY", () -> game.camFollow.y);

		Lua_helper.add_callback(lua, "cameraShake", function(camera:String, intensity:Float, duration:Float)
		{
			LuaUtils.cameraFromString(camera).shake(intensity, duration);
		});

		Lua_helper.add_callback(lua, "cameraFlash", function(camera:String, color:String, duration:Float, forced:Bool)
		{
			LuaUtils.cameraFromString(camera).flash(CoolUtil.colorFromString(color), duration, null, forced);
		});
		Lua_helper.add_callback(lua, "cameraFade", function(camera:String, color:String, duration:Float, forced:Bool, ?fadeOut:Bool = false)
		{
			LuaUtils.cameraFromString(camera).fade(CoolUtil.colorFromString(color), duration, fadeOut, null, forced);
		});
		Lua_helper.add_callback(lua, "setRatingPercent", function(value:Float)
		{
			game.ratingPercent = value;
			game.setOnScripts('rating', game.ratingPercent);
		});
		Lua_helper.add_callback(lua, "setRatingName", function(value:String)
		{
			game.ratingName = value;
			game.setOnScripts('ratingName', game.ratingName);
		});
		Lua_helper.add_callback(lua, "setRatingFC", function(value:String)
		{
			game.ratingFC = value;
			game.setOnScripts('ratingFC', game.ratingFC);
		});
		Lua_helper.add_callback(lua, "updateScoreText", function() game.updateScoreText());
		Lua_helper.add_callback(lua, "mouseOverlapsCameraSprite", function(tag:String, ?cameraName:String = 'hud', ?crtCurveY:Float = 0):Bool
		{
			var camera:FlxCamera = LuaUtils.cameraFromString(cameraName);
			var target:Dynamic = LuaUtils.getObjectDirectly(tag);
			if (!Std.isOfType(target, flixel.FlxSprite)) return false;
			var sprite:flixel.FlxSprite = cast target;
			if (camera == null || camera.flashSprite == null || camera.canvas == null || FlxG.stage == null)
				return false;
			var point = camera.flashSprite.globalToLocal(new openfl.geom.Point(FlxG.stage.mouseX, FlxG.stage.mouseY));
			var width:Float = camera.width * camera.initialZoom * FlxG.scaleMode.scale.x;
			var height:Float = camera.height * camera.initialZoom * FlxG.scaleMode.scale.y;
			if (width <= 0 || height <= 0) return false;
			if (crtCurveY > 0 && camera.filtersEnabled && camera.filters != null && camera.filters.length > 0)
			{
				// Legacy Genesis CRT mapping; these values mirror that shader's UV transform.
				final overscan:Float = 1.18;
				final horizontalCurve:Float = 3.0;
				final uvScale:Float = 0.46;
				var x:Float = point.x / width * 2 * overscan;
				var y:Float = point.y / height * 2 * overscan;
				x *= 1 + (y / horizontalCurve) * (y / horizontalCurve);
				y *= 1 + (x / crtCurveY) * (x / crtCurveY);
				point.x = x * uvScale * width;
				point.y = y * uvScale * height;
			}
			point = camera.canvas.globalToLocal(camera.flashSprite.localToGlobal(point));
			var pos = sprite.getScreenPosition(null, camera);
			var hit = point.x >= pos.x && point.x <= pos.x + sprite.width && point.y >= pos.y && point.y <= pos.y + sprite.height;
			pos.put();
			return hit;
		});
		Lua_helper.add_callback(lua, "getMouseX", function(?camera:String = 'game')
		{
			var cam:FlxCamera = LuaUtils.cameraFromString(camera);
			return backend.PointerCompat.legacyScreenPosition(FlxG.mouse, cam).x;
		});
		Lua_helper.add_callback(lua, "getMouseY", function(?camera:String = 'game')
		{
			var cam:FlxCamera = LuaUtils.cameraFromString(camera);
			return backend.PointerCompat.legacyScreenPosition(FlxG.mouse, cam).y;
		});

		Lua_helper.add_callback(lua, "getMidpointX", function(variable:String)
		{
			var split:Array<String> = variable.split('.');
			var obj:FlxObject = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				obj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}
			if (obj != null)
				return obj.getMidpoint().x;

			return 0;
		});
		Lua_helper.add_callback(lua, "getMidpointY", function(variable:String)
		{
			var split:Array<String> = variable.split('.');
			var obj:FlxObject = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				obj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}
			if (obj != null)
				return obj.getMidpoint().y;

			return 0;
		});
		Lua_helper.add_callback(lua, "getGraphicMidpointX", function(variable:String)
		{
			var split:Array<String> = variable.split('.');
			var obj:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				obj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}
			if (obj != null)
				return obj.getGraphicMidpoint().x;

			return 0;
		});
		Lua_helper.add_callback(lua, "getGraphicMidpointY", function(variable:String)
		{
			var split:Array<String> = variable.split('.');
			var obj:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				obj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}
			if (obj != null)
				return obj.getGraphicMidpoint().y;

			return 0;
		});
		Lua_helper.add_callback(lua, "getScreenPositionX", function(variable:String, ?camera:String = 'game')
		{
			var split:Array<String> = variable.split('.');
			var obj:FlxObject = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				obj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}
			if (obj != null)
				return obj.getScreenPosition(LuaUtils.cameraFromString(camera)).x;

			return 0;
		});
		Lua_helper.add_callback(lua, "getScreenPositionY", function(variable:String, ?camera:String = 'game')
		{
			var split:Array<String> = variable.split('.');
			var obj:FlxObject = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				obj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}
			if (obj != null)
				return obj.getScreenPosition(LuaUtils.cameraFromString(camera)).y;

			return 0;
		});
		Lua_helper.add_callback(lua, "characterDance", function(character:String)
		{
			switch (character.toLowerCase())
			{
				case 'dad':
					game.dad.dance();
				case 'gf' | 'girlfriend':
					if (game.gf != null)
						game.gf.dance();
				default:
					game.boyfriend.dance();
			}
		});

		Lua_helper.add_callback(lua, "makeLuaSprite", function(tag:String, ?image:String = null, ?x:Float = 0, ?y:Float = 0, ?spriteType:String = 'image')
		{
			tag = tag.replace('.', '');
			if (spriteType != null && spriteType.toLowerCase() == 'video')
			{
				#if VIDEOS_ALLOWED
				VideoFunctions.createLuaVideoSprite(tag, image, x, y, this);
				#else
				luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.playluavideosprite_video_support_is_not_enabled', "makeLuaSprite: Video support is not enabled!"), false, false, FlxColor.RED);
				#end
				return;
			}

			LuaUtils.destroyObject(tag);
			var leSprite:ModchartSprite = new ModchartSprite(x, y);
			if (image != null && image.length > 0)
			{
				leSprite.loadGraphic(Paths.image(image));
			}
			MusicBeatState.getVariables().set(tag, leSprite);
			LuaUtils.registerLegacyLuaSprite(tag, leSprite);
			leSprite.active = true;
		});
		Lua_helper.add_callback(lua, "makeAnimatedLuaSprite",
			function(tag:String, ?image:String = null, ?x:Float = 0, ?y:Float = 0, ?spriteType:String = 'auto')
			{
				tag = tag.replace('.', '');
				LuaUtils.destroyObject(tag);
				var leSprite:ModchartSprite = new ModchartSprite(x, y);

				if (image != null && image.length > 0)
				{
					LuaUtils.loadFrames(leSprite, image, spriteType);
				}
				MusicBeatState.getVariables().set(tag, leSprite);
				LuaUtils.registerLegacyLuaSprite(tag, leSprite);
			});

		Lua_helper.add_callback(lua, "makeGraphic", function(obj:String, width:Int = 256, height:Int = 256, color:String = 'FFFFFF')
		{
			var spr:FlxSprite = LuaUtils.getObjectDirectly(obj);
			if (spr != null)
				spr.makeGraphic(width, height, CoolUtil.colorFromString(color));
		});
		Lua_helper.add_callback(lua, "addAnimationByPrefix", function(obj:String, name:String, prefix:String, framerate:Float = 24, loop:Bool = true)
		{
			var obj:FlxSprite = cast LuaUtils.getObjectDirectly(obj);
			if (obj != null && obj.animation != null)
			{
				obj.animation.addByPrefix(name, prefix, framerate, loop);
				if (obj.animation.curAnim == null)
				{
					var dyn:Dynamic = cast obj;
					if (dyn.playAnim != null)
						dyn.playAnim(name, true);
					else
						dyn.animation.play(name, true);
				}
				return true;
			}
			return false;
		});

		Lua_helper.add_callback(lua, "addAnimation", function(obj:String, name:String, frames:Any, framerate:Float = 24, loop:Bool = true)
		{
			return LuaUtils.addAnimByIndices(obj, name, null, frames, framerate, loop);
		});

		Lua_helper.add_callback(lua, "addAnimationByIndices",
			function(obj:String, name:String, prefix:String, indices:Any, framerate:Float = 24, loop:Bool = false)
			{
				return LuaUtils.addAnimByIndices(obj, name, prefix, indices, framerate, loop);
			});

		Lua_helper.add_callback(lua, "playAnim", function(obj:String, name:String, ?forced:Bool = false, ?reverse:Bool = false, ?startFrame:Int = 0)
		{
			var obj:Dynamic = LuaUtils.getObjectDirectly(obj);
			if (obj.playAnim != null)
			{
				obj.playAnim(name, forced, reverse, startFrame);
				return true;
			}
			else
			{
				if (obj.anim != null)
					obj.anim.play(name, forced, reverse, startFrame); // FlxAnimate
				else
					obj.animation.play(name, forced, reverse, startFrame);
				return true;
			}
			return false;
		});
		Lua_helper.add_callback(lua, "addOffset", function(obj:String, anim:String, x:Float, y:Float)
		{
			var obj:Dynamic = LuaUtils.getObjectDirectly(obj);
			if (obj != null && obj.addOffset != null)
			{
				obj.addOffset(anim, x, y);
				return true;
			}
			return false;
		});

		Lua_helper.add_callback(lua, "setScrollFactor", function(obj:String, scrollX:Float, scrollY:Float)
		{
			if (game.getLuaObject(obj) != null)
			{
				game.getLuaObject(obj).scrollFactor.set(scrollX, scrollY);
				return;
			}

			var object:FlxObject = Reflect.getProperty(LuaUtils.getTargetInstance(), obj);
			if (object != null)
			{
				object.scrollFactor.set(scrollX, scrollY);
			}
		});
		Lua_helper.add_callback(lua, "addLuaSprite", function(tag:String, ?inFront:Bool = false)
		{
			#if VIDEOS_ALLOWED
			if (VideoFunctions.addLuaVideoSprite(tag, inFront))
				return;
			#end

			var mySprite:FlxSprite = MusicBeatState.getVariables().get(tag);
			if (mySprite == null)
				return;

			var instance = LuaUtils.getTargetInstance();
			if (inFront)
				instance.add(mySprite);
			else
			{
				if (PlayState.instance == null || !PlayState.instance.isDead)
					instance.insert(instance.members.indexOf(LuaUtils.getLowestCharacterGroup()), mySprite);
				else
					GameOverSubstate.instance.insert(GameOverSubstate.instance.members.indexOf(GameOverSubstate.instance.boyfriend), mySprite);
			}
		});
		Lua_helper.add_callback(lua, "setGraphicSize", function(obj:String, x:Float, y:Float = 0, updateHitbox:Bool = true)
		{
			if (game.getLuaObject(obj) != null)
			{
				var shit:FlxSprite = game.getLuaObject(obj);
				shit.setGraphicSize(x, y);
				if (updateHitbox)
					shit.updateHitbox();
				return;
			}

			var split:Array<String> = obj.split('.');
			var poop:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				poop = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (poop != null)
			{
				poop.setGraphicSize(x, y);
				if (updateHitbox)
					poop.updateHitbox();
				return;
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.setgraphicsize_couldnt_find_object_value', "setGraphicSize: Couldnt find object: {1}", [obj]), false, false, FlxColor.RED);
		});
		Lua_helper.add_callback(lua, "scaleObject", function(obj:String, x:Float, y:Float, updateHitbox:Bool = true)
		{
			if (game.getLuaObject(obj) != null)
			{
				var shit:FlxSprite = game.getLuaObject(obj);
				shit.scale.set(x, y);
				if (updateHitbox)
					shit.updateHitbox();
				return;
			}

			var split:Array<String> = obj.split('.');
			var poop:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				poop = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (poop != null)
			{
				poop.scale.set(x, y);
				if (updateHitbox)
					poop.updateHitbox();
				return;
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.scaleobject_couldnt_find_object_value', "scaleObject: Couldnt find object: {1}", [obj]), false, false, FlxColor.RED);
		});
		Lua_helper.add_callback(lua, "updateHitbox", function(obj:String)
		{
			if (game.getLuaObject(obj) != null)
			{
				var shit:FlxSprite = game.getLuaObject(obj);
				shit.updateHitbox();
				return;
			}

			var split:Array<String> = obj.split('.');
			var poop:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				poop = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (poop != null)
			{
				poop.updateHitbox();
				return;
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.updatehitbox_couldnt_find_object_value', "updateHitbox: Couldnt find object: {1}", [obj]), false, false, FlxColor.RED);
		});

		Lua_helper.add_callback(lua, "removeLuaSprite", function(tag:String, destroy:Bool = true, ?group:String = null)
		{
			#if VIDEOS_ALLOWED
			if (VideoFunctions.isLuaVideoSprite(MusicBeatState.getVariables().get(tag)))
			{
				if (destroy)
					VideoFunctions.destroyLuaVideoSprite(tag);
				else
				{
					var video:FlxBasic = cast MusicBeatState.getVariables().get(tag);
					LuaUtils.getTargetInstance().remove(video, true);
				}
				return;
			}
			#end

			var obj:FlxSprite = LuaUtils.getObjectDirectly(tag);
			if (obj == null || obj.destroy == null)
				return;

			var groupObj:Dynamic = null;
			if (group == null)
				groupObj = CustomSubstate.instance != null && CustomSubstate.instance.members.contains(obj)
					? CustomSubstate.instance : LuaUtils.getTargetInstance();
			else
				groupObj = LuaUtils.getObjectDirectly(group);

			groupObj.remove(obj, true);
			if (destroy)
			{
				LuaUtils.unregisterLegacyLuaObject(tag, obj);
				MusicBeatState.getVariables().remove(tag);
				obj.destroy();
			}
		});

		Lua_helper.add_callback(lua, "luaSpriteExists", function(tag:String)
		{
			var obj:FlxSprite = MusicBeatState.getVariables().get(tag);
			return (obj != null && (Std.isOfType(obj, ModchartSprite) || Std.isOfType(obj, ModchartAnimateSprite)
				#if VIDEOS_ALLOWED
				|| VideoFunctions.isLuaVideoSprite(obj)
				#end
			));
		});
		Lua_helper.add_callback(lua, "luaTextExists", function(tag:String)
		{
			var obj:FlxText = MusicBeatState.getVariables().get(tag);
			return (obj != null && Std.isOfType(obj, FlxText));
		});
		Lua_helper.add_callback(lua, "luaSoundExists", function(tag:String)
		{
			var obj:FlxSound = MusicBeatState.getVariables().get('sound_$tag');
			return (obj != null && Std.isOfType(obj, FlxSound));
		});

		Lua_helper.add_callback(lua, "setHealthBarColors", function(left:String, right:String)
		{
			var left_color:Null<FlxColor> = null;
			var right_color:Null<FlxColor> = null;
			if (left != null && left != '')
				left_color = CoolUtil.colorFromString(left);
			if (right != null && right != '')
				right_color = CoolUtil.colorFromString(right);
			game.healthBar.setColors(left_color, right_color);
		});
		Lua_helper.add_callback(lua, "setTimeBarColors", function(left:String, right:String)
		{
			var left_color:Null<FlxColor> = null;
			var right_color:Null<FlxColor> = null;
			if (left != null && left != '')
				left_color = CoolUtil.colorFromString(left);
			if (right != null && right != '')
				right_color = CoolUtil.colorFromString(right);
			game.timeBar.setColors(left_color, right_color);
		});

		Lua_helper.add_callback(lua, "setObjectCamera", function(obj:String, camera:String = 'game')
		{
			var real:FlxBasic = game.getLuaObject(obj);
			if (real != null)
			{
				real.cameras = [LuaUtils.cameraFromString(camera)];
				return true;
			}

			var split:Array<String> = obj.split('.');
			var object:FlxBasic = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				object = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (object != null)
			{
				object.cameras = [LuaUtils.cameraFromString(camera)];
				return true;
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.setcamera_missing_object', "setObjectCamera: Object {1} doesn't exist!", [obj]), false, false, FlxColor.RED);
			return false;
		});
		Lua_helper.add_callback(lua, "setBlendMode", function(obj:String, blend:String = '')
		{
			var real:FlxSprite = game.getLuaObject(obj);
			if (real != null)
			{
				real.blend = LuaUtils.blendModeFromString(blend);
				return true;
			}

			var split:Array<String> = obj.split('.');
			var spr:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				spr = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (spr != null)
			{
				spr.blend = LuaUtils.blendModeFromString(blend);
				return true;
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.setblendmode_object_value_doesn_t_exist', "setBlendMode: Object {1} doesn't exist!", [obj]), false, false, FlxColor.RED);
			return false;
		});
		Lua_helper.add_callback(lua, "screenCenter", function(obj:String, pos:String = 'xy')
		{
			var spr:FlxObject = game.getLuaObject(obj);

			if (spr == null)
			{
				var split:Array<String> = obj.split('.');
				spr = LuaUtils.getObjectDirectly(split[0]);
				if (split.length > 1)
				{
					spr = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
				}
			}

			if (spr != null)
			{
				switch (pos.trim().toLowerCase())
				{
					case 'x':
						spr.screenCenter(X);
						return;
					case 'y':
						spr.screenCenter(Y);
						return;
					default:
						spr.screenCenter(XY);
						return;
				}
			}
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.screencenter_object_value_doesn_t_exist', "screenCenter: Object {1} doesn't exist!", [obj]), false, false, FlxColor.RED);
		});
		Lua_helper.add_callback(lua, "objectsOverlap", function(obj1:String, obj2:String)
		{
			var namesArray:Array<String> = [obj1, obj2];
			var objectsArray:Array<FlxBasic> = [];
			for (i in 0...namesArray.length)
			{
				var real:FlxBasic = game.getLuaObject(namesArray[i]);
				if (real != null)
					objectsArray.push(real);
				else
					objectsArray.push(Reflect.getProperty(LuaUtils.getTargetInstance(), namesArray[i]));
			}
			return (!objectsArray.contains(null) && FlxG.overlap(objectsArray[0], objectsArray[1]));
		});
		Lua_helper.add_callback(lua, "getPixelColor", function(obj:String, x:Int, y:Int)
		{
			var split:Array<String> = obj.split('.');
			var spr:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if (split.length > 1)
			{
				spr = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length - 1]);
			}

			if (spr != null)
				return spr.pixels.getPixel32(x, y);
			return FlxColor.BLACK;
		});
		Lua_helper.add_callback(lua, "startDialogue", function(dialogueFile:String, ?music:String = null)
		{
			var path:String;
			var songPath:String = Paths.formatToSongPath(Song.loadedSongName);
			#if TRANSLATIONS_ALLOWED
			path = Paths.getPath('data/$songPath/${dialogueFile}_${ClientPrefs.data.language}.json', TEXT);
			#if MODS_ALLOWED
			if (!FileSystem.exists(path))
			#else
			if (!Assets.exists(path, TEXT))
			#end
			#end
			path = Paths.getPath('data/$songPath/$dialogueFile.json', TEXT);

			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.dialogue_loading', "startDialogue: Trying to load dialogue: {1}", [path]));

			#if MODS_ALLOWED
			if (FileSystem.exists(path))
			#else
			if (Assets.exists(path, TEXT))
			#end
			{
				var shit:DialogueFile = DialogueBoxPsych.parseDialogue(path);
				if (shit.dialogue.length > 0)
				{
					game.startDialogue(shit, music);
					luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.dialogue_loaded', "startDialogue: Successfully loaded dialogue"), false, false, FlxColor.GREEN);
					return true;
				}
				else
					luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.startdialogue_invalid_dialogue', "startDialogue: Your dialogue file is badly formatted!"), false, false, FlxColor.RED);
			}
		else
		{
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.startdialogue_dialogue_file_not_found', "startDialogue: Dialogue file not found"), false, false, FlxColor.RED);
			if (game.endingSong)
				game.endSong();
			else
				game.startCountdown();
		}
			return false;
		});
		Lua_helper.add_callback(lua, "startVideo",
			function(videoFile:String, ?canSkip:Bool = true, ?forMidSong:Bool = false, ?shouldLoop:Bool = false, ?playOnLoad:Bool = true)
			{
				#if VIDEOS_ALLOWED
				if (FileSystem.exists(Paths.video(videoFile)))
				{
					var path = Paths.video(videoFile);
					if (game.deduplicateLuaVideo && game.videoCutscene != null && game.luaVideoRequest == path && game.videoCutscene.videoName == path)
						return true;
					if (game.videoCutscene != null)
					{
						game.remove(game.videoCutscene);
						game.videoCutscene.destroy();
					}
					game.videoCutscene = game.startVideo(videoFile, forMidSong, canSkip, shouldLoop, playOnLoad);
					if (game.deduplicateLuaVideo) game.luaVideoRequest = game.videoCutscene != null ? path : null;
					return true;
				}
				else
				{
					luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.startvideo_video_file_not_found_value', "startVideo: Video file not found: {1}", [videoFile]), false, false, FlxColor.RED);
				}
				return false;
				#else
				PlayState.instance.inCutscene = true;
				new FlxTimer().start(0.1, function(tmr:FlxTimer)
				{
					PlayState.instance.inCutscene = false;
					if (game.endingSong)
						game.endSong();
					else
						game.startCountdown();
				});
				return true;
				#end
			});

		Lua_helper.add_callback(lua, "playMusic", function(sound:String, ?volume:Float = 1, ?loop:Bool = false)
		{
			FlxG.sound.playMusic(Paths.music(sound), volume, loop);
		});
		Lua_helper.add_callback(lua, "playSound", function(sound:String, ?volume:Float = 1, ?tag:String = null, ?loop:Bool = false)
		{
			if (tag != null && tag.length > 0)
			{
				var originalTag:String = tag;
				tag = LuaUtils.formatVariable('sound_$tag');
				var variables = MusicBeatState.getVariables();
				var oldSnd = variables.get(tag);
				if (oldSnd != null)
				{
					oldSnd.stop();
					oldSnd.destroy();
				}

				variables.set(tag, FlxG.sound.play(Paths.sound(sound), volume, loop, null, true, function()
				{
					if (!loop)
						variables.remove(tag);
					if (game != null)
						game.callOnLuas('onSoundFinished', [originalTag]);
				}));
				return tag;
			}
			FlxG.sound.play(Paths.sound(sound), volume);
			return null;
		});
		Lua_helper.add_callback(lua, "stopSound", function(tag:String)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
					FlxG.sound.music.stop();
			}
			else
			{
				tag = LuaUtils.formatVariable('sound_$tag');
				var variables = MusicBeatState.getVariables();
				var snd:FlxSound = variables.get(tag);
				if (snd != null)
				{
					snd.stop();
					variables.remove(tag);
				}
			}
		});
		Lua_helper.add_callback(lua, "pauseSound", function(tag:String)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
					FlxG.sound.music.pause();
			}
			else
			{
				tag = LuaUtils.formatVariable('sound_$tag');
				var snd:FlxSound = MusicBeatState.getVariables().get(tag);
				if (snd != null)
					snd.pause();
			}
		});
		Lua_helper.add_callback(lua, "resumeSound", function(tag:String)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
					FlxG.sound.music.play();
			}
			else
			{
				tag = LuaUtils.formatVariable('sound_$tag');
				var snd:FlxSound = MusicBeatState.getVariables().get(tag);
				if (snd != null)
					snd.play();
			}
		});
		Lua_helper.add_callback(lua, "soundFadeIn", function(tag:String, duration:Float, fromValue:Float = 0, toValue:Float = 1)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
					FlxG.sound.music.fadeIn(duration, fromValue, toValue);
			}
			else
			{
				tag = LuaUtils.formatVariable('sound_$tag');
				var snd:FlxSound = MusicBeatState.getVariables().get(tag);
				if (snd != null)
					snd.fadeIn(duration, fromValue, toValue);
			}
		});
		Lua_helper.add_callback(lua, "soundFadeOut", function(tag:String, duration:Float, toValue:Float = 0)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
					FlxG.sound.music.fadeOut(duration, toValue);
			}
			else
			{
				tag = LuaUtils.formatVariable('sound_$tag');
				var snd:FlxSound = MusicBeatState.getVariables().get(tag);
				if (snd != null)
					snd.fadeOut(duration, toValue);
			}
		});
		Lua_helper.add_callback(lua, "soundFadeCancel", function(tag:String)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null && FlxG.sound.music.fadeTween != null)
					FlxG.sound.music.fadeTween.cancel();
			}
			else
			{
				tag = LuaUtils.formatVariable('sound_$tag');
				var snd:FlxSound = MusicBeatState.getVariables().get(tag);
				if (snd != null && snd.fadeTween != null)
					snd.fadeTween.cancel();
			}
		});
		Lua_helper.add_callback(lua, "getSoundVolume", function(tag:String)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
					return FlxG.sound.music.volume;
			}
			else
			{
				tag = LuaUtils.formatVariable('sound_$tag');
				var snd:FlxSound = MusicBeatState.getVariables().get(tag);
				if (snd != null)
					return snd.volume;
			}
			return 0;
		});
		Lua_helper.add_callback(lua, "setSoundVolume", function(tag:String, value:Float)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
					FlxG.sound.music.volume = value;
				return;
			}
			tag = LuaUtils.formatVariable('sound_$tag');
			var snd:FlxSound = MusicBeatState.getVariables().get(tag);
			if (snd != null)
				snd.volume = value;
		});
		Lua_helper.add_callback(lua, "getSoundTime", function(tag:String)
		{
			if (tag == null || tag.length < 1)
			{
				return FlxG.sound.music != null ? FlxG.sound.music.time : 0;
			}
			tag = LuaUtils.formatVariable('sound_$tag');
			var snd:FlxSound = MusicBeatState.getVariables().get(tag);
			return snd != null ? snd.time : 0;
		});
		Lua_helper.add_callback(lua, "setSoundTime", function(tag:String, value:Float)
		{
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
				{
					FlxG.sound.music.time = value;
					return;
				}
			}
			else
			{
				tag = LuaUtils.formatVariable('sound_$tag');
				var snd:FlxSound = MusicBeatState.getVariables().get(tag);
				if (snd != null)
					snd.time = value;
			}
		});
		Lua_helper.add_callback(lua, "getSoundPitch", function(tag:String)
		{
			#if FLX_PITCH
			tag = LuaUtils.formatVariable('sound_$tag');
			var snd:FlxSound = MusicBeatState.getVariables().get(tag);
			return snd != null ? snd.pitch : 1;
			#else
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.getsoundpitch_unsupported', "getSoundPitch: Sound Pitch is not supported on this platform!"), false, false, FlxColor.RED);
			return 1;
			#end
		});
		Lua_helper.add_callback(lua, "setSoundPitch", function(tag:String, value:Float, ?doPause:Bool = false)
		{
			#if FLX_PITCH
			if (tag == null || tag.length < 1)
			{
				if (FlxG.sound.music != null)
				{
					var wasResumed:Bool = FlxG.sound.music.playing;
					if (doPause)
						FlxG.sound.music.pause();
					FlxG.sound.music.pitch = value;
					if (doPause && wasResumed)
						FlxG.sound.music.play();
				}
				return;
			}
			tag = LuaUtils.formatVariable('sound_$tag');
			var snd:FlxSound = MusicBeatState.getVariables().get(tag);
			if (snd != null)
			{
				var wasResumed:Bool = snd.playing;
				if (doPause)
					snd.pause();
				snd.pitch = value;
				if (doPause && wasResumed)
					snd.play();
			}
			#else
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.setsoundpitch_unsupported', "setSoundPitch: Sound Pitch is not supported on this platform!"), false, false, FlxColor.RED);
			#end
		});

		// mod settings
		addLocalCallback("getModSetting", function(saveTag:String, ?modName:String = null)
		{
			#if MODS_ALLOWED
			if (modName == null)
			{
				if (this.modFolder == null)
				{
					FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.getmodsetting_missing_mod_folder', "getModSetting: Argument #2 is null and script is not inside a packed Mod folder!"), false, false, FlxColor.RED);
					return null;
				}
				modName = this.modFolder;
			}
			return LuaUtils.getModSetting(saveTag, modName);
			#else
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.mod_settings_disabled', "getModSetting: Mods are disabled in this build!"), false, false, FlxColor.RED);
			#end
		});
		//

		Lua_helper.add_callback(lua, "debugPrint", function(text:Dynamic = '', color:String = 'WHITE')
		{
			var flxColor = CoolUtil.colorFromString(color);
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(text, flxColor);
			else
				luaTrace(Std.string(text), true, false, flxColor);
		});

		Lua_helper.add_callback(lua, "setModAutor", function(text:String = '')
		{
			if (Main.fpsVar != null)
			{
				Main.fpsVar.modAuthor = text;
			}
		});

		addLocalCallback("close", function()
		{
			closed = true;
			trace('Closing script $scriptName');
			return closed;
		});

		// Memory Manager callbacks (Android optimization)
		#if android
		addLocalCallback("removeImageFromMemory", function(path:String, ?removeInstantly:Bool = true)
		{
			backend.MemoryManager.removeImageFromMemory(path, removeInstantly);
		});

		addLocalCallback("removeImagesFromMemory", function(paths:Array<String>, ?removeInstantly:Bool = true)
		{
			backend.MemoryManager.removeImagesFromMemory(paths, removeInstantly);
		});

		addLocalCallback("removeCharacterFromMemory", function(characterName:String, ?removeInstantly:Bool = true)
		{
			backend.MemoryManager.removeCharacterFromMemory(characterName, removeInstantly);
		});

		addLocalCallback("clearUnusedUI", function()
		{
			backend.MemoryManager.clearUnusedUI();
		});

		addLocalCallback("clearPreloadedCharacters", function()
		{
			backend.MemoryManager.clearPreloadedCharacters();
		});

		addLocalCallback("aggressiveMemoryCleanup", function()
		{
			backend.MemoryManager.aggressiveCleanup();
		});

		addLocalCallback("getMemoryUsage", function()
		{
			return backend.MemoryManager.getMemoryUsage();
		});

		addLocalCallback("reportMemoryUsage", function()
		{
			backend.MemoryManager.reportMemoryUsage();
		});

		addLocalCallback("clearShaders", function()
		{
			backend.MemoryManager.clearShaders();
		});

		addLocalCallback("autoMonitorMemory", function(?thresholdMB:Float = 500)
		{
			backend.MemoryManager.autoMonitor(thresholdMB);
		});
		#end

		#if DISCORD_ALLOWED DiscordClient.addLuaCallbacks(lua); #end
		#if ACHIEVEMENTS_ALLOWED Achievements.addLuaCallbacks(lua); #end
		// Keep the API available in builds without language packs; getPhrase then
		// returns the supplied fallback instead of leaving Lua calls undefined.
		Language.addLuaCallbacks(lua);
		HScript.implement(this);
		#if flxanimate FlxAnimateFunctions.implement(this); #end
		ReflectionFunctions.implement(this);
		TextFunctions.implement(this);
		ExtraFunctions.implement(this);
		CustomSubstate.implement(this);
		ShaderFunctions.implement(this);
		ActorFrameFunctions.implement(this);
		DeprecatedFunctions.implement(this);
		LegacyFunctions.implement(this);
		#if MODCHART_ALLOWED ModchartFunctions.implement(this); ZoroFunctions.implement(this); #end
		#if WINDOWS_FUNCTIONS_ALLOWED WindowFunctions.implement(this); #end
		MobileFunctions.implement(this);
		#if android AndroidFunctions.implement(this); #end
		VideoFunctions.implement(this);

		for (name => func in customFunctions)
		{
			if (func != null)
				Lua_helper.add_callback(lua, name, func);
		}

		#if MODS_ALLOWED
		installModExtensionLoader();
		#end

		try
		{
			var isString:Bool = previewMode || !FileSystem.exists(scriptName);
			var result:Dynamic = null;
			lastCalledScript = this;
			if (previewMode)
				LuaL.dostring(lua, "local ticks=0; debug.sethook(function() ticks=ticks+1; if ticks>200 then error('Preview instruction limit reached') end end, '', 10000)");
			if (!isString)
			{
				loadNotitgDataPrelude(scriptName);
				result = LuaL.dofile(lua, scriptName);
			}
			else
				result = LuaL.dostring(lua, previewMode ? previewCode : scriptName);

			var resultStr:String = Lua.tostring(lua, -1);
			if (resultStr != null && result != 0)
			{
				trace(resultStr);
				if (previewMode) {
					previewError = resultStr;
					stop();
					return;
				}
				#if (desktop || mobile)
				CoolUtil.showPopUp(Language.getPhrase('errors.scripting.lua.load_error_message', '{1}\n\n{2}', [scriptName, ScriptErrorTranslator.lua(resultStr)]),
					Language.getPhrase('errors.scripting.lua.load_error_title', 'Error on Lua script!'));
				#else
				luaTrace(Language.getPhrase('errors.scripting.raw_error_with_source', '{1}\n{2}', [scriptName, ScriptErrorTranslator.lua(resultStr)]), true, false, FlxColor.RED);
				#end
				stop();
				return;
			}
			if (isString)
				scriptName = 'unknown';

			ActorFrameFunctions.installHooks(this);
		}
		catch (e:Dynamic)
		{
			trace(e);
			if (previewMode) previewError = Std.string(e);
			stop();
			return;
		}
		trace('Lua file loaded succesfully:' + scriptName);

		if (autoCallOnCreate)
			call('onCreate', []);
	}

	#if MODS_ALLOWED
	function installModExtensionLoader():Void
	{
		addLocalCallback("__resolveModModule", function(moduleId:Dynamic, folder:String):Dynamic
		{
			if (!Std.isOfType(moduleId, String))
				return {error: Language.getPhrase('errors.script_debug.mods.extensions.invalid_id', 'Mod extension: module ID must be a simple non-empty name')};
			if (modFolder == null || modFolder.length == 0)
				return {error: Language.getPhrase('errors.script_debug.mods.extensions.missing_owner', 'Mod extension: this script is not inside a mod folder')};

			var relative:String = backend.ModPathResolver.extensionPath(folder, cast moduleId);
			var path:String = relative != null && Mods.isSupportedFormat(modFolder) ? Mods.resolveModPath(modFolder, relative) : null;
			if (path != null && (!Paths.safeModPathExists(path) || Paths.safeModIsDirectory(path))) path = null;
			if (path == null)
				return {error: Language.getPhrase('errors.script_debug.mods.extensions.not_found', 'Mod extension: module "{1}" was not found in mod "{2}"',
					[cast moduleId, modFolder])};

			var source:String = AssetLoader.loadText(path);
			if (source == null)
				return {error: Language.getPhrase('errors.script_debug.mods.extensions.read_failed', 'Mod extension: could not read module "{1}"',
					[path])};
			return {source: source, chunkName: '@' + path};
		});

		set('__moduleInvalidId', Language.getPhrase('errors.script_debug.mods.extensions.invalid_id',
			'Mod extension: module ID must be a simple non-empty name'));
		set('__moduleCircularError', Language.getPhrase('errors.script_debug.mods.extensions.circular',
			'Mod extension: circular module dependency detected'));
		set('__moduleResolveError', Language.getPhrase('errors.script_debug.mods.extensions.resolve_failed',
			'Mod extension: the engine could not resolve the module'));

		var loader:String = 'local moduleCache, loadingModules = {}, {}\n'
			+ 'local function requireExtension(folder, moduleId)\n'
			+ '  if type(moduleId) ~= "string" or moduleId == "" then error(__moduleInvalidId, 2) end\n'
			+ '  local key = folder .. ":" .. moduleId\n'
			+ '  local cached = moduleCache[key]\n'
			+ '  if cached ~= nil then return cached end\n'
			+ '  if loadingModules[key] then error(__moduleCircularError, 2) end\n'
			+ '  local resolved = __resolveModModule(moduleId, folder)\n'
			+ '  if type(resolved) ~= "table" then error(__moduleResolveError, 2) end\n'
			+ '  if resolved.error ~= nil then error(resolved.error, 2) end\n'
			+ '  if type(resolved.source) ~= "string" then error(__moduleResolveError, 2) end\n'
			+ '  loadingModules[key] = true\n'
			+ '  local chunk, loadError = loadstring(resolved.source, resolved.chunkName or ("@" .. moduleId))\n'
			+ '  if chunk == nil then loadingModules[key] = nil; error(loadError, 2) end\n'
			+ '  local ok, value = pcall(chunk)\n'
			+ '  loadingModules[key] = nil\n'
			+ '  if not ok then error(value, 2) end\n'
			+ '  if value == nil then value = true end\n'
			+ '  moduleCache[key] = value\n'
			+ '  return value\n'
			+ 'end\n'
			+ 'function requireComponent(id) return requireExtension("components", id) end\n'
			+ 'function requireModifier(id) return requireExtension("modifiers", id) end';

		var status:Int = LuaL.dostring(lua, loader);
		if (status != 0)
		{
			var error:String = Lua.tostring(lua, -1);
			Lua.pop(lua, 1);
			trace(Language.getPhrase('errors.script_debug.mods.extensions.setup_failed',
				'Could not initialize extension loader for "{1}": {2}', [scriptName, ScriptErrorTranslator.lua(error)]));
		}
	}
	#end

	function loadNotitgDataPrelude(targetScript:String):Void
	{
		#if sys
		if (targetScript == null)
			return;

		var normalized:String = targetScript.replace('\\', '/');
		if (!normalized.toLowerCase().endsWith('/modchart.lua'))
			return;

		var slash:Int = normalized.lastIndexOf('/');
		if (slash < 0)
			return;

		var dir:String = normalized.substring(0, slash);
		if (!FileSystem.exists(dir))
			return;

		var files:Array<String> = FileSystem.readDirectory(dir);
		files.sort(function(a:String, b:String):Int
		{
			var la = a.toLowerCase();
			var lb = b.toLowerCase();
			if (la < lb)
				return -1;
			if (la > lb)
				return 1;
			return 0;
		});

		for (file in files)
		{
			var lower:String = file.toLowerCase();
			if (!lower.startsWith('n_') || !lower.endsWith('.lua'))
				continue;

			var path:String = dir + '/' + file;
			var result:Dynamic = LuaL.dofile(lua, path);
			var resultStr:String = Lua.tostring(lua, -1);
			if (resultStr != null && result != 0)
			{
				trace(resultStr);
				luaTrace(Language.getPhrase('errors.scripting.raw_error_with_source', '{1}\n{2}', [path, ScriptErrorTranslator.lua(resultStr)]), true, false, FlxColor.RED);
				break;
			}
			trace('Lua NotITG data prelude loaded succesfully:' + path);
		}
		#end
	}

	static inline var LUAMODE_SCAN_BYTES:Int = 1024;

	function resolveLuaMode():String
	{
		var directive:Null<String> = scanLuaModeDirective();
		if (directive != null)
			return directive;

		#if MODS_ALLOWED
		if (modFolder != null && modFolder.length > 0)
			return Mods.getLuaMode(modFolder);
		#end

		return 'compat';
	}

	function scanLuaModeDirective():Null<String>
	{
		try
		{
			if (!FileSystem.exists(scriptName))
				return null;

			var raw:String = File.getContent(scriptName);
			if (raw == null || raw.length < 1)
				return null;

			var head:String = raw.length > LUAMODE_SCAN_BYTES ? raw.substr(0, LUAMODE_SCAN_BYTES) : raw;
			var idx:Int = head.indexOf('@luamode');
			if (idx < 0)
				return null;

			var rest:String = head.substr(idx + 8, 32).toLowerCase();
			if (rest.indexOf('raw') >= 0)
				return 'raw';
			if (rest.indexOf('compat') >= 0)
				return 'compat';
		}
		catch (_:Dynamic) {}

		return null;
	}

	// main
	public var lastCalledFunction:String = '';

	public static var lastCalledScript:FunkinLua = null;

	public inline function isKnownMissingHook(func:String):Bool
		return hookCache.get(func) == false;

	public function resetPreviewInstructionLimit():Void
	{
		if (previewMode && lua != null)
			LuaL.dostring(lua, "local ticks=0; debug.sethook(function() ticks=ticks+1; if ticks>200 then error('Preview instruction limit reached') end end, '', 10000)");
	}

	public function call(func:String, args:Array<Dynamic>):Dynamic
	{
		if (context != null && context.preview && context.previewDispatch != null && !context.previewDispatching)
			return context.previewDispatch(this, func, args);
		if (closed)
			return LuaUtils.Function_Continue;
		if (lua == null)
			return LuaUtils.Function_Continue;

		var known:Null<Bool> = hookCache.get(func);
		if (known != null && !known)
			return LuaUtils.Function_Continue;

		lastCalledFunction = func;
		lastCalledScript = this;
		try
		{
			Lua.getglobal(lua, func);
			var type:Int = Lua.type(lua, -1);

			if (type != Lua.LUA_TFUNCTION)
			{
				if (known == null && type > Lua.LUA_TNIL)
					luaTrace(Language.getPhrase('errors.scripting.lua.non_function_callback', 'ERROR ({1}): attempt to call a {2} value',
						[func, LuaUtils.typeToString(type)]), false, false, FlxColor.RED);

				hookCache.set(func, false);
				Lua.pop(lua, 1);
				return LuaUtils.Function_Continue;
			}
			if (known == null)
				hookCache.set(func, true);

			for (arg in args)
				Convert.toLua(lua, arg);
			var status:Int = Lua.pcall(lua, args.length, 1, 0);

			// Checks if it's not successful, then show a error.
			if (status != Lua.LUA_OK)
			{
				var error:String = getErrorMessage(status);
				if (previewMode) previewError = error;
				luaTrace(Language.getPhrase('errors.scripting.lua.callback_error', 'ERROR ({1}): {2}', [func, ScriptErrorTranslator.lua(error)]), false, false, FlxColor.RED);
				return LuaUtils.Function_Continue;
			}

			// If successful, pass and then return the result.
			var result:Dynamic = cast Convert.fromLua(lua, -1);
			if (result == null)
				result = LuaUtils.Function_Continue;

			Lua.pop(lua, 1);
			if (closed)
				stop();
			return result;
		}
		catch (e:Dynamic)
		{
			trace(e);
		}
		return LuaUtils.Function_Continue;
	}

	public function callModifierPosition(func:String, args:Array<Dynamic>, position:openfl.geom.Vector3D):Dynamic
	{
		if (context != null && context.preview && context.previewDispatch != null && !context.previewDispatching)
			return call(func, args);
		if (closed || lua == null) return LuaUtils.Function_Continue;
		var known:Null<Bool> = hookCache.get(func);
		if (known != null && !known) return LuaUtils.Function_Continue;
		lastCalledFunction = func;
		lastCalledScript = this;
		try
		{
			Lua.getglobal(lua, func);
			var type:Int = Lua.type(lua, -1);
			if (type != Lua.LUA_TFUNCTION)
			{
				if (known == null && type > Lua.LUA_TNIL)
					luaTrace(Language.getPhrase('errors.scripting.lua.non_function_callback', 'ERROR ({1}): attempt to call a {2} value',
						[func, LuaUtils.typeToString(type)]), false, false, FlxColor.RED);
				hookCache.set(func, false);
				Lua.pop(lua, 1);
				return LuaUtils.Function_Continue;
			}
			if (known == null) hookCache.set(func, true);
			for (arg in args) pushModifierArgument(lua, arg);
			var status:Int = Lua.pcall(lua, args.length, 1, 0);
			if (status != Lua.LUA_OK)
			{
				var error:String = getErrorMessage(status);
				if (previewMode) previewError = error;
				luaTrace(Language.getPhrase('errors.scripting.lua.callback_error', 'ERROR ({1}): {2}', [func, ScriptErrorTranslator.lua(error)]), false, false, FlxColor.RED);
				return LuaUtils.Function_Continue;
			}
			var result:Dynamic;
			if (Lua.type(lua, -1) == Lua.LUA_TTABLE && hasPositionFields())
			{
				position.x = readPositionField('x', position.x);
				position.y = readPositionField('y', position.y);
				position.z = readPositionField('z', position.z);
				position.w = readPositionField('w', position.w);
				result = position;
			}
			else
			{
				result = Convert.fromLua(lua, -1);
				if (result == null) result = LuaUtils.Function_Continue;
			}
			Lua.pop(lua, 1);
			if (closed) stop();
			return result;
		}
		catch (e:Dynamic) trace(e);
		return LuaUtils.Function_Continue;
	}

	private function hasPositionFields():Bool
	{
		for (field in modifierPositionFields)
		{
			Lua.pushstring(lua, field);
			Lua.rawget(lua, -2);
			var found = Lua.type(lua, -1) != Lua.LUA_TNIL;
			Lua.pop(lua, 1);
			if (found) return true;
		}
		return false;
	}

	private function readPositionField(field:String, fallback:Float):Float
	{
		Lua.pushstring(lua, field);
		Lua.rawget(lua, -2);
		var type = Lua.type(lua, -1);
		var value:Float = fallback;
		if (type == Lua.LUA_TNUMBER) value = Lua.tonumber(lua, -1);
		else if (type == Lua.LUA_TSTRING)
		{
			var parsed = Std.parseFloat(cast Lua.tostring(lua, -1));
			if (!Math.isNaN(parsed)) value = parsed;
		}
		Lua.pop(lua, 1);
		return value;
	}

	public function callModifierVisuals(func:String, args:Array<Dynamic>, data:modchart.theoh.backend.core.VisualParameters, fields:Array<String>):Void
	{
		if (closed || lua == null) return;
		var known:Null<Bool> = hookCache.get(func);
		if (known != null && !known) return;
		lastCalledFunction = func;
		lastCalledScript = this;
		try
		{
			Lua.getglobal(lua, func);
			var type:Int = Lua.type(lua, -1);
			if (type != Lua.LUA_TFUNCTION)
			{
				if (known == null && type > Lua.LUA_TNIL)
					luaTrace(Language.getPhrase('errors.scripting.lua.non_function_callback', 'ERROR ({1}): attempt to call a {2} value',
						[func, LuaUtils.typeToString(type)]), false, false, FlxColor.RED);
				hookCache.set(func, false);
				Lua.pop(lua, 1);
				return;
			}
			if (known == null) hookCache.set(func, true);
			for (arg in args) pushModifierArgument(lua, arg);
			var status:Int = Lua.pcall(lua, args.length, 1, 0);
			if (status != Lua.LUA_OK)
			{
				var error:String = getErrorMessage(status);
				luaTrace(Language.getPhrase('errors.scripting.lua.callback_error', 'ERROR ({1}): {2}', [func, ScriptErrorTranslator.lua(error)]), false, false, FlxColor.RED);
				return;
			}
			if (Lua.type(lua, -1) == Lua.LUA_TTABLE) for (field in fields)
			{
				Lua.pushstring(lua, field);
				Lua.rawget(lua, -2);
				var fieldType = Lua.type(lua, -1);
				if (fieldType == Lua.LUA_TNUMBER)
					Reflect.setField(data, field, Lua.tonumber(lua, -1));
				else if (fieldType == Lua.LUA_TSTRING)
				{
					var parsed = Std.parseFloat(cast Lua.tostring(lua, -1));
					if (!Math.isNaN(parsed)) Reflect.setField(data, field, parsed);
				}
				Lua.pop(lua, 1);
			}
			Lua.pop(lua, 1);
			if (closed) stop();
		}
		catch (e:Dynamic) trace(e);
	}

	public function definesHook(hook:String):Bool
	{
		if (closed || lua == null)
			return false;

		var known:Null<Bool> = hookCache.get(hook);
		if (known != null)
			return known;

		Lua.getglobal(lua, hook);
		var defined:Bool = Lua.type(lua, -1) == Lua.LUA_TFUNCTION;
		Lua.pop(lua, 1);
		hookCache.set(hook, defined);
		return defined;
	}

	public function set(variable:String, data:Dynamic)
	{
		if (lua == null)
		{
			return;
		}

		hookCache.remove(variable);
		Convert.toLua(lua, data);
		Lua.setglobal(lua, variable);
	}

	public function stop()
	{
		closed = true;
		#if desktop
		backend.window.WindowManager.closeOwned(this);
		#end

		scriptsByState.remove(this);
		if (lua == null)
		{
			return;
		}
		try
		{
			CallbackHandler.clearState(lua);
			Lua.close(lua);
		}
		catch (e:Dynamic)
		{
			trace('Failed to close Lua script "$scriptName": $e');
		}
		lua = null;
		#if HSCRIPT_ALLOWED
		if (hscript != null)
		{
			hscript.destroy();
			hscript = null;
		}
		#end
	}

	public static function getScriptFromState(luaState:State):FunkinLua
	{
		if (luaState == null)
			return null;

		for (script in scriptsByState)
			if (script != null && script.lua == luaState)
				return script;
		return null;
	}

	function getSiblingScripts():Array<FunkinLua>
	{
		if (context != null && context.scriptList != null)
			return context.scriptList;
		if (PlayState.instance != null)
			return PlayState.instance.luaArray;
		return [];
	}

	function warnPlayStateOnly(name:String):Bool
	{
		luaTrace(Language.getPhrase('errors.scripting.lua.playstate_only',
			'{1} is PlayState-only and cannot run from a {2} Lua host.', [name, context != null ? context.kind : 'global']), false, false, FlxColor.YELLOW);
		return false;
	}

	function setOnSiblingScripts(varName:String, arg:Dynamic, ?exclusions:Array<String> = null):Void
	{
		if (exclusions == null)
			exclusions = [];
		for (script in getSiblingScripts())
		{
			if (script == null || exclusions.contains(script.scriptName))
				continue;
			script.set(varName, arg);
		}
	}

	function callOnSiblingScripts(funcName:String, ?args:Array<Dynamic> = null, ?ignoreStops:Bool = false, ?excludeScripts:Array<String> = null,
			?excludeValues:Array<Dynamic> = null):Dynamic
	{
		if (args == null)
			args = [];
		if (excludeScripts == null)
			excludeScripts = [];
		if (excludeValues == null)
			excludeValues = [];

		var ret:Dynamic = LuaUtils.Function_Continue;
		for (script in getSiblingScripts())
		{
			if (script == null || excludeScripts.contains(script.scriptName))
				continue;
			var value:Dynamic = script.call(funcName, args);
			if (excludeValues.contains(value))
				continue;
			if (value != null && value != LuaUtils.Function_Continue)
			{
				ret = value;
				if (!ignoreStops && LuaUtils.isStop(value))
					return value;
			}
		}
		return ret;
	}

	function callHostFunction(target:Dynamic, funcName:String, ?args:Array<Dynamic> = null):Dynamic
	{
		if (args == null)
			args = [];
		if (target == null || funcName == null || funcName.length < 1)
			return null;

		var method:Dynamic = Reflect.field(target, funcName);
		if (method != null && Reflect.isFunction(method))
			return Reflect.callMethod(target, method, args);
		return null;
	}

	function oldTweenFunction(tag:String, vars:String, tweenValue:Any, duration:Float, ease:String, funcName:String)
	{
		var target:Dynamic = LuaUtils.tweenPrepare(tag, vars);
		if (target != null)
		{
			if (tag != null)
			{
				var originalTag:String = tag;
				var storedTag:String = LuaUtils.formatVariable(tag);
				var tween:FlxTween = FlxTween.tween(target, tweenValue, duration, {
					ease: LuaUtils.getTweenEaseByString(ease),
					onComplete: function(twn:FlxTween)
					{
						LuaUtils.removeTween(storedTag);
						if (PlayState.instance != null)
							PlayState.instance.callOnLuas('onTweenCompleted', [originalTag, vars]);
					}
				});
				LuaUtils.storeTween(storedTag, tween);
				return 'tween_' + storedTag;
			}
			else
				FlxTween.tween(target, tweenValue, duration, {ease: LuaUtils.getTweenEaseByString(ease)});
		}
		else
			luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.value_couldnt_find_object_value', "{1}: Couldnt find object: {2}", [funcName, vars]), false, false, FlxColor.RED);
		return null;
	}

	function noteTweenFunction(tag:String, note:Int, data:Dynamic, duration:Float, ease:String)
	{
		if (PlayState.instance == null)
		{
			warnPlayStateOnly('noteTween');
			return null;
		}

		// Psych scripts use the absolute strum index. Wrapping an invalid index
		// back into the group makes legacy 10-key scripts tween unrelated lanes.
		if (note < 0 || note >= PlayState.instance.strumLineNotes.length)
			return null;
		var strumNote:StrumNote = PlayState.instance.strumLineNotes.members[note];
		if (strumNote == null)
			return null;

		if (tag != null)
		{
			var originalTag:String = tag;
			var storedTag:String = LuaUtils.formatVariable(tag);
			LuaUtils.cancelTween(storedTag);

			var tween:FlxTween = FlxTween.tween(strumNote, data, duration, {
				ease: LuaUtils.getTweenEaseByString(ease),
				onComplete: function(twn:FlxTween)
				{
					LuaUtils.removeTween(storedTag);
					if (PlayState.instance != null)
						PlayState.instance.callOnLuas('onTweenCompleted', [originalTag]);
				}
			});
			LuaUtils.storeTween(storedTag, tween);
			return 'tween_' + storedTag;
		}
		else
			FlxTween.tween(strumNote, data, duration, {ease: LuaUtils.getTweenEaseByString(ease)});
		return null;
	}

	function strumLineTweenFunction(tag:String, id:String, lane:Int, data:Dynamic, duration:Float, ease:String)
	{
		if (PlayState.instance == null) return null;
		var line = PlayState.instance.getStrumLine(id);
		if (line == null || lane < 0 || lane >= 4) return null;
		return noteTweenFunction(tag, line.index * 4 + lane, data, duration, ease);
	}

	public static function luaTrace(text:String, ignoreCheck:Bool = false, deprecated:Bool = false, color:FlxColor = FlxColor.WHITE)
	{
		if (ignoreCheck || getBool('luaDebugMode'))
		{
			if (deprecated && !getBool('luaDeprecatedWarnings'))
			{
				return;
			}
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(text, color);
			else
			{
				FlxG.log.warn(text);
				TraceDisplay.addLuaTrace(text, color, deprecated);
			}

			if (color == FlxColor.RED)
			{
				lua_Errors++;
			}
		}
	}

	public static function getBool(variable:String)
	{
		if (lastCalledScript == null)
			return false;

		var lua:State = lastCalledScript.lua;
		if (lua == null)
			return false;

		Lua.getglobal(lua, variable);
		var result:Dynamic = Convert.fromLua(lua, -1);
		Lua.pop(lua, 1);

		if (result == null)
			return false;
		if (result == true)
			return true;
		if (result == false)
			return false;
		if (Std.isOfType(result, String))
			return result == 'true';
		return false;
	}

	function findScript(scriptFile:String, ext:String = '.lua')
	{
		if (!scriptFile.endsWith(ext))
			scriptFile += ext;
		var path:String = Paths.getPath(scriptFile, TEXT);
		#if MODS_ALLOWED
		if (FileSystem.exists(path))
		#else
		if (Assets.exists(path, TEXT))
		#end
		{
			return path;
		}
		#if MODS_ALLOWED
		else if (FileSystem.exists(scriptFile))
		#else
		else if (Assets.exists(scriptFile, TEXT))
		#end
		{
			return scriptFile;
		}
		return null;
	}

	public function getErrorMessage(status:Int):String
	{
		var v:String = Lua.tostring(lua, -1);
		Lua.pop(lua, 1);

		if (v != null)
			v = v.trim();
		if (v == null || v == "")
		{
			switch (status)
			{
				case Lua.LUA_ERRRUN:
					return Language.getPhrase('errors.scripting.lua.runtime_error', 'Runtime error');
				case Lua.LUA_ERRMEM:
					return Language.getPhrase('errors.scripting.lua.memory_error', 'Memory allocation error');
				case Lua.LUA_ERRERR:
					return Language.getPhrase('errors.scripting.lua.critical_error', 'Critical error');
			}
			return Language.getPhrase('errors.scripting.lua.unknown_error', 'Unknown error');
		}

		return ScriptErrorTranslator.lua(v);
		return null;
	}

	public function addLocalCallback(name:String, myFunction:Dynamic)
	{
		callbacks.set(name, myFunction);
		Lua_helper.add_callback(lua, name, null); // just so that it gets called
	}

	#if (!flash && sys)
	public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();
	#end

	public function initLuaShader(name:String)
	{
		if (!ClientPrefs.data.shaders)
			return false;

		#if (!flash && sys)
		if (runtimeShaders.exists(name))
		{
			var shaderData:Array<String> = runtimeShaders.get(name);
			if (shaderData != null && (shaderData[0] != null || shaderData[1] != null))
			{
				luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.shader_value_was_already_initialized', "Shader {1} was already initialized!", [name]));
				return true;
			}
		}

		var foldersToCheck:Array<String> = [];
		#if MODS_ALLOWED
		var modOrder:Array<String> = [];
		if (modFolder != null && modFolder.length > 0) modOrder.push(modFolder);
		if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0 && !modOrder.contains(Mods.currentModDirectory))
			modOrder.push(Mods.currentModDirectory);
		for (mod in Mods.getGlobalMods()) if (!modOrder.contains(mod)) modOrder.push(mod);
		for (mod in modOrder)
			for (folder in Mods.getModPathCandidates(mod, 'shaders/'))
				if (!foldersToCheck.contains(folder)) foldersToCheck.push(folder);
		foldersToCheck.push(Paths.mods('shaders/'));
		#end
		foldersToCheck.push(Paths.getSharedPath('shaders/'));

		for (folder in foldersToCheck)
		{
			if (FileSystem.exists(folder))
			{
				var frag:String = folder + name + '.frag';
				var vert:String = folder + name + '.vert';
				var found:Bool = false;
				if (FileSystem.exists(frag))
				{
					frag = File.getContent(frag);
					frag = shaders.ShaderCompatibility.adaptRuntimeShaderCode(frag, name, "fragment");
					found = true;
				}
				else
					frag = null;

				if (FileSystem.exists(vert))
				{
					vert = File.getContent(vert);
					vert = shaders.ShaderCompatibility.adaptRuntimeShaderCode(vert, name, "vertex");
					found = true;
				}
				else
					vert = null;

				if (found)
				{
					runtimeShaders.set(name, [frag, vert]);
					return true;
				}
			}
		}
		luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.missing_shader_value_frag_and_vert_files', "Missing shader {1} .frag AND .vert files!", [name]), false, false, FlxColor.RED);
		#else
		luaTrace(Language.getPhrase('errors.script_debug.psychlua_backend_funkinlua.runtime_shaders_unsupported', "This platform doesn't support Runtime Shaders!"), false, false, FlxColor.RED);
		#end
		return false;
	}

	static function getOrderParentGroup(leObj:FlxBasic, fallback:Dynamic):Dynamic
	{
		if (fallback == null)
			return fallback;

		var fallbackMembers:Array<FlxBasic> = Reflect.getProperty(fallback, 'members');
		if (fallbackMembers != null && fallbackMembers.indexOf(leObj) > -1)
			return fallback;

		var game:PlayState = PlayState.instance;
		if (game != null)
		{
			var groups:Array<Dynamic> = [game.uiGroup, game.comboGroup, game.noteGroup];
			for (group in groups)
			{
				if (group == null)
					continue;

				var members:Array<FlxBasic> = Reflect.getProperty(group, 'members');
				if (members != null && members.indexOf(leObj) > -1)
					return group;
			}
		}

		return fallback;
	}

}
#end

