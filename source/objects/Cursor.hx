package objects;

import backend.AssetLoader;
import backend.Mods;
import backend.Paths;
import openfl.display.BitmapData;
import openfl.utils.AssetType;

/**
 * Global cursor system shared by Plus/Psych and the VSlice runtime.
 * Based on the official Funkin' cursor set, using assets/images/cursor.
 */
class Cursor
{
	public static var cursorMode(default, set):Null<CursorMode> = null;
	static var customCursorCache:Map<String, BitmapData> = new Map();
	static var customCursorParams:Null<CursorParams> = null;
	static var customCursorBitmap:Null<BitmapData> = null;
	static var requestedMode:Null<CursorMode> = null;
	static var appliedMode:Null<CursorMode> = null;
	static var appliedCustomCursor:Bool = false;
	static var frameDepth:Int = 0;
	static var modContextInitialized:Bool = false;
	#if MODS_ALLOWED
	static var lastCurrentMod:String;
	static var lastLaunchedMod:String;
	static var lastGlobalMods:Array<String> = [];
	#end

	public static inline function show():Void
	{
		FlxG.mouse.visible = true;
		Cursor.cursorMode = Default;
	}

	public static inline function hide():Void
	{
		FlxG.mouse.visible = false;
		Cursor.cursorMode = null;
	}

	public static inline function toggle():Void
	{
		if (FlxG.mouse.visible)
			hide();
		else
			show();
	}

	public static final CURSOR_DEFAULT_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-default"),
		scale: 1.0,
		offsetX: 0,
		offsetY: 0,
	};
	static var assetCursorDefault:Null<BitmapData> = null;

	public static final CURSOR_CROSS_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-cross"),
		scale: 1.0,
		offsetX: 0,
		offsetY: 0,
	};
	static var assetCursorCross:Null<BitmapData> = null;

	public static final CURSOR_ERASER_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-eraser"),
		scale: 1.0,
		offsetX: 0,
		offsetY: 0,
	};
	static var assetCursorEraser:Null<BitmapData> = null;

	public static final CURSOR_POINTER_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-pointer"),
		scale: 1.0,
		offsetX: -8,
		offsetY: 0,
	};
	static var assetCursorPointer:Null<BitmapData> = null;

	public static final CURSOR_GRABBING_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-grabbing"),
		scale: 1.0,
		offsetX: -8,
		offsetY: 0,
	};
	static var assetCursorGrabbing:Null<BitmapData> = null;

	public static final CURSOR_HOURGLASS_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-hourglass"),
		scale: 1.0,
		offsetX: 0,
		offsetY: 0,
	};
	static var assetCursorHourglass:Null<BitmapData> = null;

	public static final CURSOR_TEXT_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-text"),
		scale: 0.2,
		offsetX: 0,
		offsetY: 0,
	};
	static var assetCursorText:Null<BitmapData> = null;

	public static final CURSOR_TEXT_VERTICAL_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-text-vertical"),
		scale: 0.2,
		offsetX: 0,
		offsetY: 0,
	};
	static var assetCursorTextVertical:Null<BitmapData> = null;

	public static final CURSOR_ZOOM_IN_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-zoom-in"),
		scale: 1.0,
		offsetX: 0,
		offsetY: 0,
	};
	static var assetCursorZoomIn:Null<BitmapData> = null;

	public static final CURSOR_ZOOM_OUT_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-zoom-out"),
		scale: 1.0,
		offsetX: 0,
		offsetY: 0,
	};
	static var assetCursorZoomOut:Null<BitmapData> = null;

	public static final CURSOR_CROSSHAIR_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-crosshair"),
		scale: 1.0,
		offsetX: -16,
		offsetY: -16,
	};
	static var assetCursorCrosshair:Null<BitmapData> = null;

	public static final CURSOR_CELL_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-cell"),
		scale: 1.0,
		offsetX: -16,
		offsetY: -16,
	};
	static var assetCursorCell:Null<BitmapData> = null;

	public static final CURSOR_SCROLL_PARAMS:CursorParams = {
		graphic: cursorGraphic("cursor-scroll"),
		scale: 0.2,
		offsetX: -15,
		offsetY: -15,
	};
	static var assetCursorScroll:Null<BitmapData> = null;

	static function cursorGraphic(name:String):String
	{
		return 'assets/images/cursor/$name.png';
	}

	public static function setCustom(name:String, scale:Float = 1.0, offsetX:Int = 0, offsetY:Int = 0, ?mod:String):Bool
	{
		syncModContext();
		var graphic:String = resolveCustomCursor(name, mod);
		if (graphic == null)
		{
			trace('Failed to load custom cursor "$name": no matching asset');
			return false;
		}

		var bitmapData:BitmapData = customCursorCache.get(graphic);
		if (bitmapData == null)
		{
			bitmapData = AssetLoader.loadBitmap(graphic);
			if (bitmapData == null)
			{
				trace('Failed to load custom cursor "$name": $graphic');
				return false;
			}
			customCursorCache.set(graphic, bitmapData);
		}

		customCursorParams = {
			graphic: graphic,
			scale: scale,
			offsetX: offsetX,
			offsetY: offsetY
		};
		customCursorBitmap = bitmapData;
		if (FlxG.mouse.visible)
			applyGraphic(bitmapData, customCursorParams);
		appliedCustomCursor = FlxG.mouse.visible;
		appliedMode = null;
		return true;
	}

	public static function resetCustom():Void
	{
		customCursorParams = null;
		customCursorBitmap = null;
		cursorMode = Default;
	}

	static function resolveCustomCursor(name:String, ?mod:String):String
	{
		if (name == null || name.length < 1)
			return null;

		var key:String = name.split('\\').join('/');
		var candidates:Array<String> = [];
		var hasExtension:Bool = key.endsWith('.png');

		function add(path:String):Void
		{
			if (path != null && path.length > 0 && !candidates.contains(path))
				candidates.push(path);
		}

		if (key.indexOf('/') > -1 || key.indexOf(':') > -1)
		{
			add(key);
		}
		else
		{
			var file:String = hasExtension ? key : '$key.png';
			var modsToTry:Array<String> = [];
			function addMod(candidate:String):Void
			{
				if (candidate != null && candidate.length > 0 && !modsToTry.contains(candidate))
					modsToTry.push(candidate);
			}

			addMod(mod);
			#if MODS_ALLOWED
			addMod(Mods.launchedMod);
			addMod(Mods.currentModDirectory);
			for (global in Mods.getGlobalMods())
				addMod(global);
			#end

			addCursorFile(file, modsToTry, add);
			if (!key.startsWith('cursor-'))
				addCursorFile('cursor-' + file, modsToTry, add);
		}

		for (candidate in candidates)
			if (AssetLoader.exists(candidate, AssetType.IMAGE))
				return candidate;

		return null;
	}

	static function addCursorFile(file:String, modsToTry:Array<String>, add:String->Void):Void
	{
		for (folder in modsToTry)
		{
			#if MODS_ALLOWED
			add(Mods.resolveModPath(folder, 'images/cursor/' + file));
			#end
			add(Paths.mods(folder + '/images/cursor/' + file));
		}

		add(Paths.mods('images/cursor/' + file));
		add('assets/images/cursor/' + file);
	}

	static function set_cursorMode(value:Null<CursorMode>):Null<CursorMode>
	{
		syncModContext();
		var shouldReload:Bool = cursorMode != value || appliedMode != value || customCursorBitmap != null || appliedCustomCursor;
		customCursorParams = null;
		customCursorBitmap = null;
		cursorMode = value;
		if (!shouldReload)
			return cursorMode;

		if (value == null)
		{
			FlxG.mouse.unload();
			appliedMode = null;
			appliedCustomCursor = false;
		}
		else
		{
			loadCursorGraphicSync(value);
			appliedMode = value;
			appliedCustomCursor = false;
		}
		return cursorMode;
	}

	public static function requestMode(mode:CursorMode):Void
	{
		if (mode != null && FlxG.mouse.visible)
			requestedMode = mode;
	}

	public static function beginFrame():Void
	{
		if (frameDepth++ == 0)
			requestedMode = null;
	}

	public static function endFrame():Void
	{
		if (frameDepth <= 0)
			return;

		if (--frameDepth == 0)
			update();
	}

	public static function update():Void
	{
		syncModContext();
		if (!FlxG.mouse.visible)
		{
			if (appliedMode != null || appliedCustomCursor)
				FlxG.mouse.unload();
			appliedMode = null;
			appliedCustomCursor = false;
			requestedMode = null;
			return;
		}

		var mode:Null<CursorMode> = requestedMode;

		if (mode != null)
		{
			if (appliedCustomCursor || appliedMode != mode)
			{
				applyCursorParams(mode);
				appliedMode = mode;
				appliedCustomCursor = false;
			}
		}
		else if (customCursorBitmap != null && customCursorParams != null)
		{
			if (!appliedCustomCursor)
				applyGraphic(customCursorBitmap, customCursorParams);
			appliedMode = null;
			appliedCustomCursor = true;
		}
		else
		{
			var defaultMode:CursorMode = cursorMode == null ? Default : cursorMode;
			if (appliedCustomCursor || appliedMode != defaultMode)
			{
				applyCursorParams(defaultMode);
				appliedMode = defaultMode;
				appliedCustomCursor = false;
			}
		}

		requestedMode = null;
	}

	static function loadCursorGraphicSync(?value:CursorMode = null):Void
	{
		applyCursorParams(value);
	}

	static function syncModContext():Void
	{
		#if MODS_ALLOWED
		var globalMods = Mods.getGlobalMods();
		var changed = !modContextInitialized || lastCurrentMod != Mods.currentModDirectory || lastLaunchedMod != Mods.launchedMod
			|| lastGlobalMods.length != globalMods.length;
		if (!changed)
			for (i in 0...globalMods.length)
				if (lastGlobalMods[i] != globalMods[i]) { changed = true; break; }
		if (!changed) return;
		lastCurrentMod = Mods.currentModDirectory;
		lastLaunchedMod = Mods.launchedMod;
		lastGlobalMods = globalMods.copy();
		#else
		if (modContextInitialized) return;
		#end
		modContextInitialized = true;
		clearBuiltInCache();
		customCursorCache = new Map();
		customCursorParams = null;
		customCursorBitmap = null;
		appliedMode = null;
		appliedCustomCursor = false;
	}

	static function applyCursorParams(mode:Null<CursorMode>):Void
	{
		if (mode == null)
		{
			FlxG.mouse.unload();
			return;
		}

		var data = switch (mode)
		{
			case Default: {cache: assetCursorDefault, params: CURSOR_DEFAULT_PARAMS, set: (bmp) -> assetCursorDefault = bmp};
			case Cross: {cache: assetCursorCross, params: CURSOR_CROSS_PARAMS, set: (bmp) -> assetCursorCross = bmp};
			case Eraser: {cache: assetCursorEraser, params: CURSOR_ERASER_PARAMS, set: (bmp) -> assetCursorEraser = bmp};
			case Pointer: {cache: assetCursorPointer, params: CURSOR_POINTER_PARAMS, set: (bmp) -> assetCursorPointer = bmp};
			case Grabbing: {cache: assetCursorGrabbing, params: CURSOR_GRABBING_PARAMS, set: (bmp) -> assetCursorGrabbing = bmp};
			case Hourglass: {cache: assetCursorHourglass, params: CURSOR_HOURGLASS_PARAMS, set: (bmp) -> assetCursorHourglass = bmp};
			case Text: {cache: assetCursorText, params: CURSOR_TEXT_PARAMS, set: (bmp) -> assetCursorText = bmp};
			case TextVertical: {cache: assetCursorTextVertical, params: CURSOR_TEXT_VERTICAL_PARAMS, set: (bmp) -> assetCursorTextVertical = bmp};
			case ZoomIn: {cache: assetCursorZoomIn, params: CURSOR_ZOOM_IN_PARAMS, set: (bmp) -> assetCursorZoomIn = bmp};
			case ZoomOut: {cache: assetCursorZoomOut, params: CURSOR_ZOOM_OUT_PARAMS, set: (bmp) -> assetCursorZoomOut = bmp};
			case Crosshair: {cache: assetCursorCrosshair, params: CURSOR_CROSSHAIR_PARAMS, set: (bmp) -> assetCursorCrosshair = bmp};
			case Cell: {cache: assetCursorCell, params: CURSOR_CELL_PARAMS, set: (bmp) -> assetCursorCell = bmp};
			case Scroll: {cache: assetCursorScroll, params: CURSOR_SCROLL_PARAMS, set: (bmp) -> assetCursorScroll = bmp};
			default: null;
		}

		if (data == null)
		{
			FlxG.mouse.unload();
			return;
		}

		if (data.cache != null)
		{
			applyGraphic(data.cache, data.params);
			return;
		}

		var filename:String = data.params.graphic.substr(data.params.graphic.lastIndexOf('/') + 1);
		var graphic:String = resolveCustomCursor(filename);
		if (graphic == null)
		{
			onCursorError(mode, 'Missing asset: ${data.params.graphic}');
			FlxG.mouse.unload();
			return;
		}

		var bitmapData:BitmapData = AssetLoader.loadBitmap(graphic);
		if (bitmapData == null)
		{
			onCursorError(mode, 'Failed to load asset: $graphic');
			FlxG.mouse.unload();
			return;
		}

		data.set(bitmapData);
		applyGraphic(bitmapData, data.params);
	}

	static inline function applyGraphic(graphic:BitmapData, params:CursorParams):Void
	{
		FlxG.mouse.load(graphic, params.scale, params.offsetX, params.offsetY);
	}

	static function onCursorError(cursorMode:CursorMode, error:String):Void
	{
		trace("Failed to load cursor graphic for cursor mode " + cursorMode + ": " + error);
	}

	public static function clearCache():Void
	{
		clearBuiltInCache();
		customCursorCache = new Map();
		customCursorParams = null;
		customCursorBitmap = null;
		appliedMode = null;
		appliedCustomCursor = false;
		if (FlxG.mouse.visible)
			update();
	}

	static function clearBuiltInCache():Void
	{
		assetCursorDefault = null;
		assetCursorCross = null;
		assetCursorEraser = null;
		assetCursorPointer = null;
		assetCursorGrabbing = null;
		assetCursorHourglass = null;
		assetCursorText = null;
		assetCursorTextVertical = null;
		assetCursorZoomIn = null;
		assetCursorZoomOut = null;
		assetCursorCrosshair = null;
		assetCursorCell = null;
		assetCursorScroll = null;
	}
}

enum CursorMode
{
	Default;
	Cross;
	Eraser;
	Pointer;
	Grabbing;
	Hourglass;
	Text;
	TextVertical;
	ZoomIn;
	ZoomOut;
	Crosshair;
	Cell;
	Scroll;
}

typedef CursorParams =
{
	graphic:String,
	scale:Float,
	offsetX:Int,
	offsetY:Int,
}
