package backend;

import flixel.util.FlxSave;
import flixel.input.keyboard.FlxKey;
import flixel.input.gamepad.FlxGamepadInputID;
import states.TitleState;
#if android
import mobile.backend.PsychJNI;
#end

// Add a variable here and it will get automatically saved
@:structInit class SaveVariables
{
	// Mobile / touch
	public var extraButtons:String = "NONE"; // mobile extra button option
	public var hitboxPos:Bool = true; // hitbox extra button position option
	public var dynamicColors:Bool = true; // yes cause its cool -Karim
	public var controlsAlpha:Float = FlxG.onMobile ? 0.6 : 0;
	public var hitboxIndicatorAlpha:Float = 1;
	public var showTouchPointer:Bool = true; // show touch pointer indicator (like Android dev option)
	public var showMobileDebugButtons:Bool = true; // show the trace/mod-state buttons on mobile
	public var mobileReceptorAlign:Bool = false; // Align receptors with hitbox lanes (mobile only, may break scripts)
	public var hitboxType:String = "Gradient";

	// Window / platform
	public var screensaver:Bool = false;
	public var infinityDisplay:Bool = false; // Extend viewport vertically for modern screens while keeping game at 16:9
	#if android
	public var storageType:String = "EXTERNAL_DATA";
	public var showAndroidLauncher:Bool = true;
	public var androidLauncherAutoStart:Bool = false;
	#end
	public var popUpRating:Bool = true;
	public var showVersionText:Bool = false;
	public var naughtynessResults:Bool = true;
	public var gameOverVibration:Bool = false;
	#if windows
	public var windowResolution:String = 'Default';
	public var fullscreenMode:String = 'Borderless'; // 'Borderless', 'Borderless Fix', 'Exclusive'
	public var windowsGDIEffects:Bool = false; // Requires manual user consent in Gameplay Settings
	public var maxInstanceSlots:Int = 1; // Maximum simultaneous Plus Engine windows allowed
	public var changeWindowBorderColorWithNoteHit:Bool = false; // Changes window border color on note hit (Windows 11 only)
	#end

	// FPS / runtime
	public var showFPS:Bool = true;
	public var vsync:Bool = false;
	public var fpsCounterMode:String = #if mobile 'Visible No Background' #else 'Visible with Background' #end; // FPS counter visibility/detail mode
	public var fpsCounterStyle:String = 'Plus';
	public var fpsDebugLevel:Int = #if mobile 1 #else 2 #end; // Legacy FPSCounter debug level (persistent)
	public var fpsRainbowColor:Bool = false;
	public var fpsInterpolateColor:Bool = false;
	public var framerate:Int = 60;
	public var framerateMode:String = 'Psych';
	public var uncapFramerate:Bool = false;
	public var fpsRework:Bool = false;
	public var showRenderedNotes:Bool = false;
	public var showChartDiagnostics:Bool = false;
	public var enableGameplayGC:Bool = true;
	public var chartMemoryGuard:Bool = true;
	public var chartMemoryLimitGB:Float = 10.0;
	public var skipDenseBotplayScripts:Bool = false;

	// Gameplay
	public var downScroll:Bool = false;
	public var middleScroll:Bool = false;
	public var opponentStrums:Bool = true;
	public var ghostTapping:Bool = true;
	public var hitsoundEnabled:Bool = false;
	public var hitsoundMode:String = 'Notes';
	public var noReset:Bool = false;
	public var badShitBreakCombo:Bool = false; // When true, Bad and Shit will break the combo
	public var systemScoreMultiplier:String = 'Psych'; // 'Psych', 'Codename'
	public var usePeakRating:Bool = false;
	public var overAccuracy:Bool = false;
	public var peakWindow:Float = 20.0;
	public var sickWindow:Float = 45.0;
	public var goodWindow:Float = 90.0;
	public var badWindow:Float = 135.0;
	public var safeFrames:Float = 10.0;
	public var guitarHeroSustains:Bool = true;
	public var gameplaySettings:Map<String, Dynamic> = [
		'scrollspeed' => 1.0,
		'scrolltype' => 'multiplicative',
		// anyone reading this, amod is multiplicative speed mod, cmod is constant speed mod, and xmod is bpm based speed mod.
		// an amod example would be chartSpeed * multiplier
		// cmod would just be constantSpeed = chartSpeed
		// and xmod basically works by basing the speed on the bpm.
		// iirc (beatsPerSecond * (conductorToNoteDifference / 1000)) * noteSize (110 or something like that depending on it, prolly just use note.height)
		// bps is calculated by bpm / 60
		// oh yeah and you'd have to actually convert the difference to seconds which I already do, because this is based on beats and stuff. but it should work
		// just fine. but I wont implement it because I don't know how you handle sustains and other stuff like that.
		// oh yeah when you calculate the bps divide it by the songSpeed or rate because it wont scroll correctly when speeds exist.
		// -kade
		'songspeed' => 1.0,
		'preservepitch' => false,
		'healthgain' => 1.0,
		'healthloss' => 1.0,
		'instakill' => false,
		'practice' => false,
		'botplay' => false,
		'botplayType' => 'Normal',
		'botplayCPUProfile' => 'Skilled',
		'opponentdrain' => false, // JS Engine-style: opponent note hits drain player health
		'perfect' => false, // Perfect Mode - insta-kill on any judgement below Sick
		'nodroppenalty' => false // Hold drops don't cause misses
	];

	// Graphics / HUD
	public var flashing:Bool = true;
	public var antialiasing:Bool = true;
	public var lowQuality:Bool = false;
	public var shaders:Bool = true;
	public var cacheOnGPU:Bool = true; // Hardware acceleration / GPU texture caching
	public var camZooms:Bool = true;
	public var cameraGameZoom:Float = 1;
	public var cameraHudZoom:Float = 1;
	public var cameraOtherZoom:Float = 1;
	public var cameraOtherBumps:Bool = false;
	public var hideHud:Bool = false;
	public var healthBarAlpha:Float = 1;
	public var smoothHealthBar:Bool = true;
	public var smoothHealthBug:Bool = false;
	public var timeBarType:String = 'Time Left';
	public var shadedTimeBar:Bool = false;
	public var scoreZoom:Bool = true;
	public var timeBump:Bool = false;
	public var psychScoreText:Bool = true;
	public var abbreviateScore:Bool = true;
	public var hideSustainSplash:Bool = false;
	public var showKeyViewer:Bool = false;
	public var showJudgementCounter:Bool = false;
	public var iconBounceType:String = 'Default';
	public var showRating:Bool = true;
	public var showCombo:Bool = false;
	public var showComboNum:Bool = true;
	public var showTimingTags:Bool = false;
	public var showMinusDotKM:Bool = false;
	public var showHitMs:Bool = false;
	// The pooled hit-visual path is an Android performance fallback. Desktop
	// keeps the normal renderer so modcharts and desktop visuals stay faithful.
	public var runOnLightVisual:Bool = #if android true #else false #end;
	public var comboInGame:Bool = false;
	public var nfRatingStyle:Bool = false;
	public var endCountdown:Bool = false; // Enables/disables the end countdown
	public var endCountSecs:Int = 10; // End countdown seconds (10-30)

	// Notes / modchart visuals
	public var noteSkin:String = 'Default';
	public var splashSkin:String = 'Psych';
	public var splashAlpha:Float = 0.6;
	public var noteRGB:Bool = true;
	public var colorblindMode:String = 'None';
	public var camera3dEnabled:Bool = true; // Enables 3D camera transformations
	public var zScale:Float = 1.0; // Z-axis depth scale (0.1-5.0)
	public var arrowPaths:Bool = false; // Renders arrow trajectory lines (performance intensive)
	public var styledPaths:Bool = false; // Applies colors/transparency to arrow paths
	public var pathBounds:Int = 300; // Pixels beyond screen to render paths (0-1000)
	public var optimizeHolds:Bool = false; // Optimizes hold rendering (not recommended for complex modcharts)
	public var holdsBehindStrum:Bool = false; // Renders sustains behind strum line
	public var holdEndScale:Float = 1.0; // Scale multiplier for hold note endings (0.1-3.0)
	public var pixelHoldWidthLegacy:Bool = false;
	public var holdCache:Bool = true; // Hold graphics cache for performance
	public var holdAlphaSteps:Int = 20; // Pre-calculated alpha variants (10-30)
	public var colMods:Bool = true; // Enables per-lane modifier calculations
	public var zoroModifierVersion:String = 'Original';
	public var zoroOptimizeHolds:Bool = false;
	public var modchartRenderer:String = 'Theo'; // Auto, Theo or Zoro
	public var modchartDebug:Bool = false; // Shows modchart renderer stats.

	// Note colors / offsets
	public var noteOffset:Int = 0;
	public var arrowRGB:Array<Array<FlxColor>> = [
		[0xFFC24B99, 0xFFFFFFFF, 0xFF3C1F56],
		[0xFF00FFFF, 0xFFFFFFFF, 0xFF1542B7],
		[0xFF12FA05, 0xFFFFFFFF, 0xFF0A4447],
		[0xFFF9393F, 0xFFFFFFFF, 0xFF651038]
	];
	public var arrowRGBPixel:Array<Array<FlxColor>> = [
		[0xFFE276FF, 0xFFFFF9FF, 0xFF60008D],
		[0xFF3DCAFF, 0xFFF4FFFF, 0xFF003060],
		[0xFF71E300, 0xFFF6FFE6, 0xFF003100],
		[0xFFFF884E, 0xFFFFFAF5, 0xFF6C0000]
	];
	public var arrowHSV:Array<Array<Float>> = [[0, 0, 0], [0, 0, 0], [0, 0, 0], [0, 0, 0]];
	public var comboOffset:Array<Int> = [0, 0, 0, 0];
	public var comboLabelOffset:Array<Int> = [0, 0];
	public var hitMsOffset:Array<Int> = [0, 0];
	public var keyViewerOffset:Array<Int> = [0, 0]; // X, Y offset for key viewer
	public var keyViewerColor:String = 'Gray'; // Color name for key viewer
	public var ratingOffset:Int = 0;

	// Menus / audio / misc
	public var audioBufferFrames:Int = 0;
	public var showWatermark:Bool = true;
	public var titleIntroVideo:Bool = true;
	public var autoPause:Bool = true;
	public var pauseOnLongStall:Bool = true;
	public var difficultySource:String = 'Charts';
	#if (cpp && windows)
	public var instantWindowClose:Bool = true;
	#end
	public var menuAccentColor:String = 'Purple';
	public var menuAccentColorCustom:Int = 0xFF6F52D8;
	public var menuDarkTheme:Bool = false;
	public var menuThemeMode:String = 'Light';
	public var pauseMusic:String = 'Tea Time';
	public var checkForUpdates:Bool = true;
	public var comboStacking:Bool = true;
	public var discordRPC:Bool = true;
	public var discordRPCMode:String = 'Normal'; // Normal, Game Only, Disabled
	public var language:String = 'en-US';
	public var dynamicCombo:Bool = false;
	public var resultsStateAtEnd:Bool = true;
	public var vanillaTransition:Bool = false; // Use vanilla Psych Engine transition instead of custom
	public var stickerTransition:Bool = true; // Show sticker transition when exit
	public var pauseCountdown:Bool = false; // Enable countdown when resuming from pause
	public var heyIntro:Bool = false; // Boyfriend and Girlfriend do Hey! animation on countdown Go!
	public var breakTimer:Bool = false; // Show timer when next notes are approaching
	public var usePsychFreeplay:Bool = true; // Legacy compatibility mirror for freeplayMenuStyle
	public var mainMenuStyle:String = 'Normal'; // Normal, Plus
	public var freeplayMenuStyle:String = 'Normal'; // Normal, Plus
	public var optionsMenuStyle:String = 'Psych';
	public var cneStyleDragCharacter:Bool = false;
	public var canDragCameraStage:Bool = true;

	// Mod compatibility / security
	public var scriptWarns:Bool = true; // Show warnings for deprecated Lua/HScript compatibility APIs
	public var legacyLuaUnsupportedReturn:Bool = true;
	public var modSecure:Bool = false; // Opt-in scan for mod Lua/HScript sensitive APIs
	public var modSecurityChecks:Map<String, Bool> = new Map();
}

class ClientPrefs
{
	public static var data:SaveVariables = {};
	public static var defaultData:SaveVariables = {};
	public static var globalAntialiasing(get, set):Bool;
	public static inline var FRAMERATE_MAX:Int = 240;
	public static inline var FRAMERATE_UNCAPPED:Int = 1000;
	public static inline var MAX_INSTANCE_SLOTS_MIN:Int = 1;
	public static inline var MAX_INSTANCE_SLOTS_MAX:Int = 8;
	public static final FRAMERATE_MODES:Array<String> = ['Psych', 'Fixed', 'Interpolated'];
	static final LEGACY_PREF_NAMES:Array<Array<String>> = [
		['versionTextOnGameplay', 'showVersionText'],
		['showEarlyLateSprites', 'showTimingTags'],
		['showEndCountdown', 'endCountdown'],
		['endCountdownSeconds', 'endCountSecs'],
		['renderArrowPaths', 'arrowPaths'],
		['styledArrowPaths', 'styledPaths'],
		['arrowPathBoundary', 'pathBounds'],
		['holdCacheEnabled', 'holdCache'],
		['holdAlphaDivisions', 'holdAlphaSteps'],
		['columnSpecificModifiers', 'colMods'],
		['scriptDeprecationWarnings', 'scriptWarns'],
		['modSecurityEnabled', 'modSecure'],
		['usePsychScoreText', 'psychScoreText'],
		['dynamicComboDigits', 'dynamicCombo']
	];

	// Every key has two binds, add your key bind down here and then add your control on options/ControlsSubState.hx and Controls.hx
	public static var keyBinds:Map<String, Array<FlxKey>> = [
		// Key Bind, Name for ControlsSubState
		'note_up' => [W, UP],
		'note_left' => [A, LEFT],
		'note_down' => [S, DOWN],
		'note_right' => [D, RIGHT],
		'ui_up' => [W, UP],
		'ui_left' => [A, LEFT],
		'ui_down' => [S, DOWN],
		'ui_right' => [D, RIGHT],
		'accept' => [SPACE, ENTER],
		'back' => [BACKSPACE, ESCAPE],
		'pause' => [ENTER, ESCAPE],
		'reset' => [R],
		'volume_mute' => [ZERO],
		'volume_up' => [NUMPADPLUS, PLUS],
		'volume_down' => [NUMPADMINUS, MINUS],
		'debug_1' => [SEVEN],
		'debug_2' => [EIGHT],
		'debug_3' => [SIX],
		'fps_counter' => [F2],
		'trace_display' => [F4],
		'screenshot' => [F6],
		'fullscreen' => [F11]
	];
	public static var gamepadBinds:Map<String, Array<FlxGamepadInputID>> = [
		'note_up' => [DPAD_UP, Y],
		'note_left' => [DPAD_LEFT, X],
		'note_down' => [DPAD_DOWN, A],
		'note_right' => [DPAD_RIGHT, B],
		'ui_up' => [DPAD_UP, LEFT_STICK_DIGITAL_UP],
		'ui_left' => [DPAD_LEFT, LEFT_STICK_DIGITAL_LEFT],
		'ui_down' => [DPAD_DOWN, LEFT_STICK_DIGITAL_DOWN],
		'ui_right' => [DPAD_RIGHT, LEFT_STICK_DIGITAL_RIGHT],
		'accept' => [A, START],
		'back' => [B],
		'pause' => [START],
		'reset' => [BACK]
	];
	public static var mobileBinds:Map<String, Array<MobileInputID>> = [
		'note_up' => [NOTE_UP],
		'note_left' => [NOTE_LEFT],
		'note_down' => [NOTE_DOWN],
		'note_right' => [NOTE_RIGHT],
		'ui_up' => [UP],
		'ui_left' => [LEFT],
		'ui_down' => [DOWN],
		'ui_right' => [RIGHT],
		'accept' => [A],
		'back' => [B],
		'pause' => [#if android NONE #else P #end],
		'reset' => [NONE]
	];
	public static var defaultKeys:Map<String, Array<FlxKey>> = null;
	public static var defaultButtons:Map<String, Array<FlxGamepadInputID>> = null;
	public static var defaultMobileBinds:Map<String, Array<MobileInputID>> = null;
	static var controlsSaveCache:FlxSave = null;

	static function get_globalAntialiasing():Bool
	{
		return data.antialiasing;
	}

	static function set_globalAntialiasing(value:Bool):Bool
	{
		data.antialiasing = value;
		return value;
	}

	static function getControlsSave():FlxSave
	{
		if (controlsSaveCache == null)
		{
			controlsSaveCache = new FlxSave();
			controlsSaveCache.bind('controls_v3', CoolUtil.getSavePath());
		}
		return controlsSaveCache;
	}

	public static function resetKeys(controller:Null<Bool> = null) // Null = both, False = Keyboard, True = Controller
	{
		if (controller != true)
			for (key in keyBinds.keys())
				if (defaultKeys.exists(key))
					keyBinds.set(key, defaultKeys.get(key).copy());

		if (controller != false)
			for (button in gamepadBinds.keys())
				if (defaultButtons.exists(button))
					gamepadBinds.set(button, defaultButtons.get(button).copy());
	}

	public static function clearInvalidKeys(key:String)
	{
		var keyBind:Array<FlxKey> = keyBinds.get(key);
		var gamepadBind:Array<FlxGamepadInputID> = gamepadBinds.get(key);
		var mobileBind:Array<MobileInputID> = mobileBinds.get(key);
		while (keyBind != null && keyBind.contains(NONE))
			keyBind.remove(NONE);
		while (gamepadBind != null && gamepadBind.contains(NONE))
			gamepadBind.remove(NONE);
		while (mobileBind != null && mobileBind.contains(NONE))
			mobileBind.remove(NONE);
	}

	public static function loadDefaultKeys()
	{
		defaultKeys = keyBinds.copy();
		defaultButtons = gamepadBinds.copy();
		defaultMobileBinds = mobileBinds.copy();
	}

	#if android
	public static function loadStorageTypeEarly():Void
	{
		var save:FlxSave = new FlxSave();
		save.bind('funkin', CoolUtil.getSavePath());
		if (save != null && save.data != null && Reflect.hasField(save.data, 'storageType'))
		{
			var storedType = Reflect.field(save.data, 'storageType');
			if (storedType != null)
			{
				data.storageType = switch (storedType)
				{
					case 'EXTERNAL': 'EXTERNAL';
					case 'INTERNAL', 'EXTERNAL_DATA': 'INTERNAL';
					default: 'INTERNAL';
				};
			}
		}
	}
	#end

	#if windows
	public static function loadMaxInstanceSlotsEarly():Int
	{
		var slots:Int = data.maxInstanceSlots;

		try
		{
			var save:FlxSave = new FlxSave();
			save.bind('funkin', CoolUtil.getSavePath());
			if (save != null && save.data != null && Reflect.hasField(save.data, 'maxInstanceSlots'))
				slots = normalizeMaxInstanceSlots(Reflect.field(save.data, 'maxInstanceSlots'));
		}
		catch (_:Dynamic) {}

		data.maxInstanceSlots = slots;
		return slots;
	}

	public static function normalizeMaxInstanceSlots(value:Dynamic):Int
	{
		var slots:Int = data.maxInstanceSlots;
		try
			slots = Std.int(value)
		catch (_:Dynamic) {}

		if (slots < MAX_INSTANCE_SLOTS_MIN)
			slots = MAX_INSTANCE_SLOTS_MIN;
		else if (slots > MAX_INSTANCE_SLOTS_MAX)
			slots = MAX_INSTANCE_SLOTS_MAX;

		return slots;
	}
	#end

	static function normalizeCameraZooms():Void
	{
		data.cameraGameZoom = normalizeCameraZoom(data.cameraGameZoom);
		data.cameraHudZoom = normalizeCameraZoom(data.cameraHudZoom);
		data.cameraOtherZoom = normalizeCameraZoom(data.cameraOtherZoom);
	}

	static function normalizeCameraZoom(value:Float):Float
		return Math.isFinite(value) ? Math.max(0.8, Math.min(1.2, value)) : 1;

	public static function saveSettings()
	{
		normalizeCameraZooms();
		#if (desktop || android)
		data.audioBufferFrames = ALSoftConfig.normalizeBufferFrames(data.audioBufferFrames);
		ALSoftConfig.saveBufferFrames(data.audioBufferFrames);
		#end
		if (data.nfRatingStyle)
			data.comboStacking = false;
		syncThemeModeFlags();
		normalizeMenuStyles();
		normalizeFPSCounterPrefs();
		#if windows
		data.maxInstanceSlots = normalizeMaxInstanceSlots(data.maxInstanceSlots);
		#end

		for (key in Reflect.fields(data))
			Reflect.setField(FlxG.save.data, key, Reflect.field(data, key));

		#if ACHIEVEMENTS_ALLOWED Achievements.save(); #end
		FlxG.save.flush();
		#if android
		StorageUtil.saveStorageTypePreference(data.storageType);
		PsychJNI.setLauncherPrefs(data.showAndroidLauncher, data.androidLauncherAutoStart);
		#end

		// Placing this in a separate save so that it can be manually deleted without removing your Score and stuff
		var save = getControlsSave();
		save.data.keyboard = keyBinds;
		save.data.gamepad = gamepadBinds;
		save.data.mobile = mobileBinds;
		save.flush();
		FlxG.log.add("Settings saved!");
	}

	public static function loadPrefs()
	{
		#if ACHIEVEMENTS_ALLOWED Achievements.load(); #end

		migrateLegacyPrefNames();
		for (key in Reflect.fields(data))
			if (key != 'gameplaySettings' && Reflect.hasField(FlxG.save.data, key))
				Reflect.setField(data, key, Reflect.field(FlxG.save.data, key));
		#if mobile
		lime.system.System.allowScreenTimeout = data.screensaver;
		#end
		normalizeCameraZooms();
		#if (desktop || android)
		data.audioBufferFrames = ALSoftConfig.normalizeBufferFrames(data.audioBufferFrames);
		#end
		if (!Reflect.hasField(FlxG.save.data, 'comboLabelOffset') && data.comboOffset != null && data.comboOffset.length >= 4)
			data.comboLabelOffset = [data.comboOffset[2], data.comboOffset[3]];
		if (data.comboLabelOffset == null || data.comboLabelOffset.length < 2)
			data.comboLabelOffset = [0, 0];
		if (!Reflect.hasField(FlxG.save.data, 'discordRPCMode'))
			data.discordRPCMode = data.discordRPC ? 'Normal' : 'Disabled';
		if (!['Normal', 'Game Only', 'Disabled'].contains(data.discordRPCMode))
			data.discordRPCMode = 'Normal';
		data.discordRPC = data.discordRPCMode != 'Disabled';

		#if android
		try
		{
			var launcherPrefs:String = PsychJNI.getLauncherPrefs();
			var values:Array<String> = launcherPrefs != null ? launcherPrefs.split('|') : [];
			if (values.length == 2)
			{
				data.showAndroidLauncher = values[0] == '1';
				data.androidLauncherAutoStart = values[1] == '1';
			}
		}
		catch (_:Dynamic) {}
		#end

		#if !android
		// Ignore an old/mobile save value when opening the desktop build.
		data.runOnLightVisual = false;
		#end
		if (data.nfRatingStyle)
			data.comboStacking = false;

		if (!Reflect.hasField(FlxG.save.data, 'hardwareAccelerationDefaulted'))
		{
			data.cacheOnGPU = true;
			Reflect.setField(FlxG.save.data, 'cacheOnGPU', true);
			Reflect.setField(FlxG.save.data, 'hardwareAccelerationDefaulted', true);
			FlxG.save.flush();
		}

		// Sustain splashes used to ship disabled while their renderer/atlas support was incomplete.
		// Enable the finished implementation once; the option remains user-controllable afterwards.
		if (!Reflect.hasField(FlxG.save.data, 'sustainSplashDefaulted'))
		{
			data.hideSustainSplash = false;
			Reflect.setField(FlxG.save.data, 'hideSustainSplash', false);
			Reflect.setField(FlxG.save.data, 'sustainSplashDefaulted', true);
			FlxG.save.flush();
		}

		#if mobile
		// The buttons previously shipped hidden by default, which left trace and
		// scripted-state recovery inaccessible on touch-only devices. Enable them
		// once; the mobile option remains user-controllable afterwards.
		if (!Reflect.hasField(FlxG.save.data, 'mobileDebugButtonsDefaulted'))
		{
			data.showMobileDebugButtons = true;
			Reflect.setField(FlxG.save.data, 'showMobileDebugButtons', true);
			Reflect.setField(FlxG.save.data, 'mobileDebugButtonsDefaulted', true);
			FlxG.save.flush();
		}
		#end

		if (!Reflect.hasField(FlxG.save.data, 'fpsCounterMode'))
		{
			if (Reflect.hasField(FlxG.save.data, 'showFPS') && Reflect.field(FlxG.save.data, 'showFPS') == false)
				data.fpsCounterMode = 'Hidden';
			else if (Reflect.hasField(FlxG.save.data, 'fpsDebugLevel'))
				data.fpsCounterMode = fpsModeFromLegacy(Std.int(Reflect.field(FlxG.save.data, 'fpsDebugLevel')));
		}
		normalizeFPSCounterPrefs();
		#if windows
		data.maxInstanceSlots = normalizeMaxInstanceSlots(data.maxInstanceSlots);
		#end

		var storedFramerateMode:Dynamic = Reflect.field(FlxG.save.data, 'framerateMode');
		if (storedFramerateMode == null)
			data.framerateMode = Reflect.hasField(FlxG.save.data,
				'fpsRework') ? ((Reflect.field(FlxG.save.data, 'fpsRework') == false) ? 'Psych' : 'Interpolated') : defaultData.framerateMode;
		else
			data.framerateMode = Std.string(storedFramerateMode);
		data.framerateMode = normalizeFramerateMode(data.framerateMode);
		syncLegacyFpsReworkFlag();
		if (!Reflect.hasField(FlxG.save.data, 'menuThemeMode'))
			data.menuThemeMode = data.menuDarkTheme ? 'Dark' : 'Light';
		syncThemeModeFlags();
		if (!Reflect.hasField(FlxG.save.data, 'freeplayMenuStyle'))
			data.freeplayMenuStyle = data.usePsychFreeplay ? 'Normal' : 'Plus';
		normalizeMenuStyles();

		if (Main.fpsVar != null)
			Main.fpsVar.applyPrefs();

		#if (!html5 && !switch)
		FlxG.autoPause = ClientPrefs.data.autoPause;

		if (FlxG.save.data.framerate == null)
		{
			final refreshRate:Int = FlxG.stage.application.window.displayMode.refreshRate;
			data.framerate = Std.int(FlxMath.bound(refreshRate, #if mobile 30 #else 60 #end, 240));
		}
		#end

		applyFramePacing();

		#if (!html5 && !switch)
		try
		{
			if (FlxG.stage != null && FlxG.stage.application != null && FlxG.stage.application.window != null)
				Reflect.setProperty(FlxG.stage.application.window, 'vsync', getEffectiveVSync());
		}
		catch (e:Dynamic)
		{
			// Some targets may not expose window vsync.
		}
		#end

		if (FlxG.save.data.gameplaySettings != null)
		{
			var savedMap:Map<String, Dynamic> = FlxG.save.data.gameplaySettings;
			for (name => value in savedMap)
				data.gameplaySettings.set(name, value);
		}

		// flixel automatically saves your volume!
		if (FlxG.save.data.volume != null)
			FlxG.sound.volume = FlxG.save.data.volume;
		if (FlxG.save.data.mute != null)
			FlxG.sound.muted = FlxG.save.data.mute;

		#if DISCORD_ALLOWED DiscordClient.check(); #end

		// controls on a separate save file
		var save:FlxSave = new FlxSave();
		save.bind('controls_v3', CoolUtil.getSavePath());
		if (save != null)
		{
			if (save.data.keyboard != null)
			{
				var loadedControls:Map<String, Array<FlxKey>> = save.data.keyboard;
				for (control => keys in loadedControls)
					if (keyBinds.exists(control))
					{
						if (control == 'screenshot' && keys != null && keys[0] == F5 && (keys.length == 1 || (keys.length == 2 && keys[1] == NONE)))
							keyBinds.set(control, [F6]);
						else
							keyBinds.set(control, keys);
					}
			}
			if (save.data.gamepad != null)
			{
				var loadedControls:Map<String, Array<FlxGamepadInputID>> = save.data.gamepad;
				for (control => keys in loadedControls)
					if (gamepadBinds.exists(control))
						gamepadBinds.set(control, keys);
			}
			if (save.data.mobile != null)
			{
				var loadedControls:Map<String, Array<MobileInputID>> = save.data.mobile;
				for (control => keys in loadedControls)
					if (mobileBinds.exists(control))
						mobileBinds.set(control, keys);
			}
			reloadVolumeKeys();
		}
	}

	static function migrateLegacyPrefNames():Void
	{
		for (names in LEGACY_PREF_NAMES)
		{
			var oldName:String = names[0];
			var newName:String = names[1];
			if (Reflect.hasField(FlxG.save.data, oldName) && !Reflect.hasField(FlxG.save.data, newName))
				Reflect.setField(FlxG.save.data, newName, Reflect.field(FlxG.save.data, oldName));
		}
	}

	public static function applyFramePacing():Void
	{
		data.framerateMode = normalizeFramerateMode(data.framerateMode);
		syncLegacyFpsReworkFlag();

		var safeFramerate:Int = Std.int(Math.max(30, data.framerate));
		var drawFramerate:Int = safeFramerate;

		if (data.uncapFramerate)
		{
			// Uncap should unlock rendering without slowing gameplay when the OS/compositor
			// cannot actually deliver the requested draw rate. Fixed timestep + draw > update
			// makes Flixel clamp accumulated time and the whole game can run in slow motion.
			FlxG.fixedTimestep = false;
			FlxG.updateFramerate = FRAMERATE_UNCAPPED;
			FlxG.drawFramerate = FRAMERATE_UNCAPPED;
			FlxG.maxElapsed = 0.1;
		}
		else switch (data.framerateMode)
		{
			case 'Psych':
				FlxG.fixedTimestep = false;
				FlxG.updateFramerate = safeFramerate;
				FlxG.drawFramerate = safeFramerate;
				FlxG.maxElapsed = 0.1;

			case 'Fixed':
				FlxG.fixedTimestep = true;
				FlxG.updateFramerate = safeFramerate;
				FlxG.drawFramerate = safeFramerate;
				FlxG.maxElapsed = 1 / safeFramerate;

			default:
				drawFramerate = getInterpolatedDrawFramerate(safeFramerate);
				FlxG.fixedTimestep = true;
				FlxG.updateFramerate = safeFramerate;
				FlxG.drawFramerate = drawFramerate;
				FlxG.maxElapsed = 1 / safeFramerate;
		}

		drawFramerate = FlxG.drawFramerate;

		#if (!html5 && !switch)
		try
		{
			if (FlxG.stage != null)
			{
				FlxG.stage.frameRate = drawFramerate;
				if (FlxG.stage.window != null)
				{
					FlxG.stage.window.frameRate = drawFramerate;
					if (Reflect.hasField(FlxG.stage.window, 'vsync'))
						Reflect.setProperty(FlxG.stage.window, 'vsync', getEffectiveVSync());
				}
			}
		}
		catch (e:Dynamic)
		{
			// Ignore targets that do not expose window frame rate at runtime.
		}
		#end
	}

	public static function normalizeFPSCounterPrefs():Void
	{
		final modes:Array<String> = [
			'Hidden',
			'Visible No Background',
			'Visible with Background',
			'Basic Debug',
			'Extended Debug'
		];
		if (data.fpsCounterMode == null || !modes.contains(data.fpsCounterMode))
			data.fpsCounterMode = #if mobile 'Visible No Background' #else 'Visible with Background' #end;

		data.fpsDebugLevel = switch (data.fpsCounterMode)
		{
			case 'Hidden': 0;
			case 'Visible No Background': 1;
			case 'Visible with Background': 2;
			case 'Basic Debug': 3;
			case 'Extended Debug': 4;
			default: 2;
		}
		data.showFPS = data.fpsCounterMode != 'Hidden';
	}

	static function fpsModeFromLegacy(level:Int):String
	{
		return switch (level)
		{
			case 0: 'Visible No Background';
			case 1: 'Visible with Background';
			case 2: 'Basic Debug';
			case 3: 'Extended Debug';
			default: #if mobile 'Hidden' #else 'Visible with Background' #end;
		}
	}

	public static function getTargetWindowFramerate():Int
	{
		if (data.uncapFramerate)
			return FRAMERATE_UNCAPPED;

		var safeFramerate:Int = Std.int(Math.max(30, data.framerate));
		return switch (normalizeFramerateMode(data.framerateMode))
		{
			case 'Interpolated':
				getInterpolatedDrawFramerate(safeFramerate);
			default:
				safeFramerate;
		};
	}

	public static inline function getEffectiveVSync():Bool
		return data.vsync && !data.uncapFramerate;

	static function normalizeFramerateMode(mode:String):String
	{
		if (mode == null)
			return 'Psych';

		for (allowedMode in FRAMERATE_MODES)
			if (allowedMode == mode)
				return allowedMode;

		return switch (mode.toLowerCase())
		{
			case 'psych': 'Psych';
			case 'fixed': 'Fixed';
			case 'interpolated': 'Interpolated';
			default: 'Psych';
		};
	}

	static function syncLegacyFpsReworkFlag():Void
	{
		data.fpsRework = normalizeFramerateMode(data.framerateMode) != 'Psych';
	}

	public static function syncThemeModeFlags():Void
	{
		var themeMode:String = data.menuThemeMode;
		if (themeMode == null || themeMode.length == 0)
			themeMode = data.menuDarkTheme ? 'Dark' : 'Light';

		data.menuThemeMode = switch (themeMode.toLowerCase())
		{
			case 'dark': 'Dark';
			default: 'Light';
		};
		data.menuDarkTheme = data.menuThemeMode == 'Dark';
		data.menuAccentColorCustom = 0xFF000000 | (data.menuAccentColorCustom & 0x00FFFFFF);
	}

	public static function normalizeMenuStyles():Void
	{
		data.mainMenuStyle = normalizeMenuStyle(data.mainMenuStyle);
		data.freeplayMenuStyle = normalizeMenuStyle(data.freeplayMenuStyle);
		data.usePsychFreeplay = data.freeplayMenuStyle != 'Plus';
	}

	static function normalizeMenuStyle(style:String):String
	{
		return style != null && style.toLowerCase() == 'plus' ? 'Plus' : 'Normal';
	}

	static function getInterpolatedDrawFramerate(safeFramerate:Int):Int
	{
		#if mobile
		return safeFramerate;
		#end

		#if (!html5 && !switch)
		try
		{
			if (FlxG.stage != null && FlxG.stage.application != null && FlxG.stage.application.window != null)
			{
				var refreshRate:Int = FlxG.stage.application.window.displayMode.refreshRate;
				if (refreshRate > 0)
					return Std.int(FlxMath.bound(refreshRate, safeFramerate, Std.int(Math.min(240, safeFramerate * 2))));
			}
		}
		catch (e:Dynamic)
		{
			// Fallback to the gameplay framerate when refresh rate is unavailable.
		}
		#end

		return safeFramerate;
	}

	inline public static function getGameplaySetting(name:String, defaultValue:Dynamic = null, ?customDefaultValue:Bool = false):Dynamic
	{
		if (!customDefaultValue)
			defaultValue = defaultData.gameplaySettings.get(name);
		return /*PlayState.isStoryMode ? defaultValue : */ (data.gameplaySettings.exists(name) ? data.gameplaySettings.get(name) : defaultValue);
	}

	public static function reloadVolumeKeys()
	{
		TitleState.muteKeys = keyBinds.get('volume_mute').copy();
		TitleState.volumeDownKeys = keyBinds.get('volume_down').copy();
		TitleState.volumeUpKeys = keyBinds.get('volume_up').copy();
		toggleVolumeKeys(true);
	}

	public static function toggleVolumeKeys(?turnOn:Bool = true)
	{
		final emptyArray = [];
		FlxG.sound.muteKeys = (!Controls.instance.mobileC && turnOn) ? TitleState.muteKeys : emptyArray;
		FlxG.sound.volumeDownKeys = (!Controls.instance.mobileC && turnOn) ? TitleState.volumeDownKeys : emptyArray;
		FlxG.sound.volumeUpKeys = (!Controls.instance.mobileC && turnOn) ? TitleState.volumeUpKeys : emptyArray;
	}
}

