package backend.window;

#if ((windows || linux) && MODS_ALLOWED)
import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;
import backend.Mods;
import backend.Paths;

@:unreflective
class SongDesktopRisk
{
	static var approved:flixel.FlxState;
	public static function approve(target:flixel.FlxState):Void approved = target;
	public static function consumeApproval(target:flixel.FlxState):Bool
	{
		var result = approved == target;
		approved = null;
		return result;
	}
	static final calls:EReg = ~/\b(beginDesktopEffects|hideOtherWindows|hideDesktopElements|preloadDesktopWallpaper|applyDesktopWallpaper|requestDesktopRestore|restoreDesktopEffects|hideDesktopIcons|hideTaskBar|moveDesktopElements|setDesktopTransparency|setTaskBarTransparency|tweenDesktopX|tweenDesktopY|tweenDesktopAlpha|tweenTaskBarAlpha|setDesktopWallpaper|changeWindowsWallpaper|saveCurrentWallpaper|restoreOldWallpaper|initGDIThread|prepareGDIEffect|enableGDIEffect|setGDIEffectWaitTime|setGDIElapsedTime|createGameWindow|captureScreenshot|showNotification|setWindowTransparent|setWindowOpacity|tweenWindowOpacity|setWindowBorderColor|tweenWindowBorderColor|hideWindowBorder|callModNativeLibrary|loadModNativeLibrary|NdllUtil\.getFunction|cpp\.Lib\.load|lime\.system\.CFFI\.load)\b/g;

	public static function scan(song:Dynamic):Array<String>
	{
		var findings:Array<String> = [];
		if (song == null || song.song == null) return findings;
		var files:Array<String> = Mods.scriptFiles('scripts/');
		for (path in Mods.scriptFiles('data/${Paths.formatToSongPath(song.song)}/'))
			if (!files.contains(path)) files.push(path);
		for (dir in ['scripts/components/', 'scripts/modifiers/', 'scripts/transitions/', 'scripts/global/', 'custom_events/', 'custom_notetypes/'])
			for (path in Mods.scriptFiles(dir)) if (!files.contains(path)) files.push(path);
		var mods = Mods.getGlobalMods().copy();
		if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0 && !mods.contains(Mods.currentModDirectory))
			mods.push(Mods.currentModDirectory);
		for (mod in mods)
			for (name in ['data/states/PlayState.hx', 'data/global.hx', 'data/global.lua'])
				for (path in Mods.getModPathCandidates(mod, name))
					if (Paths.safeModPathExists(path) && !files.contains(path)) files.push(path);

		var names:Array<String> = [];
		for (key in ['stage', 'player1', 'player2', 'gfVersion'])
		{
			var value:Dynamic = Reflect.field(song, key);
			if (Std.isOfType(value, String) && value.length > 0)
				for (ext in ['lua', 'hx']) names.push((key == 'stage' ? 'stages/' : 'characters/') + value + '.' + ext);
		}
		for (name in names)
		{
			var path = Paths.modFolders(name);
			if (path != null && Paths.safeModPathExists(path) && !files.contains(path)) files.push(path);
		}
		for (file in files)
		{
			if (!FileSystem.exists(file) || FileSystem.isDirectory(file)) continue;
			try {
				var content = File.getContent(file);
				for (line in content.split('\n'))
				{
					var trimmed = StringTools.ltrim(line);
					if (StringTools.startsWith(trimmed, '--') || StringTools.startsWith(trimmed, '//')) continue;
					var remaining = line;
					while (calls.match(remaining))
					{
						var name = calls.matched(0);
						if (!findings.contains(name)) findings.push(name);
						remaining = calls.matchedRight();
					}
				}
			} catch (e:Dynamic) trace('Song warning scan failed for $file: $e');
		}
		findings.sort(Reflect.compare);
		return findings;
	}

	public static function libraries():Array<String>
	{
		var result:Array<String> = [];
		var mods = Mods.getGlobalMods().copy();
		if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0 && !mods.contains(Mods.currentModDirectory))
			mods.push(Mods.currentModDirectory);
		for (mod in mods)
			for (dir in Mods.getModPathCandidates(mod, 'ndlls/'))
				if (FileSystem.exists(dir) && FileSystem.isDirectory(dir))
					for (file in FileSystem.readDirectory(dir))
						if (StringTools.endsWith(file.toLowerCase(), '.ndll'))
						{
							var label = mod + '/' + file;
							if (!result.contains(label)) result.push(label);
						}
		result.sort(Reflect.compare);
		return result;
	}
}
#end
