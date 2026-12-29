package objects;

import backend.animation.PsychAnimationController;
import backend.NoteTypesConfig;
import shaders.RGBPalette;
import shaders.RGBPalette.RGBShaderReference;
import shaders.ColorSwap;
import objects.StrumNote;
import flixel.math.FlxRect;
import flixel.math.FlxMath;

using StringTools;

typedef EventNote =
{
	strumTime:Float,
	event:String,
	value1:String,
	value2:String
}

typedef NoteSplashData =
{
	disabled:Bool,
	texture:String,
	useGlobalShader:Bool, // breaks r/g/b but makes it copy default colors for your custom note
	useRGBShader:Bool,
	antialiasing:Bool,
	r:FlxColor,
	g:FlxColor,
	b:FlxColor,
	a:Float
}

/**
 * The note object used as a data structure to spawn and manage notes during gameplay.
 *
 * If you want to make a custom note type, you should search for: "function set_noteType"
**/
class Note extends FlxSprite
{
	#if MODCHART_ALLOWED
	public var z:Float = 0;
	public var mesh:modchart.zoros.SustainStrip;
	public var skew(get, never):FlxPoint;
	var zoroSkew:FlxPoint;
	inline function get_skew():FlxPoint return zoroSkew != null ? zoroSkew : (zoroSkew = FlxPoint.get());
    override public function isSimpleRender(?camera:FlxCamera):Bool {
        return (zoroSkew == null || (zoroSkew.x == 0 && zoroSkew.y == 0)) && super.isSimpleRender(camera);
    }
    override function drawComplex(camera:FlxCamera):Void {
        if (zoroSkew != null && (zoroSkew.x != 0 || zoroSkew.y != 0))
            modchart.zoros.SkewRenderer.draw(this, camera, zoroSkew);
        else super.drawComplex(camera);
    }

	#end

	// This is needed for the hardcoded note types to appear on the Chart Editor,
	// It's also used for backwards compatibility with 0.1 - 0.3.2 charts.
	public static final defaultNoteTypes:Array<String> = [
		'', // Always leave this one empty pls
		'Alt Animation',
		'Hey!',
		'Hurt Note',
		'GF Sing',
		'No Animation'
	];

	// On dense charts, one visible note can represent several taps that land
	// inside a compacted time window.
	public var noteDensity:Float = 1;

	public var extraData:Map<String, Dynamic> = new Map<String, Dynamic>();

	public var strumTime:Float = 0;
	public var noteData:Int = 0;
	/** Logical StrumLine owner: 0 opponent, 1 player, 2+ additional CPU lines. */
	public var strumLineIndex:Int = -1;

	public var mustPress:Bool = false;
	public var canBeHit:Bool = false;
	public var tooLate:Bool = false;

	public var wasGoodHit:Bool = false;
	public var missed:Bool = false;
	public var holdMissed:Bool = false;

	public var ignoreNote:Bool = false;
	public var hitByOpponent:Bool = false;
	public var noteWasHit:Bool = false;
	public var prevNote:Note;
	public var nextNote:Note;

	public var spawned:Bool = false;
	private var sustainClipRect:FlxRect;

	public var tail:Array<Note> = []; // for sustains
	public var parent:Note;

	public var blockHit:Bool = false; // only works for player

	public var sustainLength:Float = 0;
	public var isSustainNote:Bool = false;
	var holdWidthApplied:Bool = false;
	public var modchartHoldLength:Float = -1;
	public var sustainStepLength:Float = 0;
	public var isSustainEnd:Bool = false;
	public var noteType(default, set):String = null;

	public var eventName:String = '';
	public var eventLength:Int = 0;
	public var eventVal1:String = '';
	public var eventVal2:String = '';

	public var rgbShader:RGBShaderReference;
	public var colorSwap:ColorSwap;

	public static var globalRgbShaders:Array<RGBPalette> = [];
	public static var precachedHitsounds:Map<String, Bool> = new Map();

	public var inEditor:Bool = false;

	public var animSuffix:String = '';
	public var gfNote:Bool = false;
	public var earlyHitMult:Float = 1;
	public var lateHitMult:Float = 1;
	public var lowPriority:Bool = false;

	public static var SUSTAIN_SIZE:Int = 44;
	public static var swagWidth:Float = 160 * 0.7;
	public static var colArray:Array<String> = ['purple', 'blue', 'green', 'red'];
	public static var defaultNoteSkin(default, never):String = 'noteSkins/NOTE_assets';
	public static var classicNoteSkin(default, never):String = 'NOTE_assets';

	public var noteSplashData:NoteSplashData = {
		disabled: false,
		texture: null,
		antialiasing: !PlayState.isPixelStage,
		useGlobalShader: false,
		useRGBShader: (PlayState.SONG != null) ? !(PlayState.SONG.disableNoteRGB == true) : true,
		r: -1,
		g: -1,
		b: -1,
		a: ClientPrefs.data.splashAlpha
	};

	public var noteHoldSplash:SustainSplash;

	public var offsetX:Float = 0;
	public var offsetY:Float = 0;
	#if MODCHART_ALLOWED
	public var modchartBaseOffsetX:Float = 0;
	public var modchartBaseOffsetY:Float = 0;
	public var modchartFollowX:Float = 0;
	public var modchartFollowY:Float = 0;
	public var modchartDirectionX:Float = 0;
	public var modchartDirectionY:Float = 0;
	public var modchartFollowValid:Bool = false;
	#end
	public var offsetAngle:Float = 0;
	public var multAlpha:Float = 1;
	public var multSpeed(default, set):Float = 1;

	public var copyX:Bool = true;
	public var copyY:Bool = true;
	public var copyAngle:Bool = true;
	public var copyAlpha:Bool = true;

	public var hitHealth:Float = 0.02;
	public var missHealth:Float = 0.1;
	public var rating:String = 'unknown';
	public var ratingMod:Float = 0; // 9 = unknown, 0.25 = shit, 0.5 = bad, 0.75 = good, 1 = sick
	public var ratingDisabled:Bool = false;

	public var texture(default, set):String = null;

	public var noAnimation:Bool = false;
	public var noMissAnimation:Bool = false;
	public var hitCausesMiss:Bool = false;
	public var distance:Float = 2000; // plan on doing scroll directions soon -bb

	public var hitsoundDisabled:Bool = false;
	public var hitsoundChartEditor:Bool = true;

	/**
	 * Forces the hitsound to be played even if the user's hitsound volume is set to 0
	**/
	public var hitsoundForce:Bool = false;

	public var hitsoundVolume(get, default):Float = 1.0;

	function get_hitsoundVolume():Float
	{
		return hitsoundForce || ClientPrefs.data.hitsoundEnabled ? hitsoundVolume : 0.0;
	}

	public var hitsound:String = 'hitsound';

	private function set_multSpeed(value:Float):Float
	{
		resizeByRatio(value / multSpeed);
		multSpeed = value;
		return value;
	}

	public function resizeByRatio(ratio:Float) // haha funny twitter shit
	{
		if (isSustainNote && !isSustainEnd)
		{
			scale.y *= ratio;
			updateHitbox();
		}
	}

	private function set_texture(value:String):String
	{
		if (texture != value)
			reloadNote(value);

		texture = value;
		return value;
	}

	public function defaultRGB()
	{
		if (rgbShader == null)
			return;

		var arr:Array<FlxColor> = getNoteColorPalette(noteData);
		rgbShader.r = arr[0];
		rgbShader.g = arr[1];
		rgbShader.b = arr[2];
	}

	function applyClassicHSV():Void
	{
		if (!usesClassicColors())
			return;
		if (colorSwap == null)
			colorSwap = new ColorSwap();
		shader = colorSwap.shader;
		applyHSVToColorSwap(colorSwap, noteData);
		if (rgbShader != null)
			rgbShader.enabled = false;
	}

	private function set_noteType(value:String):String
	{
		noteSplashData.texture = PlayState.SONG != null ? PlayState.SONG.splashSkin : NoteSplash.getDefaultNoteSplashPath();
		defaultRGB();
		applyClassicHSV();

		if (noteData > -1 && noteType != value)
		{
			switch (value)
			{
				case 'Hurt Note':
					ignoreNote = mustPress;
					if (usesNotITGMine())
						reloadNote('', '', true);
					else if (!usesRGBShader())
					{
						reloadNote('HURTNOTE_assets');
						if (colorSwap != null)
							resetHSVColorSwap(colorSwap);
					}
					if (!usesRGBShader())
						noteSplashData.texture = 'HURTnoteSplashes';

					// note colors
					if (rgbShader != null)
					{
						rgbShader.r = 0xFF101010;
						rgbShader.g = 0xFFFF0000;
						rgbShader.b = 0xFF990022;
					}

					// splash data and colors
					noteSplashData.r = 0xFFFF3030;
					noteSplashData.g = 0xFFFF0000;
					noteSplashData.b = 0xFF700000;
					if (usesRGBShader())
						noteSplashData.texture = 'noteSplashes/noteSplashes-electric';
					#if note_splash_trace
					trace('[Hurt Splash] note setup rgb=${usesRGBShader()} pixel=${PlayState.isPixelStage} texture=${noteSplashData.texture}'
						+ ' rgb=${noteSplashData.r},${noteSplashData.g},${noteSplashData.b}');
					#end

					// gameplay data
					lowPriority = true;
					missHealth = isSustainNote ? 0.25 : 0.1;
					hitCausesMiss = true;
					hitsound = 'cancelMenu';
					hitsoundChartEditor = false;
				case 'Alt Animation':
					animSuffix = '-alt';
				#if EXTRA_CONTENT
				case 'mom' if (PlayState.SONG != null && PlayState.SONG.stage == 'mallXmasErect'):
					animSuffix = '-alt';
				case 'sakura-joint':
					animSuffix = '-joint';
				case 'sakura-bf1':
					animSuffix = '-bf1';
				case 'sakura-bf2':
					animSuffix = '-bf2';
				#end
				case 'non_scoreable':
					ratingDisabled = true;
				case 'noanim':
					noAnimation = true;
					noMissAnimation = true;
				case 'No Animation':
					noAnimation = true;
					noMissAnimation = true;
				case 'GF Sing':
					gfNote = true;
			}
			if (value != null && value.length > 1)
				NoteTypesConfig.applyNoteTypeData(this, value);
			if (hitsound != 'hitsound'
				&& hitsoundForce
				&& hitsoundVolume > 0
				&& !precachedHitsounds.exists(hitsound))
			{
				precachedHitsounds.set(hitsound, true);
				Paths.sound(hitsound); // precache new sound for being idiot-proof
			}
			noteType = value;
		}
		return value;
	}

	public function new(strumTime:Float, noteData:Int, ?prevNote:Note, ?sustainNote:Bool = false, ?inEditor:Bool = false, ?createdFrom:Dynamic = null)
	{
		super();

		animation = new PsychAnimationController(this);

		antialiasing = ClientPrefs.data.antialiasing;
		if (createdFrom == null)
			createdFrom = PlayState.instance;

		if (prevNote == null)
			prevNote = this;

		this.prevNote = prevNote;
		isSustainNote = sustainNote;
		this.inEditor = inEditor;
		this.moves = false;

		x += (ClientPrefs.data.middleScroll ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X) + 50;
		// MAKE SURE ITS DEFINITELY OFF SCREEN?
		y -= 2000;
		this.strumTime = strumTime;
		if (!inEditor)
			this.strumTime += ClientPrefs.data.noteOffset;

		this.noteData = noteData;

		if (noteData > -1)
		{
			rgbShader = new RGBShaderReference(this, initializeGlobalRGBShader(noteData));
			if (!usesRGBShader())
				rgbShader.enabled = false;
			if (usesClassicColors())
			{
				colorSwap = new ColorSwap();
				shader = colorSwap.shader;
			}
			texture = '';

			x += swagWidth * (noteData);
			if (!isSustainNote && noteData < colArray.length)
			{ // Doing this 'if' check to fix the warnings on Senpai songs
				var animToPlay:String = '';
				animToPlay = colArray[noteData % colArray.length];
				animation.play(animToPlay + 'Scroll');
				applyClassicHSV();
			}
		}


		if (prevNote != null)
			prevNote.nextNote = this;

		if (isSustainNote && prevNote != null)
		{
			alpha = 0.6;
			multAlpha = 0.6;
			hitsoundDisabled = true;
			if (ClientPrefs.data.downScroll)
				flipY = true;

			offsetX += width / 2;
			copyAngle = false;

			animation.play(colArray[noteData % colArray.length] + 'holdend');

			updateHitbox();

			offsetX -= width / 2;

			if (PlayState.isPixelStage)
				offsetX += 30;

			if (prevNote.isSustainNote)
			{
				prevNote.animation.play(colArray[prevNote.noteData % colArray.length] + 'hold');

				prevNote.scale.y *= Conductor.stepCrochet / 100 * 1.05;
				if (createdFrom != null && createdFrom.songSpeed != null)
					prevNote.scale.y *= createdFrom.songSpeed;

				if (PlayState.isPixelStage)
				{
					prevNote.scale.y *= 1.19;
					prevNote.scale.y *= (6 / height); // Auto adjust note size
				}
				prevNote.updateHitbox();
				// prevNote.setGraphicSize();
			}

			if (PlayState.isPixelStage)
			{
				scale.y *= PlayState.daPixelZoom;
				updateHitbox();
			}
			earlyHitMult = 0;
		}
		else if (!isSustainNote)
		{
			centerOffsets();
			centerOrigin();
		}
		if (isSustainNote && PlayState.isPixelStage && !ClientPrefs.data.pixelHoldWidthLegacy)
		{
			var previousWidth:Float = width;
			scale.x *= 0.75;
			updateHitbox();
			offsetX += (previousWidth - width) / 2;
			holdWidthApplied = true;
		}
		x += offsetX;
		#if MODCHART_ALLOWED
		modchartBaseOffsetX = offsetX;
		modchartBaseOffsetY = offsetY;
		#end
	}

	public static function initializeGlobalRGBShader(noteData:Int)
	{
		var colorIndex:Int = normalizeNoteData(noteData);
		if (globalRgbShaders[colorIndex] == null)
		{
			var newRGB:RGBPalette = new RGBPalette();
			var arr:Array<FlxColor> = getNoteColorPalette(colorIndex);
			newRGB.r = arr[0];
			newRGB.g = arr[1];
			newRGB.b = arr[2];

			globalRgbShaders[colorIndex] = newRGB;
		}
		return globalRgbShaders[colorIndex];
	}

	public static inline function usesClassicColors():Bool
		return !ClientPrefs.data.noteRGB;

	public static inline function usesRGBShader():Bool
		return ClientPrefs.data.noteRGB && (PlayState.SONG == null || !PlayState.SONG.disableNoteRGB);

	public static function normalizeNoteData(noteData:Int):Int
	{
		var length:Int = colArray != null && colArray.length > 0 ? colArray.length : 4;
		return FlxMath.wrap(noteData, 0, length - 1);
	}

	public static function getNoteHSV(noteData:Int):Array<Float>
	{
		var colorIndex:Int = normalizeNoteData(noteData);
		var values:Array<Float> = null;
		if (ClientPrefs.data.arrowHSV != null && colorIndex < ClientPrefs.data.arrowHSV.length)
			values = ClientPrefs.data.arrowHSV[colorIndex];

		if (values != null && values.length >= 3)
			return values;
		return [0, 0, 0];
	}

	public static function applyHSVToColorSwap(colorSwap:ColorSwap, noteData:Int):Void
	{
		if (colorSwap == null)
			return;
		var hsv:Array<Float> = getNoteHSV(noteData);
		colorSwap.hue = hsv[0] / 360;
		colorSwap.saturation = hsv[1] / 100;
		colorSwap.brightness = hsv[2] / 100;
	}

	public static function resetHSVColorSwap(colorSwap:ColorSwap):Void
	{
		if (colorSwap == null)
			return;
		colorSwap.hue = 0;
		colorSwap.saturation = 0;
		colorSwap.brightness = 0;
	}

	public static function getNoteColorPalette(noteData:Int, ?pixel:Null<Bool>):Array<FlxColor>
	{
		var colorIndex:Int = normalizeNoteData(noteData);
		var usePixel:Bool = PlayState.isPixelStage;
		if (pixel != null)
			usePixel = pixel;
		var arr:Array<FlxColor> = getPaletteFrom(usePixel ? ClientPrefs.data.arrowRGBPixel : ClientPrefs.data.arrowRGB, colorIndex);

		if (arr == null)
			arr = getPaletteFrom(usePixel ? ClientPrefs.defaultData.arrowRGBPixel : ClientPrefs.defaultData.arrowRGB, colorIndex);
		if (arr == null)
			return [0xFFFF0000, 0xFF00FF00, 0xFF0000FF];
		return [arr[0], arr[1], arr[2]];
	}

	static function getPaletteFrom(source:Array<Array<FlxColor>>, colorIndex:Int):Array<FlxColor>
	{
		if (source != null && colorIndex > -1 && colorIndex < source.length)
		{
			var arr:Array<FlxColor> = source[colorIndex];
			if (arr != null && arr.length >= 3)
				return arr;
		}
		return null;
	}

	var _lastNoteOffX:Float = 0;

	static var _lastValidChecked:String; // optimization
	static var _denseSkinCacheEnabled:Bool = false;
	static var _denseSkinCacheSkin:String;
	static var _denseSkinCacheMod:String;
	static var _denseSkinCachePixel:Bool;
	static var _denseSkinCacheExists:Bool;
	static var _defaultSkinCacheKey:String;
	static var _defaultSkinCacheValue:String;

	public var originalHeight:Float = 6;
	public var correctionOffset:Float = 0; // dont mess with this

	function usesNotITGMine():Bool
	{
		return ClientPrefs.data.noteSkin.trim().toLowerCase() == 'notitg' && noteSkinPathExists('mines', false);
	}

	public function reloadNote(texture:String = '', postfix:String = '', forceMine:Bool = false)
	{
		if (texture == null)
			texture = '';
		if (postfix == null)
			postfix = '';

		var mine:Bool = (forceMine || noteType == 'Hurt Note') && usesNotITGMine();
		var skin:String = texture + postfix;
		if (texture.length < 1)
		{
			skin = PlayState.SONG != null ? PlayState.SONG.arrowSkin : null;
			if (skin == null || skin.length < 1)
			{
				skin = getDefaultNoteSkinPath(PlayState.isPixelStage) + postfix;
			}
		}
		else
			rgbShader.enabled = false;

		var animName:String = null;
		if (animation.curAnim != null)
		{
			animName = animation.curAnim.name;
		}

		var skinPixel:String = skin;
		var lastScaleY:Float = scale.y;
		var lastScaleX:Float = scale.x;
		var skinPostfix:String = usesClassicColors() && ClientPrefs.data.noteSkin.trim().toLowerCase() != 'notitg' ? '' : getNoteSkinPostfix();
		if (usesClassicColors() && skin == classicNoteSkin && skinPostfix == '-notitg'
			&& noteSkinPathExists(defaultNoteSkin + skinPostfix, PlayState.isPixelStage))
			skin = defaultNoteSkin;
		var customSkin:String = skin + skinPostfix;
		if (mine)
		{
			skin = 'mines';
			rgbShader.enabled = false;
			shader = null;
		}
		else if (customSkin == _lastValidChecked || denseSkinPathExists(customSkin))
		{
			skin = customSkin;
			_lastValidChecked = customSkin;
		}
		else
			skinPostfix = '';

		if (PlayState.isPixelStage && !mine)
		{
			if (isSustainNote)
			{
				var graphic = Paths.image('pixelUI/' + skinPixel + 'ENDS' + skinPostfix);
				loadGraphic(graphic, true, Math.floor(graphic.width / 4), Math.floor(graphic.height / 2));
				originalHeight = graphic.height / 2;
			}
			else
			{
				var graphic = Paths.image('pixelUI/' + skinPixel + skinPostfix);
				loadGraphic(graphic, true, Math.floor(graphic.width / 4), Math.floor(graphic.height / 5));
			}
			setGraphicSize(Std.int(width * PlayState.daPixelZoom));
			loadPixelNoteAnims();
			antialiasing = false;

			if (isSustainNote)
			{
				offsetX += _lastNoteOffX;
				_lastNoteOffX = (width - 7) * (PlayState.daPixelZoom / 2);
				offsetX -= _lastNoteOffX;
			}
		}
		else
		{
			frames = Paths.getSparrowAtlas(skin);
			loadNoteAnims();
			if (!isSustainNote)
			{
				centerOffsets();
				centerOrigin();
			}
		}

		if (isSustainNote)
		{
			scale.y = lastScaleY;
			if (holdWidthApplied) scale.x = lastScaleX;
		}
		updateHitbox();

		if (animName != null)
			animation.play(animName, true);
	}

	public static function getNoteSkinPostfix()
	{
		var skin:String = '';
		if (ClientPrefs.data.noteSkin != ClientPrefs.defaultData.noteSkin)
			skin = '-' + ClientPrefs.data.noteSkin.trim().toLowerCase().replace(' ', '_');
		return skin;
	}

	public static function noteSkinPathExists(skin:String, ?pixel:Null<Bool>):Bool
	{
		if (skin == null || skin.length < 1)
			return false;
		var usePixel:Bool = PlayState.isPixelStage;
		if (pixel != null)
			usePixel = pixel;
		var path:String = usePixel ? 'pixelUI/' : '';
		return Paths.fileExists('images/' + path + skin + '.png', IMAGE);
	}

	public static function setDenseSkinLookupCache(enabled:Bool):Void
	{
		_denseSkinCacheEnabled = enabled;
		_denseSkinCacheSkin = null;
		_lastValidChecked = '';
	}

	static function denseSkinPathExists(skin:String):Bool
	{
		if (!_denseSkinCacheEnabled) return noteSkinPathExists(skin, PlayState.isPixelStage);
		var mod:String = '';
		#if MODS_ALLOWED
		mod = Mods.currentModDirectory;
		#end
		if (_denseSkinCacheSkin == skin && _denseSkinCachePixel == PlayState.isPixelStage && _denseSkinCacheMod == mod)
			return _denseSkinCacheExists;
		_denseSkinCacheSkin = skin;
		_denseSkinCachePixel = PlayState.isPixelStage;
		_denseSkinCacheMod = mod;
		return _denseSkinCacheExists = noteSkinPathExists(skin, PlayState.isPixelStage);
	}

	public static function getDefaultNoteSkinPath(?pixel:Null<Bool>):String
	{
		var usePixel:Bool = pixel == null ? PlayState.isPixelStage : pixel;
		var mod:String = '';
		#if MODS_ALLOWED
		mod = Mods.currentModDirectory == null ? '' : Mods.currentModDirectory;
		#end
		var cacheKey:String = '$mod|$usePixel|${usesClassicColors()}';
		if (_defaultSkinCacheKey == cacheKey && _defaultSkinCacheValue != null)
			return _defaultSkinCacheValue;

		var resolved:String = defaultNoteSkin;
		if (usesClassicColors() && noteSkinPathExists(classicNoteSkin, usePixel))
			resolved = classicNoteSkin;
		else if (noteSkinPathExists(defaultNoteSkin, usePixel))
			resolved = defaultNoteSkin;

		_defaultSkinCacheKey = cacheKey;
		_defaultSkinCacheValue = resolved;
		return resolved;
	}

	public static function resolveNoteSkinPath(?skin:String, ?pixel:Null<Bool>):String
	{
		if (skin == null || skin.length < 1)
			skin = getDefaultNoteSkinPath(pixel);

		if (!usesClassicColors() || ClientPrefs.data.noteSkin.trim().toLowerCase() == 'notitg')
		{
			var postfix:String = getNoteSkinPostfix();
			if (usesClassicColors() && skin == classicNoteSkin && postfix == '-notitg'
				&& noteSkinPathExists(defaultNoteSkin + postfix, pixel))
				skin = defaultNoteSkin;
			if (postfix.length > 0)
			{
				var customSkin:String = skin + postfix;
				if (noteSkinPathExists(customSkin, pixel))
					return customSkin;
			}
		}
		if (noteSkinPathExists(skin, pixel))
			return skin;
		if (usesClassicColors() && noteSkinPathExists(classicNoteSkin, pixel))
			return classicNoteSkin;
		return skin;
	}

	function loadNoteAnims()
	{
		if (colArray[noteData] == null)
			return;

		if (isSustainNote)
		{
			attemptToAddAnimationByPrefix('purpleholdend', 'pruple end hold', 24, true); // this fixes some retarded typo from the original note .FLA
			animation.addByPrefix(colArray[noteData] + 'holdend', colArray[noteData] + ' hold end', 24, true);
			animation.addByPrefix(colArray[noteData] + 'hold', colArray[noteData] + ' hold piece', 24, true);
		}
		else
			animation.addByPrefix(colArray[noteData] + 'Scroll', colArray[noteData] + '0');

		setGraphicSize(Std.int(width * 0.7));
		updateHitbox();
	}

	function loadPixelNoteAnims()
	{
		if (colArray[noteData] == null)
			return;

		if (isSustainNote)
		{
			animation.add(colArray[noteData] + 'holdend', [noteData + 4], 24, true);
			animation.add(colArray[noteData] + 'hold', [noteData], 24, true);
		}
		else
			animation.add(colArray[noteData] + 'Scroll', [noteData + 4], 24, true);
	}

	function attemptToAddAnimationByPrefix(name:String, prefix:String, framerate:Float = 24, doLoop:Bool = true)
	{
		var animFrames = [];
		@:privateAccess
		animation.findByPrefix(animFrames, prefix); // adds valid frames to animFrames
		if (animFrames.length < 1)
			return;

		animation.addByPrefix(name, prefix, framerate, doLoop);
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (mustPress)
		{
			canBeHit = (strumTime > Conductor.songPosition - (Conductor.safeZoneOffset * lateHitMult)
				&& strumTime < Conductor.songPosition + (Conductor.safeZoneOffset * earlyHitMult));

			if (strumTime < Conductor.songPosition - Conductor.safeZoneOffset && !wasGoodHit)
				tooLate = true;
		}
		else
		{
			canBeHit = false;
			updateOpponentHitState(Conductor.songPosition);
		}
		if (tooLate && !inEditor)
		{
			if (alpha > 0.3)
				alpha = 0.3;
		}
	}

	public inline function updateOpponentHitState(songPosition:Float):Void
	{
		if (!mustPress && !wasGoodHit && strumTime <= songPosition
			&& (!isSustainNote || (prevNote != null && prevNote.wasGoodHit && !ignoreNote)))
			wasGoodHit = true;
	}

	override public function destroy()
	{
		#if MODCHART_ALLOWED
		if (mesh != null) { mesh.destroy(); mesh = null; }
		if (zoroSkew != null) { zoroSkew.put(); zoroSkew = null; }
		#end
		super.destroy();
		_lastValidChecked = '';
	}

	public inline function releaseDenseLinks():Void
	{
		prevNote = null;
		nextNote = null;
	}

	public function followStrumNote(myStrum:StrumNote, fakeCrochet:Float, songSpeed:Float = 1)
	{
		var strumX:Float = myStrum.x;
		var strumY:Float = myStrum.y;
		var strumAngle:Float = myStrum.angle;
		var strumAlpha:Float = myStrum.alpha;
		var strumDirection:Float = myStrum.direction;

		distance = (0.45 * (Conductor.songPosition - strumTime) * songSpeed * multSpeed);
		if (!myStrum.downScroll)
			distance *= -1;

		#if MODCHART_ALLOWED
		myStrum.updateDirectionVector();
		#else
		if (copyX || copyY) myStrum.updateDirectionVector();
		#end
		if (copyAngle)
			angle = strumDirection - 90 + strumAngle + offsetAngle;

		if (copyAlpha)
			alpha = strumAlpha * multAlpha;

		if (copyX)
			x = strumX + offsetX + myStrum.directionCos * distance;

		if (copyY)
		{
			y = strumY + offsetY + correctionOffset + myStrum.directionSin * distance;
			if (myStrum.downScroll && isSustainNote)
			{
				if (PlayState.isPixelStage)
				{
					y -= PlayState.daPixelZoom * 9.5 * myStrum.layoutScale;
				}
				y -= (frameHeight * scale.y) - (myStrum.height / 2);
			}
		}
		#if MODCHART_ALLOWED
		modchartFollowX = strumX + offsetX + myStrum.directionCos * distance;
		modchartFollowY = strumY + offsetY + correctionOffset + myStrum.directionSin * distance;
		if (myStrum.downScroll && isSustainNote)
		{
			if (PlayState.isPixelStage) modchartFollowY -= PlayState.daPixelZoom * 9.5 * myStrum.layoutScale;
			modchartFollowY -= (frameHeight * scale.y) - (myStrum.height / 2);
		}
		var defaultSpeed = PlayState.instance != null ? PlayState.instance.songSpeed : songSpeed;
		var defaultDistance = 0.45 * (Conductor.songPosition - strumTime) * defaultSpeed;
		if (!ClientPrefs.data.downScroll) defaultDistance *= -1;
		modchartDirectionX = myStrum.directionCos * distance;
		modchartDirectionY = myStrum.directionSin * distance - defaultDistance;
		if (Math.abs(modchartDirectionX) < 0.0001) modchartDirectionX = 0;
		if (Math.abs(modchartDirectionY) < 0.0001) modchartDirectionY = 0;
		modchartFollowValid = true;
		#end
	}

	public function clipToStrumNote(myStrum:StrumNote)
	{
		var center:Float = myStrum.y + offsetY + myStrum.height / 2;
		if ((mustPress || !ignoreNote) && (wasGoodHit || (prevNote.wasGoodHit && !canBeHit)))
		{
			var shouldClip:Bool = myStrum.downScroll ? y - offset.y * scale.y + height >= center : y + offset.y * scale.y <= center;
			if (!shouldClip)
			{
				if (clipRect != null) clipRect = null;
				return;
			}
			if (sustainClipRect == null)
				sustainClipRect = new FlxRect();
			var swagRect:FlxRect = sustainClipRect;
			var clipY:Float = 0;
			var clipWidth:Float = frameWidth;
			var clipHeight:Float = frameHeight;
			if (myStrum.downScroll)
			{
				clipHeight = (center - y) / scale.y;
				clipY = frameHeight - clipHeight;
			}
			else
			{
				clipY = (center - y) / scale.y;
				clipWidth = width / scale.x;
				clipHeight = (height / scale.y) - clipY;
			}
			if (clipRect == swagRect && swagRect.x == 0 && swagRect.y == clipY
				&& swagRect.width == clipWidth && swagRect.height == clipHeight)
				return;
			swagRect.set(0, clipY, clipWidth, clipHeight);
			// A nearly instant Psych tween can move the receptor across the hold in
			// one frame. Never keep the clipping rectangle from its previous pose.
			clipRect = swagRect;
		}
		else if (clipRect != null)
			clipRect = null;
	}

	@:noCompletion
	override function set_clipRect(rect:FlxRect):FlxRect
	{
		clipRect = rect;

		if (frames != null)
		{
			frame = frames.frames[animation.frameIndex];
			@:privateAccess
			if (_lastClipRect != null)
			{
				if (rect == null) _lastClipRect.set(Math.NaN);
				else _lastClipRect.copyFrom(rect);
			}
		}

		return rect;
	}
}
