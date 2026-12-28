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
// Adds global script and beat callbacks.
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


	#if HSCRIPT_ALLOWED
	public static var musicBeatSubstateScript:HScript = null;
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
		if (MusicBeatState.hasGlobalScripts())
			MusicBeatState.callOnGlobalScript('onSubstateCreate', [Type.getClassName(Type.getClass(this))]);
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
		Cursor.beginFrame();
		// Call global script update
		MusicBeatState.callOnGlobalScript('onSubstateUpdate', [elapsed]);

		super.update(elapsed);
		Cursor.endFrame();
	}

	override public function stepHit():Void
	{
		// Call global script
		MusicBeatState.callOnGlobalScript('onSubstateStepHit', [curStep]);

		super.stepHit();
	}

	override public function beatHit():Void
	{
		// Call global script
		MusicBeatState.callOnGlobalScript('onSubstateBeatHit', [curBeat]);

		super.beatHit();
	}

	override public function sectionHit():Void
	{
		// Call global script
		MusicBeatState.callOnGlobalScript('onSubstateSectionHit', [curSection]);

		super.sectionHit();
	}

	override function destroy()
	{
		if (MusicBeatState.hasGlobalScripts())
			MusicBeatState.callOnGlobalScript('onSubstateDestroy', [Type.getClassName(Type.getClass(this))]);
		if (instance == this)
		{
			controls.isInSubstate = false;
			instance = null;
		}
		super.destroy();
		#if DISCORD_ALLOWED
		if (fallbackPresenceRevision >= 0) DiscordClient.restorePresence(savedDiscordPresence, fallbackPresenceRevision);
		#end

		if (substateScriptDebugPanel != null)
		{
			substateScriptDebugPanel.destroy();
			substateScriptDebugPanel = null;
		}

	}

}
