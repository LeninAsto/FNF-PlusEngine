package backend;

import backend.AssetLoader;
import openfl.utils.AssetType;
import openfl.utils.Assets;
import haxe.Json;
import lime.app.Application;
import lime.graphics.Image;

#if sys
import sys.FileSystem;
#end

using StringTools;

typedef ModsList =
{
	enabled:Array<String>,
	disabled:Array<String>,
	all:Array<String>
};

class Mods
{
	static public var currentModDirectory:String = '';
	static public var editorModDirectory:String = null;
	static public var launchedMod:String = null;
	public static inline var DEFAULT_WINDOW_TITLE:String = "Friday Night Funkin': Plus Engine";
	public static inline var BASE_GAME_MOD_FOLDER:String = "Friday Night Funkin";
	public static inline var BASE_GAME_LOCAL_FOLDER:String = "base_game";
	public static final ignoreModFolders:Array<String> = [
		'characters',
		'custom_events',
		'custom_notetypes',
		'data',
		'songs',
		'music',
		'sounds',
		'shaders',
		'videos',
		'images',
		'stages',
		'weeks',
		'fonts',
		'scripts',
		'achievements'
	];

	private static var globalMods:Array<String> = [];
	private static var formatVersionCache:Map<String, Int> = new Map();
	private static var packManifestErrors:Map<String, String> = new Map();
	private static var reportedPackManifestErrors:Map<String, String> = new Map();
	inline public static function getGlobalMods()
		return globalMods;

	public static function getFormatVersion(folder:String):Int
	{
		if (folder == null || folder.trim().length == 0)
			return ModManifest.LEGACY_FORMAT;

		if (formatVersionCache.exists(folder))
			return formatVersionCache.get(folder);

		var pack:Dynamic = getPack(folder);
		var error:String = packManifestErrors.get(folder);
		if (error == null)
			error = ModManifest.validationError(pack);
		var version:Int = error == null ? ModManifest.formatVersion(pack) : -1;
		formatVersionCache.set(folder, version);
		if (version < 0)
			reportPackManifestError(folder, error != null ? error : 'unsupported formatVersion; mod paths will not be resolved.');
		return version;
	}

	static function reportPackManifestError(folder:String, error:String):Void
	{
		if (reportedPackManifestErrors.get(folder) == error)
			return;
		reportedPackManifestErrors.set(folder, error);
		trace(Language.getPhrase('errors.script_debug.mods.invalid_manifest', 'Invalid mod manifest "{1}": {2}', [folder, error]));
	}

	public static function isSupportedFormat(folder:String):Bool
	{
		var version:Int = getFormatVersion(folder);
		return version == ModManifest.LEGACY_FORMAT || version == ModManifest.CURRENT_FORMAT;
	}

	public static function getModPathCandidates(folder:String, relativePath:String):Array<String>
	{
		if (!ModPathResolver.isSafeModFolder(folder))
			return [];

		var candidates:Array<String> = ModPathResolver.candidates(relativePath, getFormatVersion(folder));
		return [for (candidate in candidates) Paths.mods(folder + '/' + candidate)];
	}

	public static function resolveModPath(folder:String, relativePath:String):String
	{
		var candidates:Array<String> = getModPathCandidates(folder, relativePath);
		for (candidate in candidates)
			if (Paths.safeModPathExists(candidate))
				return candidate;

		return candidates.length > 0 ? candidates[0] : null;
	}

	public static function getModulePath(folder:String, moduleId:String):String
	{
		var relativePath:String = ModPathResolver.modulePath(moduleId);
		if (relativePath == null || !isSupportedFormat(folder))
			return null;

		var path:String = resolveModPath(folder, relativePath);
		return path != null && Paths.safeModPathExists(path) ? path : null;
	}

	public static function findV2ModFile(relativePath:String):String
	{
		#if MODS_ALLOWED
		var folders:Array<String> = [];
		if (currentModDirectory != null && currentModDirectory.length > 0)
			folders.push(currentModDirectory);
		for (mod in getGlobalMods())
			if (!folders.contains(mod))
				folders.push(mod);

		for (folder in folders)
		{
			if (getFormatVersion(folder) != ModManifest.CURRENT_FORMAT)
				continue;
			for (path in getModPathCandidates(folder, relativePath))
				if (Paths.safeModPathExists(path))
					return path;
		}
		#end
		return null;
	}

	public static function pushGlobalMods() // prob a better way to do this but idc
	{
		globalMods = [];
		// The active/top mod is resolved separately by Paths.modFolders().
		// Keep the engine/base-game pack at the end so it remains a fallback,
		// instead of shadowing assets from enabled global mods.
		for (mod in parseList().enabled)
		{
			if (isBaseGameMod(mod) || mod == launchedMod)
				continue;
			if (!isSupportedFormat(mod))
				continue;

			var pack:Dynamic = getPack(mod);
			if (pack != null && pack.runsGlobally)
				pushGlobalMod(mod);
		}
		pushGlobalMod(BASE_GAME_MOD_FOLDER);
		return globalMods;
	}

	inline public static function getModDirectories():Array<String>
	{
		var list:Array<String> = [];
		#if MODS_ALLOWED
		var modsFolder:String = Paths.mods();
		if (Paths.safeModPathExists(modsFolder))
		{
			for (folder in Paths.readDirectory(modsFolder))
			{
				var path = haxe.io.Path.join([modsFolder, folder]);
				if (Paths.safeModIsDirectory(path) && !ignoreModFolders.contains(folder.toLowerCase()) && !list.contains(folder))
					list.push(folder);
			}
		}
		#end
		return list;
	}

	inline public static function mergeAllTextsNamed(path:String, ?defaultDirectory:String = null, allowDuplicates:Bool = false)
	{
		if (defaultDirectory == null)
			defaultDirectory = Paths.getSharedPath();
		defaultDirectory = defaultDirectory.trim();
		if (!defaultDirectory.endsWith('/'))
			defaultDirectory += '/';
		if (!defaultDirectory.startsWith('assets/'))
			defaultDirectory = 'assets/$defaultDirectory';

		var mergedList:Array<String> = [];
		var paths:Array<String> = directoriesWithFile(defaultDirectory, path);

		var defaultPath:String = defaultDirectory + path;
		if (paths.contains(defaultPath))
		{
			paths.remove(defaultPath);
			paths.insert(0, defaultPath);
		}

		for (file in paths)
		{
			var list:Array<String> = CoolUtil.coolTextFile(file);
			for (value in list)
				if ((allowDuplicates || !mergedList.contains(value)) && value.length > 0)
					mergedList.push(value);
		}
		return mergedList;
	}

	inline public static function directoriesWithFile(path:String, fileToFind:String, mods:Bool = true)
	{
		var foldersToCheck:Array<String> = [];
		// Main folder
		if (AssetLoader.exists(path + fileToFind, TEXT))
			foldersToCheck.push(path + fileToFind);

		// Week folder
		if (Paths.currentLevel != null && Paths.currentLevel != path)
		{
			var pth:String = Paths.getFolderPath(fileToFind, Paths.currentLevel);
			if (!foldersToCheck.contains(pth) && AssetLoader.exists(pth, TEXT))
				foldersToCheck.push(pth);
		}

		#if MODS_ALLOWED
		if (mods)
		{
			// Psych's merge order is important for script compatibility: globals
			// load first and the song's active mod loads last, so its callbacks and
			// definitions can override the shared ones. The active mod is resolved
			// separately below; do not also insert a launched mod into globalMods.
			for (mod in Mods.getGlobalMods())
			{
				appendModDirectory(foldersToCheck, mod, fileToFind);
			}

			// Then Psych's loose mods/ root.
			var folder:String = Paths.mods(fileToFind);
			#if linux
			folder = resolveSongScriptDirectory(folder, fileToFind);
			#end
			if (AssetLoader.exists(folder, TEXT) && !foldersToCheck.contains(folder))
				foldersToCheck.push(folder);

			// Finally the active song mod, matching vanilla Psych Engine.
			if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0)
				appendModDirectory(foldersToCheck, Mods.currentModDirectory, fileToFind);

		}
		#end
		return foldersToCheck;
	}

	public static function listPackContentIds(kind:String):Array<String>
	{
		var folder:String;
		var manifest:String;
		switch (kind.toLowerCase())
		{
			case 'characters':
				folder = 'characters/';
				manifest = 'character.json';
			case 'stages':
				folder = 'stages/';
				manifest = 'stage.json';
			default:
				return [];
		}

		var ids:Array<String> = [];
		for (directory in directoriesWithFile(Paths.getSharedPath(), folder))
		{
			for (entry in Paths.readDirectory(directory))
			{
				var path:String = directory + entry;
				if (entry.toLowerCase().endsWith('.json'))
					addContentId(ids, entry.substr(0, entry.length - 5));
				else if (Paths.safeModIsDirectory(path) && Paths.safeModPathExists(path + '/' + manifest))
					addContentId(ids, entry);
			}
		}
		return ids;
	}

	public static function scriptFiles(relativeDirectory:String):Array<String>
	{
		var files:Array<String> = [];
		appendScriptFiles(files, Paths.getSharedPath(relativeDirectory));

		if (Paths.currentLevel != null && Paths.currentLevel != 'shared')
			appendScriptFiles(files, Paths.getFolderPath(relativeDirectory, Paths.currentLevel));

		#if MODS_ALLOWED
		for (mod in getGlobalMods())
			appendModScriptFiles(files, mod, relativeDirectory);

		appendScriptFiles(files, Paths.mods(relativeDirectory));

		if (currentModDirectory != null && currentModDirectory.length > 0)
			appendModScriptFiles(files, currentModDirectory, relativeDirectory);
		#end

		return files;
	}

	static function appendModScriptFiles(result:Array<String>, mod:String, relativeDirectory:String):Void
	{
		var candidates:Array<String> = getModPathCandidates(mod, relativeDirectory);
		var seenNames:Map<String, Bool> = new Map();
		for (directory in candidates)
		{
			if (!AssetLoader.exists(directory, TEXT))
				continue;

			var entries:Array<String> = Paths.readDirectory(directory);
			entries.sort(Reflect.compare);
			for (entry in entries)
			{
				var lower:String = entry.toLowerCase();
				if (!lower.endsWith('.lua') && !lower.endsWith('.hx'))
					continue;
				if (seenNames.exists(lower))
					continue;

				seenNames.set(lower, true);
				result.push(directory + entry);
			}
		}
	}

	static function appendScriptFiles(result:Array<String>, directory:String):Void
	{
		if (!AssetLoader.exists(directory, TEXT))
			return;

		var entries:Array<String> = Paths.readDirectory(directory);
		entries.sort(Reflect.compare);
		for (entry in entries)
		{
			var lower:String = entry.toLowerCase();
			if (lower.endsWith('.lua') || lower.endsWith('.hx'))
				result.push(directory + entry);
		}
	}

	static function addContentId(ids:Array<String>, id:String):Void
	{
		if (id != null && id.length > 0 && !ids.contains(id))
			ids.push(id);
	}

	static function appendModDirectory(result:Array<String>, mod:String, relativePath:String):Void
	{
		var candidates:Array<String> = getModPathCandidates(mod, relativePath);
		if (candidates.length == 0)
			return;

		// Directory scans load a whole script set. Prefer the modern set as a unit
		// to avoid invoking duplicate callbacks from v2 and legacy copies.
		var selected:Array<String> = candidates;
		if (getFormatVersion(mod) == ModManifest.CURRENT_FORMAT && candidates.length > 1)
		{
			var modernExists:Bool = AssetLoader.exists(candidates[0], TEXT);
			selected = [modernExists ? candidates[0] : candidates[candidates.length - 1]];
		}

		for (candidate in selected)
		{
			var folder:String = candidate;
			#if linux
			folder = resolveSongScriptDirectory(folder, relativePath);
			#end
			if (AssetLoader.exists(folder, TEXT) && !result.contains(folder))
				result.push(folder);
		}
	}

	#if (linux && MODS_ALLOWED)
	static function resolveSongScriptDirectory(folder:String, requested:String):String
	{
		if (!requested.startsWith('data/') || !requested.endsWith('/') || AssetLoader.exists(folder, TEXT))
			return folder;
		var trimmed = StringTools.endsWith(folder, '/') ? folder.substr(0, folder.length - 1) : folder;
		var separator = trimmed.lastIndexOf('/');
		if (separator < 0) return folder;
		var parent = trimmed.substr(0, separator);
		var name = trimmed.substr(separator + 1).toLowerCase();
		var match:String = null;
		for (entry in Paths.readDirectory(parent))
		{
			if (entry.toLowerCase() != name || !Paths.safeModIsDirectory(parent + '/' + entry)) continue;
			if (match != null) return folder;
			match = entry;
		}
		return match == null ? folder : parent + '/' + match + '/';
	}
	#end

	public static function getPack(?folder:String = null):Dynamic
	{
		#if MODS_ALLOWED
		if (folder == null)
			folder = Mods.currentModDirectory;
		if (!ModPathResolver.isSafeModFolder(folder))
			return null;

		var path:String = Paths.mods(folder + '/pack.json');
		if (!Paths.safeModPathExists(path))
		{
			packManifestErrors.remove(folder);
			reportedPackManifestErrors.remove(folder);
			return null;
		}

		try
		{
			var rawJson:String = AssetLoader.loadText(path);
			if (rawJson == null || rawJson.trim().length == 0)
				throw 'file is empty or unreadable';

			var pack:Dynamic = jsonmod.Json.parse(rawJson);
			if (pack == null)
				throw 'JSON root cannot be null';

			var validationError:String = ModManifest.validationError(pack);
			if (validationError != null)
			{
				packManifestErrors.set(folder, validationError);
				reportPackManifestError(folder, validationError);
				return null;
			}

			packManifestErrors.remove(folder);
			reportedPackManifestErrors.remove(folder);
			return pack;
		}
		catch (e:Dynamic)
		{
			var error:String = Std.string(e);
			packManifestErrors.set(folder, error);
			reportPackManifestError(folder, error);
			return null;
		}
		#end
		return null;
	}

	public static function applyWindowBrand(?folder:String = null):Void
	{
		#if (MODS_ALLOWED && desktop)
		folder = launchedMod;
		if (folder == null || folder.length < 1 || !ModPathResolver.isSafeModFolder(folder))
		{
			setDefaultWindowBrand();
			return;
		}

		var window = (Application.current != null) ? Application.current.window : null;
		if (window == null)
			return;

		var pack:Dynamic = getPack(folder);
		var title:String = (pack != null && Reflect.hasField(pack, 'windowTitle')) ? Std.string(Reflect.field(pack, 'windowTitle')) : null;
		if (title == null || title.trim().length < 1)
			title = (pack != null && Reflect.hasField(pack, 'name')) ? Std.string(Reflect.field(pack, 'name')) : null;
		window.title = (title != null && title.trim().length > 0) ? title : DEFAULT_WINDOW_TITLE;

		#if sys
		var iconApplied = false;
		for (name in ['icon.png', 'icon.ico'])
		{
			var iconPath = Paths.mods(folder + '/' + name);
			if (!FileSystem.exists(iconPath)) continue;
			try {
				var icon = Image.fromFile(iconPath);
				if (icon != null) { window.setIcon(icon); iconApplied = true; break; }
			} catch (e:Dynamic) trace('Failed to apply window icon for "$folder": $e');
		}
		if (!iconApplied) setDefaultWindowIcon(window);
		#end
		#end
	}

	public static function resetWindowBrand():Void
	{
		applyWindowBrand();
	}

	static function setDefaultWindowBrand():Void
	{
		#if desktop
		var window = (Application.current != null) ? Application.current.window : null;
		if (window == null)
			return;

		window.title = DEFAULT_WINDOW_TITLE;
		#if sys
		setDefaultWindowIcon(window);
		#end
		#end
	}

	#if (desktop && sys)
	static function setDefaultWindowIcon(window:lime.ui.Window):Void
	{
		try
		{
			var bitmap = Assets.getBitmapData(#if (cpp && windows) 'assets/images/plusEngineTaskbarIcon.png' #else 'assets/images/plusEngineWindowIcon.png' #end);
			if (bitmap != null)
			{
				var icon = Image.fromBitmapData(bitmap).clone();
				icon.premultiplied = false;
				icon.format = lime.graphics.PixelFormat.RGBA32;
				window.setIcon(icon);
			}
			#if (cpp && windows)
			slushithings.windows.WindowsCPP.setDefaultTitlebarIcon(window.title);
			#end
		}
		catch (e:Dynamic) trace('Failed to reset window icon: $e');
	}
	#end

	static function getTopModFolder():String
	{
		#if MODS_ALLOWED
		var enabled:Array<String> = Mods.parseList().enabled;
		if (enabled != null)
			for (mod in enabled)
				if (mod != null && mod.length > 0 && !isRequiredGlobalMod(mod))
					return mod;
		#end
		return '';
	}

	public static var updatedOnState:Bool = false;

	inline public static function parseList():ModsList
	{
		if (!updatedOnState)
			updateModList();
		var list:ModsList = {enabled: [], disabled: [], all: []};

		#if MODS_ALLOWED
		try
		{
			for (mod in CoolUtil.coolTextFile(#if android StorageUtil.getModsListPath() #else Sys.getCwd() + 'modsList.txt' #end))
			{
				if (mod.trim().length < 1)
					continue;

				var dat = mod.split("|");
				var folder:String = dat[0];
				var forced:Bool = isRequiredGlobalMod(folder);

				if (!list.all.contains(folder))
					list.all.push(folder);

				if (dat[1] == "1" || forced)
					list.enabled.push(folder);
				else
					list.disabled.push(folder);
			}
		}
		catch (e)
		{
			trace(e);
		}

		ensureRequiredGlobalMods(list);
		#end
		return list;
	}

	public static function saveList(list:ModsList):Void
	{
		var fileStr:String = '';
		for (mod in list.all)
		{
			if (mod.trim().length < 1)
				continue;

			if (fileStr.length > 0)
				fileStr += '\n';

			var on = '1';
			if (list.disabled.contains(mod) && !isRequiredGlobalMod(mod))
				on = '0';
			fileStr += '$mod|$on';
		}

		#if MODS_ALLOWED
		if (requiredBaseGameAvailable() && !list.all.contains(BASE_GAME_MOD_FOLDER))
		{
			if (fileStr.length > 0)
				fileStr += '\n';
			fileStr += BASE_GAME_MOD_FOLDER + '|1';
		}
		#end

		var path:String = #if android StorageUtil.getModsListPath() #else Sys.getCwd() + 'modsList.txt' #end;
		try
		{
			File.saveContent(path, fileStr);
		}
		catch (e:Dynamic)
		{
			trace('[Mods] Failed to save modsList.txt: $e');
		}

		updatedOnState = true;
	}

	public static function updateModList()
	{
		#if MODS_ALLOWED
		formatVersionCache.clear();
		packManifestErrors.clear();
		reportedPackManifestErrors.clear();
		// Find all that are already ordered
		var list:Array<Array<Dynamic>> = [];
		var added:Array<String> = [];
		try
		{
			for (mod in CoolUtil.coolTextFile(#if android StorageUtil.getModsListPath() #else Sys.getCwd() + 'modsList.txt' #end))
			{
				var dat:Array<String> = mod.split("|");
				var folder:String = dat[0];
				var folderPath:String = Paths.mods(folder);
				if (folder.trim().length > 0 && Paths.safeModIsDirectory(folderPath) && !added.contains(folder))
				{
					added.push(folder);
					list.push([folder, (dat[1] == "1") || isRequiredGlobalMod(folder)]);
				}
			}
		}
		catch (e)
		{
			trace(e);
		}

		if (requiredBaseGameAvailable() && !added.contains(BASE_GAME_MOD_FOLDER))
		{
			added.push(BASE_GAME_MOD_FOLDER);
			list.push([BASE_GAME_MOD_FOLDER, true]);
		}

		// Scan for folders that aren't on modsList.txt yet
		for (folder in getModDirectories())
		{
			var folderPath:String = Paths.mods(folder);
			if (folder.trim().length > 0
				&& Paths.safeModIsDirectory(folderPath)
				&& !ignoreModFolders.contains(folder.toLowerCase())
				&& !added.contains(folder))
			{
				added.push(folder);
				list.push([folder, true]); // i like it false by default. -bb //Well, i like it True! -Shadow Mario (2022)
				// Shadow Mario (2023): What the fuck was bb thinking
			}
		}

		// Now save file
		var fileStr:String = '';
		for (values in list)
		{
			if (fileStr.length > 0)
				fileStr += '\n';
			fileStr += values[0] + '|' + ((values[1] || isRequiredGlobalMod(values[0])) ? '1' : '0');
		}

		try
		{
			File.saveContent(#if android StorageUtil.getModsListPath() #else Sys.getCwd() + 'modsList.txt' #end, fileStr);
		}
		catch (e:Dynamic)
		{
			trace('Failed to save modsList.txt: $e');
		}
		updatedOnState = true;
		#end
	}

	public static function loadTopMod()
	{
		var resolvedMod:String = '';

		#if MODS_ALLOWED
		if (launchedMod != null && launchedMod.length > 0)
			resolvedMod = launchedMod;
		else
			resolvedMod = getTopModFolder();
		#end

		// Keep Psych Engine's global UI context deterministic: a launched mod
		// owns the context, otherwise the first enabled (top) mod does. Global
		// fallbacks are rebuilt afterwards so runsGlobally mods remain available.
		currentModDirectory = resolvedMod;
		pushGlobalMods();
		applyWindowBrand();
	}

	public static function getLaunchState(folder:String):String
	{
		#if MODS_ALLOWED
		var pack:Dynamic = getPack(folder);
		if (pack != null)
		{
			for (field in ['launchState', 'entryState', 'mainState'])
			{
				var value:Dynamic = Reflect.field(pack, field);
				if (value != null)
				{
					var state:String = Std.string(value).trim();
					if (state.length > 0)
						return state;
				}
			}
		}
		#end
		return 'MainMenuState';
	}

	public static inline function getEntryState(folder:String):String
		return getLaunchState(folder);

	public static function getMenuMusic(folder:String):String
	{
		var value:Dynamic = getPackField(folder, 'menuMusic');
		if (value != null)
		{
			var music:String = Std.string(value).trim();
			if (music.length > 0)
				return music;
		}
		return 'freakyMenu';
	}

	public static function getLuaMode(folder:String):String
	{
		var value:Dynamic = getPackField(folder, 'luaMode');
		if (value != null)
		{
			var mode:String = Std.string(value).trim().toLowerCase();
			if (mode == 'raw' || mode == 'compat')
				return mode;
		}
		return 'compat';
	}

	public static function isNativeMobile(folder:String):Bool
		return packBool(folder, 'nativeMobile', false);

	public static function compileScripts(folder:String):Bool
		return packBool(folder, 'compileScripts', false);

	public static function noteCompatibilityMode(folder:String):Bool
		return packBool(folder, 'compatibilityMode', false) || packBool(folder, 'legacyMode', false);

	public static function isLaunchable(folder:String):Bool
	{
		#if (MODS_ALLOWED && sys && HSCRIPT_ALLOWED)
		if (folder == null || folder.trim().length < 1 || !isSupportedFormat(folder))
			return false;

		var state:String = getLaunchState(folder);
		for (relative in scripting.ScriptRegistry.classPaths(scripting.ScriptRegistry.STATE_PACKAGE + '.' + state))
		{
			var hxPath:String = Paths.mods('$folder/$relative');
			if (Paths.safeModPathExists(hxPath))
				return true;
		}
		#end
		return false;
	}

	static function getPackField(folder:String, field:String):Dynamic
	{
		#if MODS_ALLOWED
		var pack:Dynamic = getPack(folder);
		return pack == null ? null : Reflect.field(pack, field);
		#else
		return null;
		#end
	}

	public static function isBaseGameMod(folder:String):Bool
		return normalizeModFolder(folder) == normalizeModFolder(BASE_GAME_MOD_FOLDER);

	public static function isRequiredGlobalMod(folder:String):Bool
		return isBaseGameMod(folder) && requiredBaseGameAvailable();

	static function ensureRequiredGlobalMods(list:ModsList):Void
	{
		if (!requiredBaseGameAvailable())
			return;

		if (!list.all.contains(BASE_GAME_MOD_FOLDER))
			list.all.push(BASE_GAME_MOD_FOLDER);

		list.disabled.remove(BASE_GAME_MOD_FOLDER);
		if (!list.enabled.contains(BASE_GAME_MOD_FOLDER))
			list.enabled.push(BASE_GAME_MOD_FOLDER);
	}

	static function pushGlobalMod(folder:String):Void
	{
		if (folder == null || folder.length < 1 || !requiredOrInstalled(folder) || globalMods.contains(folder))
			return;

		globalMods.push(folder);
	}

	static function requiredOrInstalled(folder:String):Bool
	{
		#if MODS_ALLOWED
		if (isBaseGameMod(folder))
			return requiredBaseGameAvailable();

		return Paths.safeModIsDirectory(Paths.mods(folder));
		#else
		return false;
		#end
	}

	static function requiredBaseGameAvailable():Bool
	{
		#if MODS_ALLOWED
		return Paths.safeModIsDirectory(Paths.mods(BASE_GAME_MOD_FOLDER)) || Paths.safeModIsDirectory(BASE_GAME_LOCAL_FOLDER);
		#else
		return false;
		#end
	}

	static function normalizeModFolder(folder:String):String
	{
		if (folder == null)
			return '';
		var normalized:String = StringTools.trim(folder).replace('\\', '/');
		while (normalized.endsWith('/'))
			normalized = normalized.substr(0, normalized.length - 1);
		return normalized.toLowerCase();
	}

	static function packBool(folder:String, field:String, fallback:Bool):Bool
	{
		var value:Dynamic = getPackField(folder, field);
		if (value == null)
			return fallback;
		if (Std.isOfType(value, Bool))
			return cast value;

		var text:String = Std.string(value).trim().toLowerCase();
		return text == 'true' || text == '1' || text == 'yes' || text == 'on';
	}
}

