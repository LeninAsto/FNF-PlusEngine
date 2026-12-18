package backend;

class ModManifest
{
	public static inline var LEGACY_FORMAT:Int = 1;
	public static inline var CURRENT_FORMAT:Int = 2;

	public static function formatVersion(pack:Dynamic):Int
	{
		if (pack == null || !Reflect.hasField(pack, 'formatVersion'))
			return LEGACY_FORMAT;

		var raw:Dynamic = Reflect.field(pack, 'formatVersion');
		if (!Std.isOfType(raw, Int))
			return -1;

		var parsed:Int = raw;
		if (parsed < LEGACY_FORMAT || parsed > CURRENT_FORMAT)
			return -1;

		return parsed;
	}

	public static function validationError(pack:Dynamic):String
	{
		if (pack == null)
			return null;
		if (!Reflect.isObject(pack) || Std.isOfType(pack, Array))
			return 'the JSON root must be an object';

		if (Reflect.hasField(pack, 'formatVersion') && formatVersion(pack) < 0)
			return 'formatVersion must be the integer 1 or 2';

		if (formatVersion(pack) != CURRENT_FORMAT)
			return null;

		var id:Dynamic = Reflect.field(pack, 'id');
		if (!Std.isOfType(id, String) || !~/^[a-z0-9][a-z0-9._-]*$/.match(id))
			return 'formatVersion 2 requires an id using lowercase letters, numbers, dots, underscores, or hyphens';

		var version:Dynamic = Reflect.field(pack, 'version');
		if (!Std.isOfType(version, String) || StringTools.trim(version).length == 0)
			return 'formatVersion 2 requires a non-empty string version';

		for (field in ['name', 'description', 'windowTitle'])
		{
			if (Reflect.hasField(pack, field) && !Std.isOfType(Reflect.field(pack, field), String))
				return '$field must be a string';
		}

		if (Reflect.hasField(pack, 'runsGlobally') && !Std.isOfType(Reflect.field(pack, 'runsGlobally'), Bool))
			return 'runsGlobally must be a boolean';

		return null;
	}
}
