package backend.window;

#if windows
import haxe.io.Path;
import lime.graphics.Image;
import lime._internal.format.BMP;
import lime._internal.format.BMP.BMPType;
import sys.FileSystem;
import sys.io.File;

class DesktopWallpaperCache
{
	static var directory:String;
	static var files:Array<String> = [];

	public static function prepare(path:String):String
	{
		try
		{
			if (directory == null)
			{
				var temp = Sys.getEnv('TEMP');
				if (temp == null || temp.length == 0) return null;
				for (attempt in 0...20)
				{
					var candidate = Path.join([temp, 'PlusEngine-wallpaper-${Std.random(0x3fffffff)}']);
					if (!FileSystem.exists(candidate))
					{
						FileSystem.createDirectory(candidate);
						directory = candidate;
						break;
					}
				}
				if (directory == null) return null;
			}
			var image = Image.fromFile(path);
			if (image == null || image.width <= 0 || image.height <= 0) return null;
			var bytes = BMP.encode(image, BMPType.BITFIELD);
			if (bytes == null) return null;
			var output = Path.join([directory, '${files.length}.bmp']);
			files.push(output);
			File.saveBytes(output, bytes);
			return FileSystem.fullPath(output);
		}
		catch (error:Dynamic)
		{
			trace('Could not prepare desktop wallpaper: $error');
			return null;
		}
	}

	public static function clear():Void
	{
		var remaining:Array<String> = [];
		for (path in files)
		{
			try
			{
				if (FileSystem.exists(path)) FileSystem.deleteFile(path);
			}
			catch (error:Dynamic)
			{
				remaining.push(path);
				trace('Could not remove prepared desktop wallpaper: $error');
			}
		}
		files = remaining;
		if (files.length == 0 && directory != null)
		{
			try
			{
				if (FileSystem.exists(directory)) FileSystem.deleteDirectory(directory);
				directory = null;
			}
			catch (error:Dynamic) trace('Could not remove wallpaper cache directory: $error');
		}
	}
}
#end
