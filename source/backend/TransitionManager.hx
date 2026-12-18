package backend;

import flixel.FlxSubState;

class TransitionManager
{
	public static var finishCallback:Void->Void;
	static var lastWasScripted:Bool = false;
	static var selectedMod:String;
	static var selectedTransition:String;

	public static function selectForMod(mod:String, name:String):Bool
	{
		#if (HSCRIPT_ALLOWED && MODS_ALLOWED)
		if (mod == null || mod != Mods.launchedMod || ModSecurity.isBlocked(mod)) return false;
		if (name == null || name.length == 0) {
			selectedMod = selectedTransition = null;
			return true;
		}
		if (!~/^[A-Za-z_][A-Za-z0-9_]*$/.match(name) || Mods.getFormatVersion(mod) != ModManifest.CURRENT_FORMAT) return false;
		var file = Mods.resolveModPath(mod, 'scripts/transitions/$name.hx');
		if (file == null || !Paths.safeModPathExists(file) || Paths.safeModIsDirectory(file)) return false;
		selectedMod = mod;
		selectedTransition = name;
		return true;
		#else
		return false;
		#end
	}

	public static function clearSelection():Void
		selectedMod = selectedTransition = null;

	public static function create(duration:Float, isTransIn:Bool):FlxSubState
	{
		#if HSCRIPT_ALLOWED
		#if MODS_ALLOWED
		if (selectedTransition != null && selectedMod == Mods.launchedMod && !ModSecurity.isBlocked(selectedMod)) {
			var file = Mods.resolveModPath(selectedMod, 'scripts/transitions/$selectedTransition.hx');
			var instance:Dynamic = file != null && Paths.safeModPathExists(file)
				? scripting.ScriptRegistry.instantiateResolved('transitions.$selectedTransition', file, selectedMod, [duration, isTransIn]) : null;
			if (Std.isOfType(instance, MusicBeatSubstate)) {
				var custom:MusicBeatSubstate = cast instance;
				custom.scriptName = 'TransitionSubstate';
				custom.scriptOwnerMod = selectedMod;
				custom.isScriptedSubstate = true;
				lastWasScripted = true;
				return custom;
			}
			trace('Invalid mod transition "$selectedTransition"; using the normal transition.');
		}
		#end
		var scripted:FlxSubState = ScriptableSubstate.tryCreate('TransitionSubstate', null, [duration, isTransIn]);
		if (scripted != null) {
			lastWasScripted = true;
			return scripted;
		}
		#end

		lastWasScripted = false;
		return new CustomFadeTransition(duration, isTransIn);
	}

	public static function setFinishCallback(callback:Void->Void):Void
	{
		finishCallback = callback;
		if (!lastWasScripted)
			CustomFadeTransition.finishCallback = callback;
	}

	public static function finish():Void
		if (finishCallback != null)
			finishCallback();

	public static function cancelCurrentTransition():Void
	{
		CustomFadeTransition.cancelCurrentTransition();
	}
}
