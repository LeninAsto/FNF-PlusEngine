package backend;

#if sys
import sys.FileSystem;

class CaseInsensitivePath
{
	public static function resolve(path:String):String
	{
		if (path == null || path.length == 0)
			return null;
		var normalized = StringTools.replace(path, '\\', '/');
		try
		{
			if (FileSystem.exists(normalized))
				return normalized;
			var current = StringTools.startsWith(normalized, '/') ? '/' : '.';
			for (part in normalized.split('/'))
			{
				if (part.length == 0 || part == '.')
					continue;
				if (part == '..')
					return null;
				var exact = current == '/' ? current + part : current + '/' + part;
				if (FileSystem.exists(exact))
				{
					current = exact;
					continue;
				}
				if (!FileSystem.isDirectory(current))
					return null;
				var match:String = null;
				for (entry in FileSystem.readDirectory(current))
				{
					if (entry.toLowerCase() != part.toLowerCase())
						continue;
					if (match != null)
						return null;
					match = entry;
				}
				if (match == null)
					return null;
				current = current == '/' ? current + match : current + '/' + match;
			}
			if (StringTools.endsWith(normalized, '/') && !StringTools.endsWith(current, '/'))
				current += '/';
			return current;
		}
		catch (_:Dynamic)
		{
			return null;
		}
	}
}
#end
