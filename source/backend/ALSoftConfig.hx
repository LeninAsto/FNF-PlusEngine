package backend;

import lime.system.System;
import haxe.macro.Context;
import haxe.macro.Expr;
import haxe.io.Path;
#if android
import lime.system.JNI;
#end
#if sys
import sys.io.File;
import sys.FileSystem;
#end

/**
 * A class that simply points OpenALSoft to a custom configuration file when the game starts up.
 * The config overrides a few global OpenALSoft settings with the aim of improving audio quality on desktop targets.
 */
#if (!macro && android)
@:build(backend.ALSoftConfig.setupConfig())
#end
class ALSoftConfig
{
	#if (desktop || android)
	static inline final MIN_BUFFER_FRAMES:Int = 64;
	static inline final MAX_BUFFER_FRAMES:Int = 8192;
	#if android
	private static final ANDROID_OPENAL_CONFIG:String = '';
	#end

	public static function init():Void
	{
		var origin:String = #if android System.applicationStorageDirectory #elseif hl Sys.getCwd() #else Sys.programPath() #end;

		var configPath:String = Path.directory(Path.withoutExtension(origin));
		#if windows
		configPath += "/plugins/alsoft.ini";
		#elseif mac
		configPath = Path.directory(configPath) + "/Resources/plugins/alsoft.conf";
		#elseif android
		configPath = origin + 'openal/alsoft.conf';
		FileSystem.createDirectory(Path.directory(configPath));
		File.saveContent(configPath, ANDROID_OPENAL_CONFIG);
		#else
		configPath += "/plugins/alsoft.conf";
		#end

		configPath = configWithBufferSetting(configPath);

		#if android
		JNI.createStaticMethod('org/libsdl/app/SDLActivity', 'nativeSetenv', '(Ljava/lang/String;Ljava/lang/String;)V')('ALSOFT_CONF', configPath);
		#else
		Sys.putEnv("ALSOFT_CONF", configPath);
		#end
	}

	static function bufferDirectory():Null<String>
	{
		#if android
		return System.applicationStorageDirectory + 'plus-audio';
		#elseif windows
		var base = Sys.getEnv('LOCALAPPDATA');
		return base == null || base.length == 0 ? null : Path.join([base, 'PlusEngine', 'audio']);
		#else
		var base = Sys.getEnv('XDG_CONFIG_HOME');
		if (base == null || base.length == 0)
		{
			var home = Sys.getEnv('HOME');
			if (home == null || home.length == 0) return null;
			base = #if mac Path.join([home, 'Library', 'Application Support']) #else Path.join([home, '.config']) #end;
		}
		return Path.join([base, 'PlusEngine', 'audio']);
		#end
	}

	public static function normalizeBufferFrames(value:Int):Int
	{
		if (value <= 0) return 0;
		return Std.int(Math.max(MIN_BUFFER_FRAMES, Math.min(MAX_BUFFER_FRAMES, value)));
	}

	public static function saveBufferFrames(value:Int):Void
	{
		var dir = bufferDirectory();
		if (dir == null) return;
		var path = Path.join([dir, 'buffer-frames.txt']);
		var content = Std.string(normalizeBufferFrames(value));
		try
		{
			if (FileSystem.exists(path) && StringTools.trim(File.getContent(path)) == content) return;
			if (content == '0' && !FileSystem.exists(path)) return;
			if (!FileSystem.exists(dir)) FileSystem.createDirectory(dir);
			File.saveContent(path, content);
		}
		catch (error:Dynamic) trace('Could not save audio buffer setting: $error');
	}

	static function configWithBufferSetting(original:String):String
	{
		var dir = bufferDirectory();
		if (dir == null) return original;
		try
		{
			var setting = Path.join([dir, 'buffer-frames.txt']);
			if (!FileSystem.exists(setting)) return original;
			var parsed = Std.parseInt(StringTools.trim(File.getContent(setting)));
			if (parsed == null || parsed <= 0) return original;
			var frames = normalizeBufferFrames(parsed);
			var content = FileSystem.exists(original) ? File.getContent(original) : '';
			var generated = Path.join([dir, 'alsoft-generated.conf']);
			File.saveContent(generated, content + '\n[general]\nperiod_size=' + frames + '\n');
			return generated;
		}
		catch (error:Dynamic)
		{
			trace('Could not apply audio buffer setting: $error');
			return original;
		}
	}
	#end

	#if macro
	public static function setupConfig()
	{
		var fields = Context.getBuildFields();
		var pos = Context.currentPos();

		if (!FileSystem.exists('alsoft.txt'))
			return fields;

		var newFields = fields.copy();
		for (i => field in fields)
		{
			if (field.name == 'ANDROID_OPENAL_CONFIG')
			{
				newFields[i] = {
					name: 'ANDROID_OPENAL_CONFIG',
					access: [APrivate, AStatic, AFinal],
					kind: FVar(macro :String, macro $v{File.getContent('alsoft.txt')}),
					pos: pos,
				};
			}
		}

		return newFields;
	}
	#end
}

