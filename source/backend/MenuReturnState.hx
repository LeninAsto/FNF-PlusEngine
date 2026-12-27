package backend;

import flixel.FlxState;
import states.MainMenuStateSelector;

/** Remembers the scripted screen that opened an engine menu for a launched mod. */
class MenuReturnState
{
	static var modsName:String;
	static var modsOwner:String;
	static var optionsName:String;
	static var optionsOwner:String;

	public static function capture(current:FlxState, next:FlxState):Void
	{
		#if (HSCRIPT_ALLOWED && MODS_ALLOWED)
		if (Mods.launchedMod == null || Mods.launchedMod.length == 0 || !Std.isOfType(current, MusicBeatState)
			|| Std.isOfType(current, states.PlayState)) return;
		var origin:MusicBeatState = cast current;
		if (!origin.isScriptedState || origin.scriptOwnerMod != Mods.launchedMod || origin.scriptName == null) return;
		if (origin.scriptName == 'ModsMenuState' || origin.scriptName == 'OptionsState' || origin.scriptName == 'KadeOptionsState') return;
		var nextName:String = Std.isOfType(next, MusicBeatState) ? (cast next:MusicBeatState).scriptName : null;
		if (Std.isOfType(next, states.ModsMenuState) || nextName == 'ModsMenuState')
		{
			modsName = origin.scriptName;
			modsOwner = Mods.launchedMod;
		}
		else if (Std.isOfType(next, options.OptionsState) || Std.isOfType(next, options.KadeOptionsState) || nextName == 'OptionsState')
		{
			options.OptionsState.onPlayState = false;
			optionsName = origin.scriptName;
			optionsOwner = Mods.launchedMod;
		}
		#end
	}

	public static function takeModsReturn():FlxState
	{
		var result = resolve(modsName, modsOwner);
		modsName = modsOwner = null;
		return result;
	}

	public static function takeOptionsReturn():FlxState
	{
		var result = resolve(optionsName, optionsOwner);
		optionsName = optionsOwner = null;
		return result;
	}

	static function resolve(name:String, owner:String):FlxState
	{
		#if (HSCRIPT_ALLOWED && MODS_ALLOWED)
		if (name != null && owner != null && owner == Mods.launchedMod)
		{
			var state = scripting.ScriptedStates.loadStateFromMod(name, [], owner);
			if (state != null) return state;
		}
		#end
		return MainMenuStateSelector.create();
	}
}
