package backend;

import backend.AssetLoader;
import openfl.utils.AssetType;
import haxe.Json;

using StringTools;

typedef WeekFile =
{
	// JSON variables
	var songs:Array<Dynamic>;
	var weekCharacters:Array<String>;
	var weekBackground:String;
	var weekBefore:String;
	var storyName:String;
	var weekName:String;
	var startUnlocked:Bool;
	var hiddenUntilUnlocked:Bool;
	var hideStoryMode:Bool;
	var hideFreeplay:Bool;
	var difficulties:String;
}

class WeekData
{
	public static var weeksLoaded:Map<String, WeekData> = new Map<String, WeekData>();
	public static var weeksList:Array<String> = [];
	static var weekFileCache:Map<String, WeekFile> = new Map();

	public var folder:String = '';

	// JSON variables
	public var songs:Array<Dynamic>;
	public var weekCharacters:Array<String>;
	public var weekBackground:String;
	public var weekBefore:String;
	public var storyName:String;
	public var weekName:String;
	public var startUnlocked:Bool;
	public var hiddenUntilUnlocked:Bool;
	public var hideStoryMode:Bool;
	public var hideFreeplay:Bool;
	public var difficulties:String;

	public var fileName:String;

	public static function createWeekFile():WeekFile
	{
		var weekFile:WeekFile = {
			songs: [
				["Bopeebo", "face", [146, 113, 253]],
				["Fresh", "face", [146, 113, 253]],
				["Dad Battle", "face", [146, 113, 253]]
			],
			weekCharacters: ['bf', 'bf', 'gf'],
			weekBackground: 'stage',
			weekBefore: 'tutorial',
			storyName: 'Your New Week',
			weekName: 'Custom Week',
			startUnlocked: true,
			hiddenUntilUnlocked: false,
			hideStoryMode: false,
			hideFreeplay: false,
			difficulties: ''
		};
		return weekFile;
	}

	// HELP: Is there any way to convert a WeekFile to WeekData without having to put all variables there manually? I'm kind of a noob in haxe lmao
	public function new(weekFile:WeekFile, fileName:String)
	{
		// here ya go - MiguelItsOut
		for (field in Reflect.fields(weekFile))
			if (Reflect.fields(this).contains(field)) // Reflect.hasField() won't fucking work :/
				Reflect.setProperty(this, field, Reflect.getProperty(weekFile, field));

		this.fileName = fileName;
	}

	public static function reloadWeekFiles(isStoryMode:Null<Bool> = false)
	{
		weeksList = [];
		weeksLoaded.clear();
		#if MODS_ALLOWED
		var directories:Array<String> = [Paths.mods(), Paths.getSharedPath()];
		var originalLength:Int = directories.length;

		for (mod in Mods.parseList().enabled)
			addDirectory(directories, weekRootForMod(mod));

		for (mod in Mods.getGlobalMods())
			addDirectory(directories, weekRootForMod(mod));
		#else
		var directories:Array<String> = [Paths.getSharedPath()];
		var originalLength:Int = directories.length;
		#end

		var sexList:Array<String> = CoolUtil.coolTextFile(Paths.getSharedPath('weeks/weekList.txt'));
		#if EXTRA_CONTENT
		if (!sexList.contains('sserafim')) sexList.push('sserafim');
		#end
		for (i in 0...sexList.length)
		{
			if (sexList[i] == null || sexList[i].length == 0)
				continue;
			for (j in 0...directories.length)
			{
				var fileToCheck:String = directories[j] + 'weeks/' + sexList[i] + '.json';
				if (!weeksLoaded.exists(sexList[i]))
				{
					var week:WeekFile = getWeekFile(fileToCheck);
					if (week != null)
					{
						var weekFile:WeekData = new WeekData(week, sexList[i]);

						#if MODS_ALLOWED
						if (j >= originalLength)
						{
							weekFile.folder = getModFolderFromDirectory(directories[j]);
						}
						#end

						if (weekFile != null
							&& (isStoryMode == null
								|| (isStoryMode && !weekFile.hideStoryMode)
								|| (!isStoryMode && !weekFile.hideFreeplay)))
						{
							weeksLoaded.set(sexList[i], weekFile);
							weeksList.push(sexList[i]);
						}
					}
				}
			}
		}

		#if MODS_ALLOWED
		for (i in 0...directories.length)
		{
			var directory:String = directories[i] + 'weeks/';
			var listOfWeeks:Array<String> = CoolUtil.coolTextFile(directory + 'weekList.txt');
			for (daWeek in listOfWeeks)
			{
				if (daWeek == null || daWeek.length == 0)
					continue;
				var path:String = directory + daWeek + '.json';
				if (AssetLoader.exists(path, TEXT))
				{
					addWeek(daWeek, path, directories[i], i, originalLength);
				}
			}

			for (file in Paths.readDirectory(directory))
			{
				var path = directory + file;
				if (!Paths.safeModIsDirectory(path) && file.endsWith('.json'))
				{
					addWeek(file.substr(0, file.length - 5), path, directories[i], i, originalLength);
				}
			}
		}
		#end
	}

	private static function addWeek(weekToCheck:String, path:String, directory:String, i:Int, originalLength:Int)
	{
		if (!weeksLoaded.exists(weekToCheck))
		{
			var week:WeekFile = getWeekFile(path);
			if (week != null)
			{
				var weekFile:WeekData = new WeekData(week, weekToCheck);
				if (i >= originalLength)
				{
					#if MODS_ALLOWED
					weekFile.folder = getModFolderFromDirectory(directory);
					#end
				}
				if ((PlayState.isStoryMode && !weekFile.hideStoryMode) || (!PlayState.isStoryMode && !weekFile.hideFreeplay))
				{
					weeksLoaded.set(weekToCheck, weekFile);
					weeksList.push(weekToCheck);
				}
			}
		}
	}

	static function addDirectory(directories:Array<String>, directory:String):Void
	{
		if (directory == null || directory.length < 1)
			return;

		var normalized:String = directory.replace('\\', '/');
		if (!normalized.endsWith('/'))
			normalized += '/';

		if (!directories.contains(normalized))
			directories.push(normalized);
	}

	#if MODS_ALLOWED
	static function weekRootForMod(mod:String):String
	{
		if (!Mods.isSupportedFormat(mod))
			return null;
		if (Mods.getFormatVersion(mod) == ModManifest.CURRENT_FORMAT)
		{
			var modernWeeks:String = Paths.mods(mod + '/gameplay/weeks/');
			if (Paths.safeModIsDirectory(modernWeeks))
				return Paths.mods(mod + '/gameplay/');
		}
		return Paths.mods(mod + '/');
	}

	static function getModFolderFromDirectory(directory:String):String
	{
		if (directory == null || directory.length < 1)
			return '';

		var normalized:String = directory.replace('\\', '/');
		if (!normalized.endsWith('/'))
			normalized += '/';

		var baseGameDirectory:String = Paths.mods(Mods.BASE_GAME_MOD_FOLDER + '/').replace('\\', '/');
		if (!baseGameDirectory.endsWith('/'))
			baseGameDirectory += '/';
		if (normalized == baseGameDirectory || normalized.startsWith(baseGameDirectory))
			return Mods.BASE_GAME_MOD_FOLDER;

		var modsRoot:String = Paths.mods().replace('\\', '/');
		if (!modsRoot.endsWith('/'))
			modsRoot += '/';
		if (normalized.startsWith(modsRoot))
		{
			var relative:String = normalized.substring(modsRoot.length);
			for (mod in Mods.getModDirectories())
				if (relative == mod || relative.startsWith(mod + '/'))
					return mod;
			return normalized.substring(modsRoot.length, normalized.length - 1);
		}

		return '';
	}
	#end

	private static function getWeekFile(path:String):WeekFile
	{
		if (weekFileCache.exists(path))
			return weekFileCache.get(path);

		var rawJson:String = AssetLoader.loadText(path);

		if (rawJson != null && rawJson.length > 0)
		{
			try
			{
				var parsed:WeekFile = cast jsonmod.Json.parse(rawJson);
				if (parsed != null)
					weekFileCache.set(path, parsed);
				return parsed;
			}
			catch (e:Dynamic)
			{
				trace('Failed to parse week file "$path": $e');
			}
		}
		return null;
	}

	public static function clearCache():Void
	{
		weekFileCache.clear();
	}

	//   FUNCTIONS YOU WILL PROBABLY NEVER NEED TO USE
	// To use on PlayState.hx or Highscore stuff
	public static function getWeekFileName():String
	{
		return weeksList[PlayState.storyWeek];
	}

	public static function getWeekIndex(fileName:String):Int
	{
		if (fileName == null)
			return -1;
		return weeksList.indexOf(fileName);
	}

	// Used on LoadingState, nothing really too relevant
	public static function getCurrentWeek():WeekData
	{
		return weeksLoaded.get(weeksList[PlayState.storyWeek]);
	}

	public static function setDirectoryFromWeek(?data:WeekData = null)
	{
		Mods.currentModDirectory = '';
		if (data != null && data.folder != null && data.folder.length > 0)
		{
			Mods.currentModDirectory = data.folder;
		}
	}
}

