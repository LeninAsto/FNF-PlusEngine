package;

import debug.FPSCounter;
import debug.TraceDisplay;
import debug.TraceButton;
import debug.ModsButton;
import backend.ClientPrefs;
import backend.Screenshot;
import objects.MaterialVolumeTray;
import flixel.FlxGame;
import flixel.FlxState;
import InitState.InitialState;
import openfl.Lib;
import openfl.display.Sprite;
import openfl.display.Bitmap;
import openfl.display.BitmapData;
import openfl.display.StageScaleMode;
import lime.app.Application;
#if HSCRIPT_ALLOWED
import crowplexus.iris.Iris;
import psychlua.backend.HScript.HScriptInfos;
#end
import openfl.events.KeyboardEvent;
import openfl.events.Event;
#if desktop
import openfl.ui.Keyboard;
#end
import flixel.util.FlxTimer;
#if (linux || mac)
import lime.graphics.Image;
#end
import backend.Highscore;
import lime.system.System as LimeSystem;
import slushithings.windows.WindowsAPI;

// NATIVE API STUFF, YOU CAN IGNORE THIS AND SCROLL //
#if (linux && !debug)
@:cppInclude('./external/gamemode_client.h')
@:cppFileCode('#define GAMEMODE_AUTO')
#end
// // // // // // // // //
class Main extends Sprite
{
	public static final game = {
		width: 1280, // WINDOW width
		height: 720, // WINDOW height
		initialState: () -> new InitialState(), // initial game state
		framerate: 60, // default framerate
		skipSplash: true, // if the default flixel splash screen should be skipped
		startFullscreen: false // if the game should start at fullscreen mode
	};

	public static var fpsVar:FPSCounter;
	public static var traceDisplay:TraceDisplay;
	public static var traceButton:TraceButton;
	public static var modsButton:ModsButton;
	public static var debugButtonLayer:Sprite;
	public static var materialVolumeTray:MaterialVolumeTray;

	public static final platform:String = #if mobile "Phones" #else "PCs" #end;
	public static var watermarkSprite:Sprite = null;
	public static var watermark:Bitmap = null;

	// Window focus management
	public static var focused:Bool = true;

	var lastReportedVolume:Float = 1.0;
	var windowCloseDispatched:Bool = false;
	#if desktop
	var scriptRestartPending:Bool = false;
	#end

	// You can pretty much ignore everything from here on - your code should go in your states.

	public static function main():Void
	{
		// Install the handlers before constructing Main so startup/storage failures
		// on mobile also reach the recovery screen.
		backend.CrashHandler.init();

		#if (sys && (debug || NATIVE_BACKEND_TEST))
		if (Sys.args().indexOf('--native-backend-self-test') != -1)
		{
			var exitCode:Int = 0;
			try
			{
				tests.NativeBackendChecks.run();
				sys.io.File.saveContent('native-backend-checks.txt',
					'PASS: native batch parity and benchmark.' + tests.NativeBackendChecks.report);
			}
			catch (error:Dynamic)
			{
				exitCode = 1;
				sys.io.File.saveContent('native-backend-checks.txt', 'FAIL: ' + error + '\n'
					+ haxe.CallStack.toString(haxe.CallStack.exceptionStack()));
			}
			tests.NativeBackendChecks.exitProcess(exitCode);
			return;
		}
		#end

		#if (cpp && windows)
		final maxInstanceSlots:Int = ClientPrefs.loadMaxInstanceSlotsEarly();
		if (!backend.Native.reserveInstanceSlot(maxInstanceSlots))
		{
			backend.Native.showInstanceLimitMessage(maxInstanceSlots);
			Sys.exit(0);
			return;
		}
		#end

		Lib.current.addChild(new Main());
		#if cpp
		cpp.NativeGc.enable(true);
		#elseif hl
		hl.Gc.enable(true);
		#end
	}

	public function new()
	{
		super();
		#if mobile
		#if android
		ClientPrefs.loadStorageTypeEarly();
		StorageUtil.requestPermissions();
		#end
		Sys.setCwd(StorageUtil.getStorageDirectory());
		#if android
		backend.Language.reloadPhrases();
		#end
		#end
		#if (cpp && windows)
		backend.Native.fixScaling();
		// Initialize window transparency support
		WindowsAPI.setWindowLayered();
		// Set window border color to purple (128, 41, 182)
		WindowsAPI.setWindowBorderColor(128, 41, 182);
		#end

		#if VIDEOS_ALLOWED
		initHxvlc();
		#end

		Mods.loadTopMod();

		FlxG.save.bind('funkin', CoolUtil.getSavePath());
		Highscore.load();

		#if HSCRIPT_ALLOWED
		Iris.warn = function(x, ?pos:haxe.PosInfos)
		{
			Iris.logLevel(WARN, x, pos);
			var newPos:HScriptInfos = cast pos;
			if (newPos.showLine == null)
				newPos.showLine = true;
			var msgInfo:String = (newPos.funcName != null ? '(${newPos.funcName}) - ' : '') + '${newPos.fileName}:';
			#if LUA_ALLOWED
			if (newPos.isLua == true)
			{
				msgInfo += 'HScript:';
				newPos.showLine = false;
			}
			#end
			if (newPos.showLine == true)
			{
				msgInfo += '${newPos.lineNumber}:';
			}
			msgInfo += ' $x';
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.main.warning_value', "WARNING: {1}", [msgInfo]), FlxColor.YELLOW);
		}
		Iris.error = function(x, ?pos:haxe.PosInfos)
		{
			Iris.logLevel(ERROR, x, pos);
			var newPos:HScriptInfos = cast pos;
			if (newPos.showLine == null)
				newPos.showLine = true;
			var msgInfo:String = (newPos.funcName != null ? '(${newPos.funcName}) - ' : '') + '${newPos.fileName}:';
			#if LUA_ALLOWED
			if (newPos.isLua == true)
			{
				msgInfo += 'HScript:';
				newPos.showLine = false;
			}
			#end
			if (newPos.showLine == true)
			{
				msgInfo += '${newPos.lineNumber}:';
			}
			msgInfo += ' $x';
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.main.error_value', "ERROR: {1}", [msgInfo]), FlxColor.RED);
		}
		Iris.fatal = function(x, ?pos:haxe.PosInfos)
		{
			Iris.logLevel(FATAL, x, pos);
			var newPos:HScriptInfos = cast pos;
			if (newPos.showLine == null)
				newPos.showLine = true;
			var msgInfo:String = (newPos.funcName != null ? '(${newPos.funcName}) - ' : '') + '${newPos.fileName}:';
			#if LUA_ALLOWED
			if (newPos.isLua == true)
			{
				msgInfo += 'HScript:';
				newPos.showLine = false;
			}
			#end
			if (newPos.showLine == true)
			{
				msgInfo += '${newPos.lineNumber}:';
			}
			msgInfo += ' $x';
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.main.fatal_value', "FATAL: {1}", [msgInfo]), 0xFFBB0000);
		}
		scripting.ScriptBackend.setup();
		#end

		#if LUA_ALLOWED Lua.set_callbacks_function(cpp.Callable.fromStaticFunction(psychlua.backend.CallbackHandler.call)); #end
		Controls.instance = new Controls();
		ClientPrefs.loadDefaultKeys();
		#if ACHIEVEMENTS_ALLOWED Achievements.load(); #end

		#if mobile
		FlxG.signals.postGameStart.addOnce(() ->
		{
			FlxG.scaleMode = new mobile.backend.MobileScaleMode();
			positionDebugOverlays();
		});
		FlxG.signals.focusGained.add(() ->
		{
			// The surface can be recreated after Android returns from background.
			// Recreate the scale mode after it has settled so Infinity Display never
			// keeps the invalid dimensions from the paused surface.
			new FlxTimer().start(0.12, function(_) mobile.backend.MobileScaleMode.refreshAfterFocus());
		});
		#end

		#if HSCRIPT_ALLOWED
		FlxG.signals.preStateCreate.add(function(state:FlxState)
		{
			if (state != null && Std.isOfType(state, backend.MusicBeatState))
			{
				var musicState:backend.MusicBeatState = cast state;
				if (musicState.isScriptedState)
				{
					#if MODS_ALLOWED
					if (musicState.scriptOwnerMod != null)
					{
						Mods.currentModDirectory = musicState.scriptOwnerMod;
						Mods.pushGlobalMods();
					}
					#end
					musicState.initPsychCamera();
				}
			}
		});
		#end

		addChild(new FlxGame(game.width, game.height, game.initialState, game.framerate, game.framerate, game.skipSplash, game.startFullscreen));
		// Install cache cleanup and deferred-GC hooks after FlxG has initialized
		// its global signals. Paths.init() is idempotent for reload-friendly builds.
		Paths.init();
		initializeMaterialVolumeTray();
		backend.RenderInterpolation.install();

		fpsVar = new FPSCounter(10, 3, 0xFFFFFF);
		addChild(fpsVar);

		traceDisplay = new TraceDisplay(10, 100, 0xFFFFFF);
		addChild(traceDisplay);

		#if mobile
		debugButtonLayer = new Sprite();
		Lib.current.stage.addChild(debugButtonLayer);
		traceButton = new TraceButton();
		debugButtonLayer.addChild(traceButton);
		modsButton = new ModsButton();
		debugButtonLayer.addChild(modsButton);
		#end

		Lib.current.stage.align = "tl";
		Lib.current.stage.scaleMode = StageScaleMode.NO_SCALE;
		if (fpsVar != null)
		{
			positionDebugOverlays();
		}

		#if (linux || mac) // fix the app icon not showing up on the Linux Panel / Mac Dock
		var icon = Image.fromFile("icon.png");
		Lib.current.stage.window.setIcon(icon);
		#end

		#if html5
		FlxG.autoPause = false;
		FlxG.mouse.visible = false;
		#end

		FlxG.fixedTimestep = false;
		FlxG.game.focusLostFramerate = #if mobile 30 #else 60 #end;
		FlxG.keys.preventDefaultKeys = [TAB];

		#if DISCORD_ALLOWED
		DiscordClient.prepare();
		#end

		#if desktop
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, toggleFullScreen);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, restartScriptsShortcut);
		FlxG.signals.preStateCreate.add(prepareScriptRestart);
		Screenshot.init(); // Initialize screenshot folder
		#end

		#if mobile
		#if android FlxG.android.preventDefaultKeys = [BACK]; #end
		LimeSystem.allowScreenTimeout = ClientPrefs.data.screensaver;
		#end

		try
		{
			if (Application.current != null && Application.current.window != null && Reflect.hasField(Application.current.window, 'vsync'))
				Reflect.setProperty(Application.current.window, 'vsync', ClientPrefs.getEffectiveVSync());
		}
		catch (_:Dynamic) {}

		#if desktop
		// Run script cleanup before Lime closes the window or Windows starts its fade.
		if (Application.current != null && Application.current.window != null)
			Application.current.window.onClose.add(onWindowClose);
		#end
		#if (cpp && windows)
		// Add window focus handlers
		Application.current.window.onFocusIn.add(onWindowFocusIn);
		Application.current.window.onFocusOut.add(onWindowFocusOut);
		#end

		// shader coords fix
		var resizeDebounceTimer:FlxTimer = null;
		var lastResizeWidth:Int = -1;
		var lastResizeHeight:Int = -1;
		function handleGameResized():Void
		{
			backend.RenderInterpolation.syncAllCameras();

			// Reapply the final positions after the window has settled.
			positionDebugOverlays();
			positionWatermark();

			if (FlxG.cameras != null)
			{
				for (cam in FlxG.cameras.list)
				{
					if (cam != null && cam.filters != null)
						resetSpriteCache(cam.flashSprite);
				}
			}

			if (FlxG.game != null)
				resetSpriteCache(FlxG.game);
		}

		FlxG.signals.gameResized.add(function(w, h)
		{
			if (w == lastResizeWidth && h == lastResizeHeight)
				return;
			lastResizeWidth = w;
			lastResizeHeight = h;

			// Keep lightweight overlays responsive while dragging the border. Camera
			// interpolation and bitmap-cache invalidation wait until resizing settles.
			positionDebugOverlays();
			positionWatermark();

			if (resizeDebounceTimer == null)
				resizeDebounceTimer = new FlxTimer();
			resizeDebounceTimer.start(0.15, function(_)
			{
				handleGameResized();
			});
		});

		setupGame();
	}

	#if desktop
	/** Ctrl+Shift+R restarts through the normal startup state, without launching a new process. */
	function restartScriptsShortcut(event:KeyboardEvent):Void
	{
		if (event.keyCode != Keyboard.R || !event.ctrlKey || !event.shiftKey || scriptRestartPending
			|| FlxG.state == null)
			return;

		scriptRestartPending = true;
		// Bypass the usual fade; the old state is still destroyed by Flixel.
		flixel.addons.transition.FlxTransitionableState.skipNextTransIn = true;
		flixel.addons.transition.FlxTransitionableState.skipNextTransOut = true;
		FlxG.switchState(() -> new InitState.InitialState());
	}

	/** Runs after the previous state has been destroyed and before startup creates scripts. */
	function prepareScriptRestart(state:FlxState):Void
	{
		if (!scriptRestartPending || !Std.isOfType(state, InitialState))
			return;
		scriptRestartPending = false;
		#if HSCRIPT_ALLOWED
		scripting.GlobalScriptManager.dispose();
		scripting.ScriptRegistry.dispose();
		scripting.ScriptedStates.activeScriptedState = null;
		scripting.ScriptedStates.activeScriptedMod = null;
		states.PlayState.returnToScriptedState = null;
		#end
		states.PlayState.startOnTime = 0;
		states.TitleState.initialized = false;
		states.TitleState.closedState = false;
		if (traceDisplay != null) traceDisplay.clear();
	}
	#end

	public static function positionDebugOverlays():Void
	{
		var bounds = debug.DebugOverlayLayout.gameBounds();

		if (fpsVar != null)
			fpsVar.positionFPS(bounds.left + debug.DebugOverlayLayout.FPS_MARGIN_X,
				bounds.top + debug.DebugOverlayLayout.FPS_MARGIN_Y, 1.0);
		if (traceDisplay != null)
			traceDisplay.positionTrace(bounds.left + debug.DebugOverlayLayout.TRACE_MARGIN_X,
				bounds.top + debug.DebugOverlayLayout.TRACE_OFFSET_Y);

		#if mobile
		if (traceButton != null)
			traceButton.updatePosition();
		if (modsButton != null)
			modsButton.updatePosition();
		bringDebugButtonsToFront();
		#end
	}

	public static function bringDebugButtonsToFront():Void
	{
		#if mobile
		if (debugButtonLayer != null && debugButtonLayer.parent != null)
			debugButtonLayer.parent.setChildIndex(debugButtonLayer, debugButtonLayer.parent.numChildren - 1);
		#end
	}

	public static function refreshWatermark():Void
	{
		if (watermarkSprite == null || openfl.Lib.current == null || openfl.Lib.current.stage == null)
			return;
		watermarkSprite.visible = ClientPrefs.data.showWatermark;
		var stage = openfl.Lib.current.stage;
		if (watermarkSprite.parent != stage)
			stage.addChild(watermarkSprite);
		if (stage.getChildIndex(watermarkSprite) != stage.numChildren - 1)
			stage.setChildIndex(watermarkSprite, stage.numChildren - 1);
		positionWatermark();
	}

	#if VIDEOS_ALLOWED
	static function initHxvlc():Void
	{
		try
		{
			var options = hxvlc.impl.Instance.defaultArgs();
			#if windows
			// hxvlc 2.3.1 ships a plugins.dat whose recorded timestamps can differ
			// after Lime copies the DLLs. Rebuild it instead of trusting a stale cache.
			options.remove('--no-plugins-scan');
			if (!options.contains('--reset-plugins-cache'))
				options.push('--reset-plugins-cache');
			#end
			hxvlc.util.Handle.init(options);
			trace('hxvlc initialized successfully');
		}
		catch (e:Dynamic)
		{
			trace('hxvlc initialization failed: $e');
		}
	}
	#end

	function initializeMaterialVolumeTray():Void
	{
		if (FlxG.game == null || Lib.current == null || Lib.current.stage == null)
			return;

		FlxG.sound.soundTrayEnabled = false;
		lastReportedVolume = FlxG.sound.muted ? 0 : FlxG.sound.volume;

		if (materialVolumeTray == null)
			materialVolumeTray = new MaterialVolumeTray();

		if (materialVolumeTray.parent != Lib.current.stage)
		{
			if (materialVolumeTray.parent != null)
				materialVolumeTray.parent.removeChild(materialVolumeTray);
			Lib.current.stage.addChild(materialVolumeTray);
		}
		Lib.current.stage.setChildIndex(materialVolumeTray, Lib.current.stage.numChildren - 1);

		FlxG.sound.onVolumeChange.add(onVolumeChanged);
	}

	function onVolumeChanged(volume:Float):Void
	{
		lastReportedVolume = volume;
		preserveSavedMasterVolume(FlxG.sound.volume, true);

		if (materialVolumeTray != null)
			materialVolumeTray.showVolume(volume);
	}

	function preserveSavedMasterVolume(targetVolume:Float, ?flush:Bool = false):Void
	{
		if (FlxG.save == null || !FlxG.save.isBound)
			return;

		FlxG.save.data.volume = targetVolume;
		FlxG.save.data.mute = FlxG.sound.muted;
		if (flush)
			FlxG.save.flush();
	}

	static function resetSpriteCache(sprite:Sprite):Void
	{
		@:privateAccess {
			sprite.__cacheBitmap = null;
			sprite.__cacheBitmapData = null;
		}
	}

	function toggleFullScreen(event:KeyboardEvent)
	{
		if (Controls.instance.justReleased('fullscreen'))
			backend.WindowMode.toggleFullscreen();
	}

	public static function positionWatermark():Void
	{
		if (watermarkSprite != null && watermark != null)
		{
			var marginX = 10;
			var marginY = 10;
			var stageW = openfl.Lib.current.stage.stageWidth;
			var stageH = openfl.Lib.current.stage.stageHeight;
			watermarkSprite.x = stageW - watermark.width - marginX;
			watermarkSprite.y = stageH - watermark.height - marginY;
		}
	}

	#if desktop
	static function runCloseHook(name:String, callback:Void->Void):Void
	{
		try callback() catch (e:Dynamic) trace('Error in window close hook $name: $e');
	}

	function onWindowClose():Void
	{
		if (windowCloseDispatched)
		{
			#if (cpp && windows)
			if (WindowsAPI.isClosing && !WindowsAPI.closeFadeFinished)
				Application.current.window.onClose.cancel();
			#end
			return;
		}
		windowCloseDispatched = true;
		{
			runCloseHook('global', () -> backend.MusicBeatState.callOnGlobalScript('onClose', []));
			var state = FlxG.state;
			if (Std.isOfType(state, backend.MusicBeatState))
			{
				var musicState:backend.MusicBeatState = cast state;
				runCloseHook('state companion', () -> musicState.callOnCompanionScript('onClose', []));
				if (Std.isOfType(state, states.PlayState))
				{
					var play:states.PlayState = cast state;
					runCloseHook('Lua', () -> play.callOnLuas('onClose', [], true));
					runCloseHook('Iris', () -> play.callOnHScript('onClose', [], true));
				}
				runCloseHook('state', () -> musicState.onClose());
			}
			var sub:flixel.FlxSubState = state != null ? state.subState : null;
			while (sub != null)
			{
				if (Std.isOfType(sub, backend.MusicBeatSubstate))
				{
					var musicSub:backend.MusicBeatSubstate = cast sub;
					runCloseHook('substate companion', () -> musicSub.callOnCompanionScript('onGameClose', []));
					runCloseHook('substate', () -> musicSub.onGameClose());
				}
				sub = sub.subState;
			}
			#if WINDOWS_FUNCTIONS_ALLOWED
			runCloseHook('desktop snapshot', () -> psychlua.backend.WindowTweens.resetModSystemState());
			#end
		}
		#if (cpp && windows)
		WindowsAPI.stopGDIThread();
		#end
		#if (cpp && windows)
		if (!ClientPrefs.data.instantWindowClose)
			WindowsAPI.fadeOutAndExit();
		#end
	}
	#end

	#if (cpp && windows)
	function onWindowFocusOut():Void
	{
		focused = false;
		backend.WindowsEfficiency.setBackground(true);
	}

	function onWindowFocusIn():Void
	{
		backend.WindowsEfficiency.setBackground(false);
		ClientPrefs.applyFramePacing();

		new FlxTimer().start(0.2, function(tmr:FlxTimer)
		{
			focused = true;
		});
	}
	#end

	private function setupGame():Void
	{
		trace('\n\n' + backend.Native.buildSystemInfo());

		var flxGraphic = backend.Paths.image("loading_screen/icon.png");
		if (flxGraphic != null)
		{
			var bmpData:openfl.display.BitmapData = flxGraphic.bitmap.clone();
			if (watermarkSprite != null && watermarkSprite.parent != null)
			{
				watermarkSprite.parent.removeChild(watermarkSprite);
			}
			watermark = new openfl.display.Bitmap(bmpData);
			watermark.smoothing = true;
			watermarkSprite = new openfl.display.Sprite();
			watermarkSprite.addChild(watermark);
			var scale:Float = 0.2;
			watermark.scaleX = scale;
			watermark.scaleY = scale;
			positionWatermark();
			watermarkSprite.alpha = 0.5;
			watermarkSprite.visible = ClientPrefs.data.showWatermark;
			openfl.Lib.current.stage.addChild(watermarkSprite);
		}
		else
		{
			trace('The watermark could not be loaded using backend.Paths.image("loading_screen/icon.png").');
		}

		refreshWatermark();
		openfl.Lib.current.stage.addEventListener(Event.ENTER_FRAME, function(_) refreshWatermark());
	}
}

