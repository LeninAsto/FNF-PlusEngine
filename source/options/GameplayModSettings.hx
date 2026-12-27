package options;

#if (MODS_ALLOWED && sys)
import sys.FileSystem;
import sys.io.File;
#end

using StringTools;

typedef GameplayModSettingsData =
{
	var folder:String;
	var name:String;
	var settings:Array<Dynamic>;
}

class GameplayModSettings
{
	public static var folder(default, null):String;

	public static function capture():Void
	{
		folder = null;
		#if MODS_ALLOWED
		var current = Mods.currentModDirectory;
		if (current != null && current.length > 0 && !Mods.isBaseGameMod(current))
			folder = current;
		else if (Mods.launchedMod != null && Mods.launchedMod.length > 0 && !Mods.isBaseGameMod(Mods.launchedMod))
			folder = Mods.launchedMod;
		#end
	}

	public static function load():Null<GameplayModSettingsData>
	{
		#if (MODS_ALLOWED && sys)
		if (!OptionsState.onPlayState || folder == null || folder.length == 0)
			return null;

		var path = Mods.resolveModPath(folder, 'data/settings.json');
		if (path == null || !FileSystem.exists(path) || FileSystem.isDirectory(path))
			return null;

		try
		{
			var parsed:Dynamic = jsonmod.Json.parse(File.getContent(path));
			if (!Std.isOfType(parsed, Array))
				throw 'settings.json must contain an array';

			var settings:Array<Dynamic> = [];
			for (entry in (cast parsed:Array<Dynamic>))
			{
				if (entry == null || !Reflect.isObject(entry)) continue;
				var key:Dynamic = Reflect.field(entry, 'save');
				if (Std.isOfType(key, String) && (cast key:String).trim().length > 0)
					settings.push(entry);
			}
			if (settings.length == 0)
				return null;

			var name = folder;
			var pack = Mods.getPack(folder);
			if (pack != null)
			{
				var displayName:Dynamic = Reflect.field(pack, 'title');
				if (displayName == null) displayName = Reflect.field(pack, 'name');
				if (displayName != null && Std.string(displayName).trim().length > 0)
					name = Std.string(displayName);
			}
			return {folder: folder, name: name, settings: settings};
		}
		catch (e:Dynamic)
		{
			trace('Could not load settings for mod "$folder": $e');
		}
		#end
		return null;
	}
}
