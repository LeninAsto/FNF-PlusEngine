package backend.native;

#if cpp
@:build(backend.native.NativeCrashMacro.includeHeader())
#end
class NativeCrash
{
	public static function install():Void
	{
		#if (cpp && sys)
		try
		{
			var directory = #if android mobile.backend.StorageUtil.getLogsDirectory() #else haxe.io.Path.join([Sys.getCwd(), 'logs']) #end;
			if (!sys.FileSystem.exists(directory)) sys.FileSystem.createDirectory(directory);
			untyped __cpp__('plus_install_native_crash({0}.utf8_str())', directory);
		}
		catch (e:Dynamic) trace('Could not initialize native crash logging: $e');
		#end
	}
}
