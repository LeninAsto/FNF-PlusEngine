package backend;

class SongMetaTools
{
	public static function cleanJsonText(raw:String):String
	{
		if (raw == null)
			return null;
		var text = StringTools.trim(raw);
		return text.length > 0 && text.charCodeAt(0) == 0xFEFF ? text.substr(1) : text;
	}

	public static function firstNonEmptyString(meta:Dynamic, names:Array<String>):String
	{
		if (meta == null || names == null)
			return null;
		for (name in names)
		{
			if (!Reflect.hasField(meta, name))
				continue;
			var value:Dynamic = Reflect.field(meta, name);
			if (value == null)
				continue;
			var text = StringTools.trim(Std.string(value));
			if (text.length > 0)
				return text;
		}
		return null;
	}
}
