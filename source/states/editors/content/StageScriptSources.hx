package states.editors.content;

import backend.AssetLoader;
import haxe.io.Path;
import openfl.utils.AssetType;

class StageScriptSources
{
	public static function forCharacters(names:Array<String>):Map<String, String>
	{
		var sources:Map<String, String> = [];
		for (name in names) {
			if (name == null || name.length == 0 || name == 'none') continue;
			for (ext in ['lua', 'hx']) {
				var key = 'characters/$name.$ext';
				var content = AssetLoader.loadText(Paths.getPath(key, AssetType.TEXT, null, true));
				if (content != null) sources.set(key, Paths.stripBOM(content));
			}
		}
		return sources;
	}
	public static function forMod(mod:String, stage:String):Map<String, String>
	{
		var sources:Map<String, String> = [];
		#if MODS_ALLOWED
		for (ext in ['lua', 'hx'])
		{
			var path = Mods.resolveModPath(mod, 'stages/$stage.$ext');
			var content = AssetLoader.loadText(path);
			trace('[ScriptStageEditor] script mod=$mod stage=$stage ext=$ext path=$path found=${content != null}');
			if (content != null) sources.set('$stage.$ext', Paths.stripBOM(content));
		}
		// V2 stages can keep additional scripts together in their scripts folder.
		var stageJson = Mods.resolveModPath(mod, 'stages/$stage.json');
		if (stageJson != null && Path.withoutDirectory(stageJson).toLowerCase() == 'stage.json')
			readFolder(Path.join([Path.directory(stageJson), 'scripts']), sources);
		#end
		return sources;
	}

	public static function importedName(path:String, fileName:String):String
	{
		var name = Path.withoutExtension(fileName);
		if (isV2Stage(path, fileName)) return Path.withoutDirectory(Path.directory(path));
		return name;
	}

	public static function forImportedJson(path:String, fileName:String):Map<String, String>
	{
		var sources:Map<String, String> = [];
		if (path == null || path.length == 0) return sources;
		var name = importedName(path, fileName);
		var folder = Path.directory(path);
		if (isV2Stage(path, fileName)) folder = Path.join([folder, 'scripts']);
		for (ext in ['lua', 'hx'])
		{
			var content = AssetLoader.loadText(Path.join([folder, '$name.$ext']));
			trace('[ScriptStageEditor] imported stage=$name ext=$ext folder=$folder found=${content != null}');
			if (content != null) sources.set('$name.$ext', Paths.stripBOM(content));
		}
		if (isV2Stage(path, fileName)) readFolder(folder, sources);
		return sources;
	}

	static function readFolder(folder:String, sources:Map<String, String>):Void
	{
		var names = Paths.readDirectory(folder);
		names.sort(Reflect.compare);
		for (name in names) {
			var extension = Path.extension(name).toLowerCase();
			if ((extension != 'lua' && extension != 'hx') || sources.exists(name)) continue;
			var content = AssetLoader.loadText(Path.join([folder, name]));
			if (content != null) sources.set(name, Paths.stripBOM(content));
		}
	}

	static function isV2Stage(path:String, fileName:String):Bool
	{
		if (path == null || fileName == null || fileName.toLowerCase() != 'stage.json') return false;
		var stages = Path.directory(Path.directory(path));
		return Path.withoutDirectory(stages).toLowerCase() == 'stages'
			&& Path.withoutDirectory(Path.directory(stages)).toLowerCase() == 'gameplay';
	}
}
