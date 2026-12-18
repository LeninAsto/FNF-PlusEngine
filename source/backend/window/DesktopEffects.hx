package backend.window;

#if windows
import slushithings.windows.WindowsCPP;
#end

class DesktopEffects
{
	static var preparedWallpapers:Map<String, String> = new Map();
	#if (windows || linux)
	static var wallpaperWorker:sys.thread.Thread;
	static var wallpaperWorkerStopped:sys.thread.Lock;
	static var desktopRestoreRequested:Bool = false;
	static var desktopRestoreSucceeded:Bool = false;
	#end

	public static function begin():Bool
	{
		#if (windows || linux)
		if (wallpaperWorker != null) return false;
		#if windows
		if (!WindowsCPP.beginModDesktopSnapshot()) return false;
		#else
		if (!PlasmaWallpaper.begin()) return false;
		#end
		try {
			desktopRestoreRequested = false;
			desktopRestoreSucceeded = false;
			var stopped = new sys.thread.Lock();
			wallpaperWorkerStopped = stopped;
			wallpaperWorker = sys.thread.Thread.create(function() {
				try {
					while (true) {
						var path:String = sys.thread.Thread.readMessage(true);
						if (path == null || path.length == 0) break;
						#if windows
						if (!WindowsCPP.setModDesktopWallpaper(path)) trace('Windows rejected the prepared wallpaper: $path');
						#else
						if (!PlasmaWallpaper.setWallpaper(path)) trace('Plasma rejected the prepared wallpaper: $path');
						#end
					}
				} catch (e:Dynamic) {
					trace('Wallpaper worker failed: $e');
				}
				try {
					#if windows
					desktopRestoreSucceeded = WindowsCPP.restoreModDesktopSnapshot();
					#else
					desktopRestoreSucceeded = PlasmaWallpaper.restore();
					#end
				} catch (e:Dynamic) trace('Desktop restoration failed: $e');
				stopped.release();
			});
			return true;
		} catch (e:Dynamic) {
			wallpaperWorker = null;
			wallpaperWorkerStopped = null;
			#if windows
			WindowsCPP.restoreModDesktopSnapshot();
			#else
			PlasmaWallpaper.restore();
			#end
			trace('Could not start wallpaper worker: $e');
			return false;
		}
		#else
		return false;
		#end
	}

	public static function hideOtherWindows():Bool
	{
		#if windows
		return WindowsCPP.hideModDesktopWindows();
		#else
		return false;
		#end
	}

	public static function hideElements(taskbar:Bool, icons:Bool):Bool
	{
		#if windows
		return WindowsCPP.hideModDesktopShell(taskbar, icons);
		#else
		return false;
		#end
	}

	public static function preloadWallpaper(mod:String, image:String):Bool
	{
		#if ((windows || linux) && MODS_ALLOWED)
		var key = mod + ':' + image;
		if (wallpaperWorker == null || desktopRestoreRequested) return false;
		if (preparedWallpapers.exists(key)) return true;
		if (!backend.ModPathResolver.isSafeModFolder(mod) || image == null || !StringTools.startsWith(image, 'images/')) {
			trace('Wallpaper preparation failed: invalid mod or image path (mod=$mod, image=$image)');
			return false;
		}
		var path = backend.Mods.resolveModPath(mod, image);
		if (path == null || !backend.Paths.safeModPathExists(path) || backend.Paths.safeModIsDirectory(path)) {
			trace('Wallpaper preparation failed: image not found (mod=$mod, image=$image, resolved=$path)');
			return false;
		}
		try {
			path = sys.FileSystem.fullPath(path);
			#if windows
			if (!WindowsCPP.prepareModDesktopWallpaper()) {
				trace('Wallpaper preparation failed: unable to snapshot Windows wallpapers; check the native diagnostic');
				return false;
			}
			path = DesktopWallpaperCache.prepare(path);
			if (path == null) {
				trace('Wallpaper preparation failed: could not decode or cache $image');
				return false;
			}
			#else
			sys.io.File.getBytes(path);
			#end
			preparedWallpapers.set(key, path);
			return true;
		} catch (e:Dynamic) {
			trace('Could not prepare wallpaper $image: $e');
			return false;
		}
		#else
		return false;
		#end
	}

	public static function applyWallpaper(mod:String, image:String):Bool
	{
		#if ((windows || linux) && MODS_ALLOWED)
		var key = mod + ':' + image;
		if (!preparedWallpapers.exists(key)) return false;
		if (wallpaperWorker == null || desktopRestoreRequested) return false;
		wallpaperWorker.sendMessage(preparedWallpapers.get(key));
		return true;
		#else
		return false;
		#end
	}

	public static function requestRestore():Bool
	{
		#if (windows || linux)
		if (wallpaperWorker == null) return false;
		if (!desktopRestoreRequested)
		{
			desktopRestoreRequested = true;
			wallpaperWorker.sendMessage('');
		}
		return true;
		#else
		return false;
		#end
	}

	public static function restore():Bool
	{
		preparedWallpapers.clear();
		#if (windows || linux)
		if (wallpaperWorker != null) {
			// Drain queued changes before restoring, so a late worker cannot overwrite the original wallpaper.
			requestRestore();
			wallpaperWorkerStopped.wait();
			wallpaperWorker = null;
			wallpaperWorkerStopped = null;
			desktopRestoreRequested = false;
			if (desktopRestoreSucceeded)
			{
				#if windows
				DesktopWallpaperCache.clear();
				#end
				return true;
			}
		}
		#if windows
		var restored = WindowsCPP.restoreModDesktopSnapshot();
		if (restored) DesktopWallpaperCache.clear();
		return restored;
		#else
		return PlasmaWallpaper.restore();
		#end
		#else
		return true;
		#end
	}
}
