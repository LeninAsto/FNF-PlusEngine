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

	public static function forCurrentMod():Null<ModGameplayViewport>
	{
		#if MODS_ALLOWED
		var pack = Mods.getPack();
		if (pack == null) return null;
		var aspect:Dynamic = Reflect.field(pack, 'gameplayAspectRatio');
		if (!Std.isOfType(aspect, String)) return null;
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
