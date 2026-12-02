package backend;

import haxe.io.Path;

class ModNativeLibrary
{
	static var loadedFunctions:Map<String, Dynamic> = new Map();

	public static function loadForMod(modFolder:String, libraryName:String, entryPoint:String, argumentCount:Int):Dynamic
	{
		#if (MODS_ALLOWED && cpp)
		if (!ModPathResolver.isSafeModFolder(modFolder) || !Mods.isSupportedFormat(modFolder))
			throw phrase('invalid', 'Native library loading requires a valid mod folder.');
		if (ModSecurity.isBlocked(modFolder))
			throw phrase('untrusted', 'This mod must be trusted before it can load native libraries.');
		if (!isLibraryName(libraryName) || !isEntryPoint(entryPoint) || argumentCount < 0 || argumentCount > 5)
			throw phrase('invalid', 'Library and entry point must be identifiers; argument count must be between 0 and 5.');

		var path:String = Mods.resolveModPath(modFolder, 'ndlls/$libraryName.ndll');
		if (path == null || !Paths.safeModPathExists(path) || Paths.safeModIsDirectory(path))
			throw phrase('not_found', 'Native library "{1}" was not found in this mod.', [libraryName]);
		if (Path.extension(path).toLowerCase() != 'ndll')
			throw phrase('invalid', 'Only Haxe CFFI .ndll libraries can be loaded by this API.');

		var cacheKey:String = '$modFolder::$libraryName::$entryPoint::$argumentCount';
		var cached:Dynamic = loadedFunctions.get(cacheKey);
		if (cached != null)
			return cached;

		cpp.Lib.pushDllSearchPath(Path.directory(path));
		try
		{
			var loaded:Dynamic = cpp.Lib.load(libraryName, entryPoint, argumentCount);
			if (loaded == null)
				throw 'the CFFI loader returned no function';
			loadedFunctions.set(cacheKey, loaded);
			return loaded;
		}
		catch (error:Dynamic)
		{
			throw phrase('load_failed', 'Could not load native library "{1}" function "{2}": {3}',
				[libraryName, entryPoint, Std.string(error)]);
		}
		#else
		throw phrase('unsupported', 'Native mod libraries are only supported on native C++ builds.');
		#end
	}

	public static function callForMod(modFolder:String, libraryName:String, entryPoint:String, ?args:Array<Dynamic>):Dynamic
	{
		if (args == null)
			args = [];
		var nativeFunction:Dynamic = loadForMod(modFolder, libraryName, entryPoint, args.length);
		return Reflect.callMethod(null, nativeFunction, args);
	}

	static function isLibraryName(value:String):Bool
	{
		return value != null && ~/^[A-Za-z_][A-Za-z0-9_-]*$/.match(value);
	}

	static function isEntryPoint(value:String):Bool
	{
		return value != null && ~/^[A-Za-z_][A-Za-z0-9_]*$/.match(value);
	}

	static function phrase(key:String, fallback:String, ?params:Array<Dynamic>):String
	{
		return Language.getPhrase('errors.script_debug.mods.native_library.$key', fallback, params);
	}
}
