package backend;

import flixel.FlxSubState;
import debug.TraceDisplay;
import objects.Cursor;
#if HSCRIPT_ALLOWED
import psychlua.backend.HScript;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
#end
import psychlua.backend.LuaUtils;
#if sys
import sys.FileSystem;
#end

// Script layer on top of BaseMusicBeatSubstate.
// Adds beat callbacks and loads companion scripts only from V2 mod packs.
//
// Hierarchy:
//   BaseMusicBeatSubstate (beat, mobile controls)
//   └── MusicBeatSubstate (this file — + script hooks)
class MusicBeatSubstate extends BaseMusicBeatSubstate
{
	/** Application close hook; onClose already denotes closing this substate. */
	public function onGameClose():Void {}
	public static inline var Function_Continue:Int = 0;
	public static inline var Function_Stop:Int = 1;

	public static var instance:MusicBeatSubstate;

	// Variables map for substate-specific data
	public var variables:Map<String, Dynamic> = new Map<String, Dynamic>();
	public var scriptName:String = null;
	public var scriptOwnerMod:String = null;
	public var isScriptedSubstate:Bool = false;
	#if DISCORD_ALLOWED
	public var scriptPresenceRevision:Int = -1;
	var savedDiscordPresence:Dynamic;
	var fallbackPresenceRevision:Int = -1;
	#end

	var _companionClosing:Bool = false;

	#if HSCRIPT_ALLOWED
	public static var musicBeatSubstateScript:HScript = null;
	#end

	// Companion script — loaded automatically alongside any hardcoded substate.
	// Path: scripts/substates/{ClassName}.hx (or .lua), searched in mod → global mods → assets/shared.
	// Lifecycle hooks:
	//   onCreate / onCreatePost
	//   onUpdate / onUpdatePost
	//   onStepHit / onStepHitPost
	//   onBeatHit / onBeatHitPost
	//   onSectionHit / onSectionHitPost
	//   onDestroy / onDestroyPost
	// Legacy names are preserved for compatibility.
	#if HSCRIPT_ALLOWED
	public var companionScript:HScript = null;
	#end
	var substateScriptDebugPanel:psychlua.backend.DebugLuaText = null;

	public function new()
	{
		super();
	}

	override function create()
	{
		#if DISCORD_ALLOWED
		if (isScriptedSubstate && scriptPresenceRevision < 0) scriptPresenceRevision = DiscordClient.presenceRevision;
		if (isScriptedSubstate) savedDiscordPresence = DiscordClient.savePresence();
		#end
		instance = this;
		controls.isInSubstate = true;
		super.create();
		#if (HSCRIPT_ALLOWED && MODS_ALLOWED && sys)
		// Skip companion for CustomSubstate (Lua-driven substates handle their own scripts)
		if (!(this is psychlua.backend.CustomSubstate) && MusicBeatState.stateScriptOverridesEnabled())
			_loadCompanionScript();
		#end

		callOnCompanionScript('onCreate', []);
		callOnCompanionScript('onCreatePost', []);
		#if DISCORD_ALLOWED
		if (isScriptedSubstate && scriptName != null && DiscordClient.usesEngineClient()
			&& DiscordClient.presenceRevision == scriptPresenceRevision && ClientPrefs.data.discordRPCMode == 'Normal')
		{
			DiscordClient.changePresence('Mod ($scriptName)');
			fallbackPresenceRevision = DiscordClient.presenceRevision;
		}
		#end
	}

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	public function addSubstateScriptTextToDebug(text:String, color:FlxColor):Void
	{
		if (substateScriptDebugPanel == null)
		{
			substateScriptDebugPanel = new psychlua.backend.DebugLuaText();
			add(substateScriptDebugPanel);
		}
		substateScriptDebugPanel.pushMessage(text, color);
	}
	#end

	public static function getSubstate():MusicBeatSubstate
	{
		return instance;
	}

	// Get the parent MusicBeatState (shadows Base version which returns BaseMusicBeatState)
	public function getParentState():MusicBeatState
	{
		if (FlxG.state != null && Std.isOfType(FlxG.state, MusicBeatState))
			return cast(FlxG.state, MusicBeatState);
		return null;
	}

	override function update(elapsed:Float)
	{
		if (_companionClosing)
			return;

		Cursor.beginFrame();
		// Call global script update
		MusicBeatState.callOnGlobalScript('onSubstateUpdate', [elapsed]);

		var stop = callOnCompanionScript('onUpdate', [elapsed]);
		if (!LuaUtils.isStop(stop))
			super.update(elapsed);
		callOnCompanionScript('onUpdatePost', [elapsed]);
		Cursor.endFrame();
	}

	override public function stepHit():Void
	{
		// Call global script
		MusicBeatState.callOnGlobalScript('onSubstateStepHit', [curStep]);

		var stop = callOnCompanionScript('onStepHit', [curStep]);
		if (!LuaUtils.isStop(stop))
			super.stepHit();
		callOnCompanionScript('onStepHitPost', [curStep]);
	}

	override public function beatHit():Void
	{
		// Call global script
		MusicBeatState.callOnGlobalScript('onSubstateBeatHit', [curBeat]);

		var stop = callOnCompanionScript('onBeatHit', [curBeat]);
		if (!LuaUtils.isStop(stop))
			super.beatHit();
		callOnCompanionScript('onBeatHitPost', [curBeat]);
	}

	override public function sectionHit():Void
	{
		// Call global script
		MusicBeatState.callOnGlobalScript('onSubstateSectionHit', [curSection]);

		var stop = callOnCompanionScript('onSectionHit', [curSection]);
		if (!LuaUtils.isStop(stop))
			super.sectionHit();
		callOnCompanionScript('onSectionHitPost', [curSection]);
	}

	override function close():Void
	{
		if (_companionClosing)
			return;

		_companionClosing = true;
		var stop = callOnCompanionScript('onClose', []);
		if (LuaUtils.isStop(stop))
		{
			_companionClosing = false;
			return;
		}

		super.close();
	}

	override function destroy()
	{
		if (instance == this)
		{
			controls.isInSubstate = false;
			instance = null;
		}
		callOnCompanionScript('onDestroy', []);
		super.destroy();
		callOnCompanionScript('onDestroyPost', []);
		#if DISCORD_ALLOWED
		if (fallbackPresenceRevision >= 0) DiscordClient.restorePresence(savedDiscordPresence, fallbackPresenceRevision);
		#end

		if (substateScriptDebugPanel != null)
		{
			substateScriptDebugPanel.destroy();
			substateScriptDebugPanel = null;
		}

		#if HSCRIPT_ALLOWED
		if (companionScript != null)
		{
			companionScript.destroy();
			companionScript = null;
		}
		#end
	}

	// ── Companion script helpers ─────────────────────────────────────────────────
	#if (HSCRIPT_ALLOWED && sys)
	function _loadCompanionScript():Void
	{
		var fullName:String = Type.getClassName(Type.getClass(this));
		var parts = fullName.split('.');
		var clsName:String = parts[parts.length - 1];
		var rel:String = 'scripts/substates/$clsName.hx';

		var path:String = Mods.findV2ModFile(rel);

		if (path == null)
			return;

		try
		{
			companionScript = new HScript(null, path);
			injectReturnConstants(companionScript);

			// Expose the substate itself and its parent state
			companionScript.set('game', this);
			companionScript.set('parentState', getParentState());
			companionScript.set('add', this.add);
			companionScript.set('remove', this.remove);
			companionScript.set('close', this.close);
			companionScript.set('requestClose', this.close);
			companionScript.set('closeSubstate', this.close);

			companionScript.set('setSharedVar', function(n:String, v:Dynamic)
			{
				MusicBeatState.globalVariables.set(n, v);
				variables.set(n, v);
				return v;
			});
			companionScript.set('getSharedVar', function(n:String, ?def:Dynamic = null):Dynamic
			{
				if (MusicBeatState.globalVariables.exists(n))
					return MusicBeatState.globalVariables.get(n);
				if (variables.exists(n))
					return variables.get(n);
				return def;
			});
			companionScript.set('setStaticVar', function(n:String, v:Dynamic)
			{
				MusicBeatState.staticVariables.set(n, v);
				return v;
			});
			companionScript.set('getStaticVar',
				function(n:String, ?def:Dynamic = null):Dynamic return MusicBeatState.staticVariables.exists(n) ? MusicBeatState.staticVariables.get(n) : def);

			trace(Language.getPhrase('errors.script_debug.mods.companion.substate_loaded',
				'[CompanionSubstate] Loaded for "{1}": {2}', [clsName, path]));
		}
		catch (e:crowplexus.hscript.Expr.Error)
		{
			var msg:String = ScriptErrorTranslator.hscript(crowplexus.hscript.Printer.errorToString(e, false));
			trace(Language.getPhrase('errors.script_debug.mods.companion.load_error',
				'[Companion] HScript error in "{1}":\n{2}', [path, msg]));
			addSubstateScriptTextToDebug(Language.getPhrase('errors.script_debug.mods.companion.script_error',
				'{1}: {2}', [path, msg]), FlxColor.RED);
		}
		catch (e:Dynamic)
		{
			trace(Language.getPhrase('errors.script_debug.mods.companion.load_failed',
				'[Companion] Failed to load "{1}": {2}', [path, Std.string(e)]));
		}
	}
	#end

	public function callOnCompanionScript(funcName:String, args:Array<Dynamic> = null):Dynamic
	{
		if (args == null)
			args = [];
		var ret:Dynamic = LuaUtils.Function_Continue;
		if (!MusicBeatState.stateScriptOverridesEnabled())
			return ret;

		#if HSCRIPT_ALLOWED
		if (companionScript != null)
		{
			try
			{
				var fn:String = companionScript.exists(funcName) ? funcName : null;
				if (fn == null && funcName.startsWith('on'))
				{
					var bare = funcName.charAt(2).toLowerCase() + funcName.substr(3);
					if (bare != 'close' && companionScript.exists(bare))
						fn = bare;
				}
				if (fn != null)
				{
					var callValue = companionScript.call(fn, args);
					if (callValue != null && callValue.returnValue != null && callValue.returnValue != LuaUtils.Function_Continue)
						ret = callValue.returnValue;
				}
			}
			catch (e:Dynamic)
			{
				trace(Language.getPhrase('errors.script_debug.mods.companion.runtime_error',
					'[Companion] Runtime error calling "{1}": {2}', [funcName, Std.string(e)]));
				@:privateAccess
				var fileName = companionScript.origin != null ? companionScript.origin : "CompanionSubstate";
				addSubstateScriptTextToDebug(Language.getPhrase('errors.script_debug.mods.companion.runtime_debug',
					'{1}: Runtime error in "{2}": {3}', [fileName, funcName, Std.string(e)]), FlxColor.RED);
			}
		}
		#end

		return ret;
	}

	#if HSCRIPT_ALLOWED
	private function injectReturnConstants(script:HScript):Void
	{
		if (script == null)
			return;

		script.set('Function_Continue', LuaUtils.Function_Continue);
		script.set('Function_Stop', LuaUtils.Function_Stop);
	}
	#end
}

