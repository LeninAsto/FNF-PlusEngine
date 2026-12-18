package backend.window;

#if linux
import haxe.Json;
import sys.io.Process;

/** Plasma owns wallpapers on X11 and XWayland; X11 itself has no wallpaper API. */
class PlasmaWallpaper
{
	static var tool:String;
	static var snapshot:Array<Dynamic>;
	static var active:Bool = false;
	static var changed:Bool = false;
	static inline var MARKER:String = 'PLUS_ENGINE_DESKTOP:';

	public static function supported():Bool
	{
		var display = Sys.getEnv('DISPLAY');
		var desktop = Sys.getEnv('XDG_CURRENT_DESKTOP');
		if (display == null || display.length == 0 || desktop == null || desktop.toLowerCase().indexOf('kde') < 0)
			return false;
		var driver = Sys.getEnv('SDL_VIDEODRIVER');
		var session = Sys.getEnv('XDG_SESSION_TYPE');
		if (driver != null && driver.toLowerCase() == 'wayland') return false;
		if (session != null && session.toLowerCase() == 'wayland' && (driver == null || driver.toLowerCase() != 'x11')) return false;
		return findTool() != null && Sys.getEnv('DBUS_SESSION_BUS_ADDRESS') != null;
	}

	static function findTool():String
	{
		if (tool != null) return tool;
		var path = Sys.getEnv('PATH');
		if (path == null) return null;
		for (name in ['qdbus6', 'qdbus-qt6', 'qdbus', 'qdbus-qt5'])
			for (directory in path.split(':'))
			{
				var candidate = haxe.io.Path.join([directory, name]);
				if (sys.FileSystem.exists(candidate) && !sys.FileSystem.isDirectory(candidate)) return tool = candidate;
			}
		for (candidate in ['/usr/lib64/qt6/bin/qdbus', '/usr/lib/qt6/bin/qdbus', '/usr/lib64/qt5/bin/qdbus'])
			if (sys.FileSystem.exists(candidate) && !sys.FileSystem.isDirectory(candidate)) return tool = candidate;
		return null;
	}

	static function run(script:String):Null<String>
	{
		var binary = findTool();
		if (binary == null) return null;
		var process:Process = null;
		try {
			process = new Process(binary, ['org.kde.plasmashell', '/PlasmaShell', 'org.kde.PlasmaShell.evaluateScript', script]);
			var output = process.stdout.readAll().toString();
			var error = process.stderr.readAll().toString();
			var code = process.exitCode();
			process.close();
			if (code != 0) { trace('Plasma desktop request failed: $error'); return null; }
			var index = output.indexOf(MARKER);
			return index >= 0 ? StringTools.trim(output.substr(index + MARKER.length)) : null;
		} catch (e:Dynamic) {
			if (process != null) try process.close() catch (_:Dynamic) {}
			trace('Plasma desktop request failed: $e');
			return null;
		}
	}

	public static function begin():Bool
	{
		if (active || !supported()) return false;
		var script = 'var all=desktops(), out=[]; for(var i=0;i<all.length;i++){var d=all[i]; if(d.screen<0)continue; d.currentConfigGroup=["Wallpaper","org.kde.image","General"]; out.push({id:d.id,plugin:d.wallpaperPlugin,mode:d.wallpaperMode,image:d.readConfig("Image","")});} print("PLUS_ENGINE_DESKTOP:"+JSON.stringify(out));';
		var output = run(script);
		if (output == null) return false;
		try {
			var value:Dynamic = Json.parse(output);
			if (!Std.isOfType(value, Array)) return false;
			var entries:Array<Dynamic> = cast value;
			if (entries.length == 0) return false;
			for (entry in entries)
				if (entry.plugin != 'org.kde.image' || entry.image == null || Std.string(entry.image).length == 0
					|| (entry.mode != null && entry.mode != '' && entry.mode != 'SingleImage')) return false;
			snapshot = entries;
			active = true;
			changed = false;
			return true;
		} catch (e:Dynamic) { trace('Could not read Plasma wallpaper snapshot: $e'); return false; }
	}

	public static function setWallpaper(path:String):Bool
	{
		if (!active || snapshot == null || path == null) return false;
		var parts = path.split('/');
		for (i in 0...parts.length) parts[i] = StringTools.urlEncode(parts[i]).split('+').join('%20');
		var uri = 'file://' + parts.join('/');
		var saved = Json.stringify(snapshot);
		var script = 'var saved=' + saved + ', all=desktops(), found={}; for(var i=0;i<all.length;i++){var d=all[i];if(d.screen>=0)found[d.id]=d;} var ok=true;for(var j=0;j<saved.length;j++){var d=found[saved[j].id];if(!d||d.wallpaperPlugin!==saved[j].plugin)ok=false;} if(ok){for(var j=0;j<saved.length;j++){var d=found[saved[j].id];d.currentConfigGroup=["Wallpaper","org.kde.image","General"];d.writeConfig("Image",' + Json.stringify(uri) + ');d.reloadConfig();}} print("PLUS_ENGINE_DESKTOP:"+(ok?"OK":"CHANGED"));';
		// A partial D-Bus failure may have applied a subset; always attempt restoration.
		changed = true;
		return run(script) == 'OK';
	}

	public static function restore():Bool
	{
		if (!active) return true;
		if (changed)
		{
			var script = 'var saved=' + Json.stringify(snapshot) + ',all=desktops(),found={};for(var i=0;i<all.length;i++)found[all[i].id]=all[i];var ok=true;for(var j=0;j<saved.length;j++){var d=found[saved[j].id];if(!d||d.wallpaperPlugin!==saved[j].plugin){ok=false;continue;}d.currentConfigGroup=["Wallpaper","org.kde.image","General"];d.writeConfig("Image",saved[j].image);d.reloadConfig();}print("PLUS_ENGINE_DESKTOP:"+(ok?"OK":"MISSING"));';
			if (run(script) != 'OK') return false;
		}
		active = false;
		changed = false;
		snapshot = null;
		return true;
	}
}
#end
