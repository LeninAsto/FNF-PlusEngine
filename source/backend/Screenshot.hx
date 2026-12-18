package backend;

import flixel.FlxG;
import flixel.util.FlxColor;
import sys.FileSystem;
#if windows
import lime.graphics.ImageFileFormat;
import lime.graphics.RenderContext;
import sys.io.File;
#end

/**
 * Screenshot utility for capturing game screenshots
 * Captures the rendered game frame on Windows
 * Press the Screenshot binding (F6 by default) to take a screenshot
 */
class Screenshot
{
	public static var screenshotFolder:String = 'screenshots';
	public static var enabled:Bool = true;

	private static var lastScreenshotTime:Float = 0;
	private static var screenshotCooldown:Float = 0.5; // Cooldown in seconds to prevent spam
	#if windows
	static var pendingPath:String;
	#end

	/**
	 * Initialize screenshot folder
	 */
	public static function init():Void
	{
		#if desktop
		FlxG.signals.postUpdate.add(checkShortcut);
		#end
		#if windows
		FlxG.stage.window.onRender.add(captureRenderedFrame, false, -100);
		#end
		#if sys
		var path:String = Sys.getCwd() + screenshotFolder;
		if (!FileSystem.exists(path))
		{
			FileSystem.createDirectory(path);
			trace('Created screenshots folder at: $path');
		}
		#end
	}

	#if desktop
	static function checkShortcut():Void
	{
		if (options.ControlsSubState.isRebinding) return;
		var keys = ClientPrefs.keyBinds.get('screenshot');
		if (keys == null || !FlxG.keys.anyJustPressed(keys)) return;
		if (FlxG.keys.justPressed.F5 && FlxG.state != null)
		{
			var sub = FlxG.state.subState;
			while (sub != null)
			{
				if (Std.isOfType(sub, substates.PauseSubState)) return;
				sub = sub.subState;
			}
			if (Std.isOfType(FlxG.state, states.FreeplayState) || Std.isOfType(FlxG.state, states.plus.FreeplayStatePlus)) return;
		}
		capture();
	}
	#end

	/**
	 * Queue a screenshot of the next rendered game frame
	 * @param customName Optional custom name for the screenshot
	 * @return true if the capture was queued
	 */
	public static function capture(?customName:String):Bool
	{
		if (!enabled #if windows || pendingPath != null #end)
			return false;

		// Check cooldown
		var currentTime:Float = Date.now().getTime();
		if (currentTime - lastScreenshotTime < screenshotCooldown * 1000)
			return false;

		lastScreenshotTime = currentTime;

		#if windows
		try
		{
			// Generate filename
			var filename:String = customName != null ? customName : generateFilename();
			var fullPath:String = FileSystem.absolutePath(Sys.getCwd() + screenshotFolder + '/' + filename);

			pendingPath = fullPath;
			return true;
		}
		catch (e:Dynamic)
		{
			trace('Error taking screenshot: $e');
			return false;
		}
		#else
		trace('Screenshots are only available on Windows');
		return false;
		#end
	}

	#if windows
	static function captureRenderedFrame(context:RenderContext):Void
	{
		if (pendingPath == null)
			return;
		var path = pendingPath;
		pendingPath = null;
		try
		{
			var image = FlxG.stage.window.readPixels();
			var png = image != null ? image.encode(ImageFileFormat.PNG) : null;
			if (png == null)
			{
				trace('Error taking screenshot: could not read the rendered frame');
				return;
			}
			File.saveBytes(path, png);
			showNotification('Screenshot saved!');
			trace('Saved to $path');
		}
		catch (e:Dynamic)
		{
			trace('Error taking screenshot: $e');
		}
	}
	#end

	/**
	 * Generate filename with timestamp
	 */
	private static function generateFilename():String
	{
		var date:Date = Date.now();
		var year:String = Std.string(date.getFullYear());
		var month:String = padZero(date.getMonth() + 1);
		var day:String = padZero(date.getDate());
		var hours:String = padZero(date.getHours());
		var minutes:String = padZero(date.getMinutes());
		var seconds:String = padZero(date.getSeconds());

		return 'screenshot_${year}-${month}-${day}_${hours}-${minutes}-${seconds}.png';
	}

	/**
	 * Pad number with zero
	 */
	private static function padZero(num:Int):String
	{
		return (num < 10) ? '0$num' : Std.string(num);
	}

	/**
	 * Show screenshot notification
	 */
	private static function showNotification(message:String):Void
	{
		// Create a simple text notification
		if (FlxG.state != null)
		{
			var host:flixel.FlxState = FlxG.state;
			while (host.subState != null) host = host.subState;
			var text:flixel.text.FlxText = new flixel.text.FlxText(0, 50, FlxG.width, message);
			text.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
			text.scrollFactor.set();
			text.cameras = host.cameras != null ? host.cameras : [FlxG.cameras.list[FlxG.cameras.list.length - 1]];
			host.add(text);

			// Fade out and remove after 2 seconds
			flixel.tweens.FlxTween.tween(text, {alpha: 0}, 1.5, {
				startDelay: 0.5,
				onComplete: function(_)
				{
					host.remove(text, true);
					text.destroy();
				}
			});
		}
	}
}

