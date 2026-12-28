package backend;

import flixel.FlxG;
import flixel.system.scaleModes.BaseScaleMode;
import flixel.system.scaleModes.RatioScaleMode;
import openfl.Lib;

/** A gameplay-only aspect ratio explicitly requested by the current mod. */
@:access(flixel.FlxG)
class ModGameplayViewport
{
	final originalWidth:Int;
	final originalHeight:Int;
	final originalScaleMode:BaseScaleMode;
	var restored:Bool = false;

	private function new(width:Int, height:Int)
	{
		originalWidth = FlxG.initialWidth;
		originalHeight = FlxG.initialHeight;
		originalScaleMode = FlxG.scaleMode;
		FlxG.scaleMode = new RatioScaleMode(false);
		resize(width, height);
	}

	public static function forCurrentMod(?songFolder:String):Null<ModGameplayViewport>
	{
		#if MODS_ALLOWED
		var pack = Mods.getPack();
		var aspect:Dynamic = pack != null ? Reflect.field(pack, 'gameplayAspectRatio') : null;
		if (songFolder != null && songFolder.length > 0 && Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
		{
			var key = Paths.formatToSongPath(songFolder);
			var path = Mods.resolveModPath(Mods.currentModDirectory, 'data/$key/song_meta.json');
			if (path != null && AssetLoader.exists(path, openfl.utils.AssetType.TEXT))
			{
				try
				{
					var raw = SongMetaTools.cleanJsonText(AssetLoader.loadText(path));
					var metadata:Dynamic = raw != null ? haxe.Json.parse(raw) : null;
					var songAspect:Dynamic = metadata != null ? Reflect.field(metadata, 'gameplayAspectRatio') : null;
					if (validAspect(songAspect)) aspect = songAspect;
				}
				catch (e:Dynamic) trace('Could not read gameplay aspect ratio from $path: $e');
			}
		}
		if (!validAspect(aspect)) return null;
		var parts = (cast aspect:String).split(':');
		if (parts.length != 2) return null;
		var numerator = Std.parseInt(StringTools.trim(parts[0]));
		var denominator = Std.parseInt(StringTools.trim(parts[1]));
		if (numerator == null || denominator == null || numerator < 1 || denominator < 1 || numerator > 100 || denominator > 100) return null;
		var height = FlxG.initialHeight;
		var width = Math.round(height * numerator / denominator);
		if (height < 1 || width < 1 || width > 7680 || height > 4320) return null;
		return new ModGameplayViewport(width, height);
		#else
		return null;
		#end
	}

	static function validAspect(value:Dynamic):Bool
	{
		if (!Std.isOfType(value, String)) return false;
		var parts = (cast value:String).split(':');
		if (parts.length != 2) return false;
		var numerator = Std.parseInt(StringTools.trim(parts[0]));
		var denominator = Std.parseInt(StringTools.trim(parts[1]));
		return numerator != null && denominator != null && numerator >= 1 && denominator >= 1 && numerator <= 100 && denominator <= 100;
	}

	public function restore():Void
	{
		if (restored) return;
		restored = true;
		resize(originalWidth, originalHeight);
		FlxG.scaleMode = originalScaleMode;
	}

	static function resize(width:Int, height:Int):Void
	{
		var oldWidth = FlxG.width;
		var oldHeight = FlxG.height;
		FlxG.initialWidth = width;
		FlxG.initialHeight = height;
		for (camera in FlxG.cameras.list)
			if (camera != null && camera.width == oldWidth && camera.height == oldHeight)
				camera.setSize(width, height);
		if (Lib.current != null && Lib.current.stage != null)
			FlxG.resizeGame(Lib.current.stage.stageWidth, Lib.current.stage.stageHeight);
	}
}
