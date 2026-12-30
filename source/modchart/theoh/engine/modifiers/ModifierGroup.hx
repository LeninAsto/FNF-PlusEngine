package modchart.theoh.engine.modifiers;

import haxe.ds.IntMap;
import haxe.ds.ObjectMap;
import haxe.ds.StringMap;
import haxe.ds.Vector;
import modchart.theoh.backend.core.ArrowData;
import modchart.theoh.backend.core.ModifierOutput;
import modchart.theoh.backend.core.ModifierParameters;
import modchart.theoh.backend.core.PercentArray;
import modchart.theoh.backend.core.VisualParameters;
import modchart.theoh.backend.core.TransformMode;
import modchart.theoh.backend.macros.ModifiersMacro;
import modchart.theoh.backend.util.ModchartUtil;
import modchart.theoh.engine.modifiers.Modifier;
import modchart.theoh.engine.modifiers.list.*;
import modchart.theoh.engine.modifiers.list.false_paradise.*;

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
@:allow(modchart.theoh.engine.Modifier)
final class ModifierGroup {
	/**
	 * A `List` containing all compiled `Modifier` classes.
	 *
	 * This list is generated at compile time using `ModifiersMacro.get()`.
	 * It provides a collection of all available modifiers for use in the system.
	 */
	public static final COMPILED_MODIFIERS = ModifiersMacro.get();

	/**
	 * A collision-free registry storing modifier values by compact integer ID.
	 *
	 * **Usage Notes:**
	 * - Do not access `percents` directly; names are registered as compact IDs.
	 * - Use `getPercent(name, player)` to retrieve a value.
	 * - Use `setPercent(name, value, player)` to modify values safely.
	 *
	 * Names are resolved once; modifiers cache their IDs for the render hot path.
	 */
	public var percents(default, never):PercentArray = new PercentArray();
	@:noCompletion private var __explicitPercentPlayers:Array<Int> = [];

	/**
	 * A `StringMap` that maps modifier names/identifiers to their corresponding `Modifier` class.
	 * **Note**: This is not actually used internally-
	 */
	public var modifiers(default, never):StringMap<Modifier> = new StringMap();

	/**
	 * The current `PlayField` instance.
	 *
	 * When set, all stored modifiers are updated to reference the new `PlayField` instance.
	 */
	public var playfield(default, set):PlayField;

	public function set_playfield(newPlayfield:PlayField) {
		for (i in 0...__modifierCount) {
			@:privateAccess __sortedModifiers[i].pf = newPlayfield;
		}
		return playfield = newPlayfield;
	}

	@:noCompletion private var __modifierRegistrery:StringMap<Class<Modifier>> = new StringMap();
	@:noCompletion private var __loadingModifiers:StringMap<Bool> = new StringMap();
	static final __TRANSFORM_LANE_VALUE:EReg = ~/^(x|y|z|transformx|transformy|transformz|movex|movey|movez)[0-9]+$/;
	static final __COLUMN_ROTATE_VALUE:EReg = ~/^[0-9]+rotate[xyz]$/;
	static final __REVERSE_LANE_VALUE:EReg = ~/^(reverse|xmod|cmod|mmod)[0-9]+$/;

	/** Pre-allocated args struct to avoid per-call heap allocation in getPath(). */
	@:noCompletion private var __cachedArgs:ModifierParameters;
	/** Reused anchor args for straight holds so blocked mods follow the head uniformly. */
	@:noCompletion private var __cachedStraightArgs:ModifierParameters;
	public var dbgPathCalls(default, null):Int = 0;
	public var dbgModifierCalls(default, null):Int = 0;
	public var trackDebugStats:Bool = false;
	@:noCompletion private var __debugFrame:Int = -1;
	@:noCompletion private var __activeFrame:Int = -1;
	@:noCompletion private var __activeDirty:Bool = true;
	@:noCompletion private var __activeByMode:Array<Array<Array<Modifier>>> = [];
	static final __MODE_VALUES:Array<Int> = [1, 3, 5, 9, 13, 15];

	@:noCompletion private var __sortedModifiers:Vector<Modifier> = new Vector<Modifier>(32);
	@:noCompletion private var __modifierCount:Int = 0;
	@:noCompletion private var __sortedIDs:Vector<String> = new Vector<String>(32);
	@:noCompletion private var __idCount:Int = 0;
	@:noCompletion private var __modSplineActiveID:Int = 0;
	@:noCompletion private var __knownPercentIDs:Vector<Int> = new Vector<Int>(256);
	@:noCompletion private var __knownPercentNames:Vector<String> = new Vector<String>(256);
	@:noCompletion private var __knownPercentCount:Int = 0;
	public var modifierCount(get, never):Int;
	inline function get_modifierCount():Int return __modifierCount;

	inline private function __loadModifiers() {
		for (cls in COMPILED_MODIFIERS) {
			var name = Type.getClassName(cls);
			name = name.substring(name.lastIndexOf('.') + 1, name.length);
			__modifierRegistrery.set(name.toLowerCase(), cast cls);
		}
	}

	public function new(playfield:PlayField) {
		this.playfield = playfield;
		// Pre-allocate reusable args struct to avoid 1 heap alloc per getPath() call
		__cachedArgs = {songTime: 0, hitTime: 0, distance: 0, sourceTime: 0, curBeat: 0};
		__cachedStraightArgs = {songTime: 0, hitTime: 0, distance: 0, sourceTime: 0, curBeat: 0};
		__modSplineActiveID = percents.getID('modSpline');

		__loadModifiers();
	}

	/**
	 * Computes the transformed position and visual properties of an arrow based on active modifiers.
	 * Now uses a global cache system for better performance.
	 *
	 * @param pos The initial `Vector3` position of the arrow.
	 * @param data The `ArrowData` containing arrow properties such as lane, player, and timing.
	 * @param posDiff (Optional) A positional offset applied to the arrow.
	 * @param allowVis (Optional) If `true`, visual modifications will be applied.
	 * @param allowPos (Optional) If `true`, positional transformations will be applied.
	 * @return A `ModifierOutput` structure containing the modified position and visuals.
	 *
	 * **Processing Steps:**
	 * - Checks global cache first
	 * - If cache miss, calculates modifiers and stores result
	 * - Retrieves the current song position and beat.
	 * - Iterates through all active modifiers, applying transformations if conditions are met.
	 * - Adjusts the `z` position based on `Config.Z_SCALE` and projects the final position.
	 */
	public inline function getPath(pos:Vector3, data:ArrowData, ?posDiff:Float = 0, ?allowVis:Bool = true, ?allowPos:Bool = true, ?transformMode:Int = 15):ModifierOutput {
		final outPos = new Vector3();
		final outVisuals:VisualParameters = {};
		final out:ModifierOutput = {pos: outPos, visuals: outVisuals};
		return getPathInto(pos, data, out, outPos, outVisuals, posDiff, allowVis, allowPos, transformMode);
	}

	/** Allocation-free renderer path. Public wrappers keep the old API intact. */
	public function getPathInto(pos:Vector3, data:ArrowData, out:ModifierOutput, outPos:Vector3, visuals:VisualParameters,
			?posDiff:Float = 0, ?allowVis:Bool = true, ?allowPos:Bool = true, ?transformMode:Int = 15):ModifierOutput {
		if (trackDebugStats && __debugFrame != playfield.state.frameId) {
			__debugFrame = playfield.state.frameId;
			dbgPathCalls = 0;
			dbgModifierCalls = 0;
		}
		if (trackDebugStats)
			dbgPathCalls++;
		__refreshActiveModifiers();

		visuals.scaleX = 1;
		visuals.scaleY = 1;
		visuals.alpha = 1;
		visuals.glow = 0;
		visuals.glowR = 1;
		visuals.glowG = 1;
		visuals.glowB = 1;
		visuals.angleX = 0;
		visuals.angleY = 0;
		visuals.angleZ = 0;
		visuals.fieldAngleX = 0;
		visuals.fieldAngleY = 0;
		visuals.fieldAngleZ = 0;
		visuals.skewX = 0;
		visuals.skewY = 0;
		visuals.holdDirection = 0;
		visuals.holdAngle = 0;
		visuals.holdWidth = 0;
		visuals.holdSection = 0;
		visuals.planeXX = visuals.planeYY = 1;
		visuals.planeXY = visuals.planeXZ = visuals.planeYX = visuals.planeYZ = 0;

		if (!allowVis && !allowPos) {
			outPos.setTo(pos.x, pos.y, pos.z);
			out.pos = outPos;
			out.visuals = visuals;
			out.rawX = pos.x;
			out.rawY = pos.y;
			out.rawZ = pos.z;
			return out;
		}

		final hitTime = data.hitTime + posDiff;
		final distance = data.distance + posDiff;
		
		final songPos = playfield.state.songPosition;
		final beat = playfield.state.beat;

		// Reuse pre-allocated args to avoid per-call heap allocation
		final args = __cachedArgs;
		args.songTime = songPos;
		args.curBeat = beat;
		args.hitTime = hitTime;
		args.distance = distance;
		args.sourceTime = data.sourceTime;
		args.strumTime = data.strumTime != null ? data.strumTime : data.hitTime;
		args.sampleTime = (data.sampleTime != null ? data.sampleTime : data.hitTime) + posDiff;
		args.isPath = data.isPath;
		args.lane = data.lane;
		args.player = data.player;
		args.isTapArrow = data.isTapArrow;
		args.straightHolds = data.straightHolds;
		args.isHoldBody = data.isHoldBody;
		args.isSplash = data.isSplash;

		final straightArgs = __cachedStraightArgs;
		straightArgs.songTime = songPos;
		straightArgs.curBeat = beat;
		straightArgs.hitTime = data.sourceTime;
		straightArgs.distance = Math.max(0, data.sourceTime - songPos);
		straightArgs.sourceTime = data.sourceTime;
		straightArgs.strumTime = args.strumTime;
		straightArgs.sampleTime = data.sourceTime;
		straightArgs.isPath = data.isPath;
		straightArgs.lane = data.lane;
		straightArgs.player = data.player;
		straightArgs.isTapArrow = data.isTapArrow;
		straightArgs.straightHolds = data.straightHolds;
		straightArgs.isHoldBody = data.isHoldBody;
		straightArgs.isSplash = data.isSplash;

		// Iterate the frame-local active list in registration order.
		final mods = __activeByMode[data.player][__modeIndex(transformMode)];
		final len = mods.length;

		for (i in 0...len) {
			final mod = mods[i];
			final useStraightAnchor = args.straightHolds && !mod.allowOnStraightHolds();
			final activeArgs = useStraightAnchor ? straightArgs : args;

			if (!mod.shouldRun(activeArgs))
				continue;
			if (trackDebugStats)
				dbgModifierCalls++;

			if (allowPos)
				pos = mod.render(pos, activeArgs);
			if (allowVis)
				visuals = mod.visuals(visuals, activeArgs);
		}
		pos.z *= 0.001 * Config.Z_SCALE;
		final rawX = pos.x;
		final rawY = pos.y;
		final rawZ = pos.z;
		pos = playfield.view.transformVector(pos);
		outPos.setTo(pos.x, pos.y, pos.z);
		out.pos = outPos;
		out.visuals = visuals;
		out.rawX = rawX;
		out.rawY = rawY;
		out.rawZ = rawZ;
		return out;
	}

	private function __refreshActiveModifiers():Void {
		final frame = playfield.state.frameId;
		final players = Manager.playerCount();
		if (!__activeDirty && __activeFrame == frame && __activeByMode.length >= players)
			return;
		__activeFrame = frame;
		__activeDirty = false;
		while (__activeByMode.length < players)
			__activeByMode.push([[], [], [], [], [], []]);
		for (player in 0...players) {
			final modes = __activeByMode[player];
			for (active in modes) active.resize(0);
			for (i in 0...__modifierCount) {
				final mod = __sortedModifiers[i];
				if (mod == null || !mod.isActive(player))
					continue;
				for (modeIndex in 0...__MODE_VALUES.length)
					if (mod.supportsMode(cast __MODE_VALUES[modeIndex]))
						modes[modeIndex].push(mod);
			}
		}
	}

	private inline function __modeIndex(mode:Int):Int {
		return switch (mode) {
			case 1: 0;
			case 3: 1;
			case 5: 2;
			case 9: 3;
			case 13: 4;
			default: 5;
		}
	}

	public inline function addScriptedModifier(name:String, instance:Modifier)
		__addModifier(name, instance);

	public function addModifier(name:String) {
		var lowerName = __normalizeModifierName(name);
		if (modifiers.exists(lowerName) || __loadingModifiers.exists(lowerName))
			return;

		var modifierClass:Null<Class<Modifier>> = __modifierRegistrery.get(lowerName);
		if (modifierClass == null) {
			if (!__ensureModifierForValue(name))
				trace('$name modifier was not found !');
			return;
		}

		// Constructors may assign defaults to their own submods. Mark the parent as
		// loading so setPercent() cannot recursively instantiate it again.
		__loadingModifiers.set(lowerName, true);
		var newModifier:Modifier;
		try newModifier = Type.createInstance(modifierClass, [playfield])
		catch (error:Dynamic) {
			__loadingModifiers.remove(lowerName);
			throw error;
		}
		__loadingModifiers.remove(lowerName);
		__addModifier(lowerName, newModifier);
	}

	inline function __normalizeModifierName(name:String):String {
		final lowerName = name.toLowerCase();
		return switch (lowerName) {
			case 'fieldrotate': 'field';
			case 'notex' | 'notey' | 'notez' | 'noteanglex' | 'noteangley' | 'noteanglez'
				| 'notescale' | 'notescalex' | 'notescaley'
				| 'holdx' | 'holdy' | 'holdz' | 'holdanglex' | 'holdangley' | 'holdanglez'
				| 'holdscale' | 'holdscalex' | 'holdscaley'
				| 'receptorx' | 'receptory' | 'receptorz' | 'receptoranglex' | 'receptorangley' | 'receptoranglez'
				| 'receptorscale' | 'receptorscalex' | 'receptorscaley': 'objecttransform';
			case 'swayx' | 'swayy' | 'swayz': 'sway';
			case 'distancescalex' | 'distancescaley': 'distancescale';
			case 'shrinktomult' | 'shrinktolinear': 'shrink';
			case 'pulseinner' | 'pulseouter': 'pulse';
			case 'tanexpand': 'expand';
			case 'digitaly' | 'digitalz' | 'tandigital' | 'tandigitaly' | 'tandigitalz': 'digital';
			case 'vibratex' | 'vibratey' | 'vibratez': 'vibrate';
			case 'cosecant': 'tangent';
			case 'snapx' | 'snapy' | 'snapz': 'snap';
			case 'spiralx' | 'spiraly' | 'spiralz': 'spiralaxis';
			case 'columnrotater' | 'columnrotatex' | 'columnrotatey' | 'columnrotatez': 'columnrotate';
			case 'incoming' | 'space' | 'hallway' | 'distant' | 'tilt' | 'perspectiveskew': 'perspective';
			case 'drunktan' | 'tipsytan' | 'bumpytan': 'tangent';
			default: lowerName;
		}
	}

	/** Ensures the compiled modifier that consumes a value/submod is installed. */
	function __ensureModifierForValue(name:String):Bool {
		final lowerName = name.toLowerCase();
		final normalized = __normalizeModifierName(lowerName);
		if (modifiers.exists(normalized) || __loadingModifiers.exists(normalized))
			return true;
		if (__modifierRegistrery.exists(normalized)) {
			addModifier(normalized);
			// `mini` drives both Scale's per-lane sizing and Zoom's field sizing.
			if (lowerName == 'mini') addModifier('scale');
			return true;
		}

		var parent:Null<String> = switch (lowerName) {
			case 'middlescrollalpha': 'middlescroll';
			case 'flip': 'invert';
			case 'brake' | 'wave' | 'wavemult' | 'waveperiod': 'boost';
			case 'dark' | 'alpha' | 'sudden' | 'suddenstart' | 'suddenend' | 'suddenglow' | 'suddenoffset'
				| 'hidden' | 'hiddenstart' | 'hiddenend' | 'hiddenglow' | 'hiddenoffset'
				| 'notealpha' | 'receptoralpha' | 'holdalpha' | 'blink' | 'blinkspeed' | 'blinkoffset'
				| 'blinkduty' | 'randomvanish' | 'randomvanishstart' | 'randomvanishend': 'stealth';
			case 'downscroll' | 'split' | 'alternate' | 'cross' | 'unboundedreverse' | 'centered' | 'xmod' | 'cmod' | 'mmod'
				| 'randomspeed' | 'spawntime' | 'curvedscrollperiod' | 'boomerangheight': 'reverse';
			case 'dizzy' | 'dizzyspeed' | 'roll' | 'rollspeed' | 'twirl' | 'twirlspeed': 'confusion';
			case 'mini':
				addModifier('zoom');
				'scale';
			case 'localmini' | 'localzoom': 'zoom';
			case 'spiraldist': 'spiral';
			default:
				if (StringTools.startsWith(lowerName, 'drunktan') || StringTools.startsWith(lowerName, 'tipsytan')
					|| StringTools.startsWith(lowerName, 'bumpytan') || lowerName == 'cosecant'
					|| lowerName == 'tangentlimit') 'tangent';
				else if (StringTools.startsWith(lowerName, 'beat')) 'beat';
				else if (StringTools.startsWith(lowerName, 'boost') || StringTools.startsWith(lowerName, 'brake')
					|| StringTools.startsWith(lowerName, 'wave')) 'boost';
				else if (StringTools.startsWith(lowerName, 'drunk')) 'drunk';
				else if (StringTools.startsWith(lowerName, 'tipsy')) 'tipsy';
				else if (StringTools.startsWith(lowerName, 'bumpyangle') || StringTools.startsWith(lowerName, 'bumpy')) 'bumpy';
				else if (StringTools.startsWith(lowerName, 'bounce')) 'bounce';
				else if (StringTools.startsWith(lowerName, 'asymptote')) 'asymptote';
				else if (StringTools.startsWith(lowerName, 'carousel')) 'carousel';
				else if (StringTools.startsWith(lowerName, 'distancescale')) 'distancescale';
				else if (StringTools.startsWith(lowerName, 'fieldrotate') || StringTools.startsWith(lowerName, 'fieldorigin')
					|| lowerName == 'fieldx' || lowerName == 'fieldy' || lowerName == 'fieldz' || lowerName == 'fielddepth'
					|| lowerName == 'fieldpitch' || lowerName == 'fieldyaw' || lowerName == 'fieldroll') 'field';
				else if (StringTools.startsWith(lowerName, 'path')) 'path';
				else if (StringTools.startsWith(lowerName, 'spline')) 'modspline';
				else if (StringTools.startsWith(lowerName, 'pulse')) 'pulse';
				else if (StringTools.startsWith(lowerName, 'vibrate')) 'vibrate';
				else if (StringTools.startsWith(lowerName, 'sway')) 'sway';
				else if (StringTools.startsWith(lowerName, 'sawtooth')) 'sawtooth';
				else if (StringTools.startsWith(lowerName, 'square')) 'square';
				else if (StringTools.startsWith(lowerName, 'zigzag')) 'zigzag';
				else if (StringTools.startsWith(lowerName, 'tornado')) 'tornado';
				else if (StringTools.startsWith(lowerName, 'snap')) 'snap';
				else if (StringTools.startsWith(lowerName, 'spiralx') || StringTools.startsWith(lowerName, 'spiraly')
					|| StringTools.startsWith(lowerName, 'spiralz')) 'spiralaxis';
				else if (StringTools.startsWith(lowerName, 'scale') || StringTools.startsWith(lowerName, 'tiny')
					|| StringTools.startsWith(lowerName, 'mini') || StringTools.startsWith(lowerName, 'squish')
					|| StringTools.startsWith(lowerName, 'stretch')) 'scale';
				else if (StringTools.startsWith(lowerName, 'confusion') || StringTools.startsWith(lowerName, 'angle')) 'confusion';
				else if (StringTools.startsWith(lowerName, 'invert') || StringTools.startsWith(lowerName, 'flip')) 'invert';
				else if (StringTools.startsWith(lowerName, 'shrinkto')) 'shrink';
				else if (StringTools.startsWith(lowerName, 'digital') || StringTools.startsWith(lowerName, 'tandigital')) 'digital';
				else if (StringTools.startsWith(lowerName, 'noteskew') || StringTools.startsWith(lowerName, 'fieldskew')) 'skew';
				else if (StringTools.startsWith(lowerName, 'perspective')) 'perspective';
				else if (StringTools.startsWith(lowerName, 'schmovinarrowshape')) 'schmovinarrowshape';
				else if (StringTools.startsWith(lowerName, 'stealth') || StringTools.startsWith(lowerName, 'dark')
					|| StringTools.startsWith(lowerName, 'sudden') || StringTools.startsWith(lowerName, 'hidden')
					|| StringTools.startsWith(lowerName, 'notealpha') || StringTools.startsWith(lowerName, 'receptoralpha')
					|| StringTools.startsWith(lowerName, 'holdalpha') || StringTools.startsWith(lowerName, 'blink')
					|| StringTools.startsWith(lowerName, 'randomvanish')) 'stealth';
				else if (StringTools.startsWith(lowerName, 'scrollangle') || StringTools.startsWith(lowerName, 'curvedscroll')
					|| StringTools.startsWith(lowerName, 'boomerang') || StringTools.startsWith(lowerName, 'tanexpand')
					|| StringTools.startsWith(lowerName, 'expand') || __REVERSE_LANE_VALUE.match(lowerName)) 'reverse';
				else if (StringTools.startsWith(lowerName, 'parabola')) 'parabola';
				else if (StringTools.startsWith(lowerName, 'cubic')) 'cubic';
				else if (StringTools.startsWith(lowerName, 'attenuate')) 'attenuate';
				else if (StringTools.startsWith(lowerName, 'legacyrotate')) 'legacyrotate';
				else if (StringTools.startsWith(lowerName, 'legacylocalrotate')) 'legacylocalrotate';
				else if (StringTools.startsWith(lowerName, 'rotate')) 'rotate';
				else if (StringTools.startsWith(lowerName, 'centerrotate')) 'centerrotate';
				else if (StringTools.startsWith(lowerName, 'localrotate')) 'localrotate';
				else if (__COLUMN_ROTATE_VALUE.match(lowerName)) 'columnrotate';
				else if (__TRANSFORM_LANE_VALUE.match(lowerName) || lowerName == 'x' || lowerName == 'y' || lowerName == 'z'
					|| lowerName == 'transformx' || lowerName == 'transformy' || lowerName == 'transformz'
					|| lowerName == 'movex' || lowerName == 'movey' || lowerName == 'movez'
					|| lowerName == 'xoffset' || lowerName == 'yoffset' || lowerName == 'zoffset') 'transform';
				else null;
		}

		if (parent == null)
			return false;
		addModifier(parent);
		return true;
	}

	public inline function setPercent(name:String, value:Float, player:Int = -1) {
		playfield.state.clearPathCache();
		__ensureModifierForValue(name);
		__activeDirty = true;
		final id = percents.getID(name);
		final lowerName = name.toLowerCase();
		final canonicalName = percents.getName(id) ?? lowerName;
		__rememberPercent(id, canonicalName);
		final possiblePercs = percents.getUnsafe(id);
		final generate = possiblePercs == null;
		final percs = generate ? __getPercentTemplate() : possiblePercs;

		if (player == -1)
			for (_ in 0...percs.length)
				percs[_] = value;
		else
			percs[player] = value;

		__markExplicit(id, player);

		// if the percent list already was generated, we dont need to set it again
		if (generate)
			percents.setUnsafe(id, percs);

		if (canonicalName.indexOf('spline') == 0 && canonicalName != 'modspline')
			__setUnsafe(__modSplineActiveID, 1, player);
	}

	public inline function getPercent(name:String, player:Int):Float {
		final id = percents.getID(name);
		final percs = percents.getUnsafe(id);
		final canonicalName = percents.getName(id) ?? name.toLowerCase();
		if (canonicalName == 'downscroll' && !__hasUnsafeForPlayer(id, player))
			return __getDefaultPercent(canonicalName);
		if (percs != null)
			return percs[player];
		return __getDefaultPercent(canonicalName);
	}

	public inline function addAlias(parent:String, alias:String):Int
		return percents.addAlias(parent, alias);

	public inline function resolvePercentID(name:String):Int
		return percents.getID(name);

	public inline function getPercentByID(id:Int, player:Int):Float
		return __getUnsafe(id, player);

	public inline function setRawValue(name:String, value:Float, player:Int = -1) setPercent(name, value, player);

	public inline function getRawValue(name:String, player:Int) return getPercent(name, player);

	public function resetPercents(player:Int = -1):Void {
		playfield.state.clearPathCache();
		__activeDirty = true;
		for (i in 0...__knownPercentCount) {
			final id = __knownPercentIDs[i];
			final percs = percents.getUnsafe(id);
			if (percs == null)
				continue;

			final value = __getDefaultPercent(__knownPercentNames[i]);
			if (player == -1)
				for (p in 0...percs.length)
					percs[p] = value;
			else if (player >= 0 && player < percs.length)
				percs[player] = value;
		}

		if (__modSplineActiveID != 0)
			__setUnsafe(__modSplineActiveID, 0, player);
	}

	inline private function __getUnsafe(id:Int, player:Int) {
		final percs = percents.getUnsafe(id);

		if (percs != null)
			return percs[player];
		return 0;
	}

	inline private function __hasUnsafe(id:Int):Bool
		return percents.getUnsafe(id) != null;

	inline private function __hasUnsafeForPlayer(id:Int, player:Int):Bool
		return (percents.getUnsafe(id) != null) && id < __explicitPercentPlayers.length
			&& ((__explicitPercentPlayers[id] & __playerMask(player)) != 0);

	inline private function __setUnsafe(id:Int, value:Float, player:Int = -1) {
		var possiblePercs = percents.getUnsafe(id);
		var generate = possiblePercs == null;
		var percs = generate ? __getPercentTemplate() : possiblePercs;

		if (player == -1)
			for (_ in 0...percs.length)
				percs[_] = value;
		else
			percs[player] = value;

		__markExplicit(id, player);

		if (generate)
			percents.setUnsafe(id, percs);
	}

	inline private function __markExplicit(id:Int, player:Int):Void {
		while (__explicitPercentPlayers.length <= id)
			__explicitPercentPlayers.push(0);
		__explicitPercentPlayers[id] = __explicitPercentPlayers[id] | __playerMask(player);
	}

	inline private function __playerMask(player:Int):Int {
		if (player == -1) {
			var mask = 0;
			for (i in 0...Manager.playerCount())
				mask = mask | (1 << i);
			return mask;
		}

		return (player >= 0 && player < 31) ? (1 << player) : 0;
	}

	@:noCompletion
	inline private function __addModifier(name:String, modifier:Modifier) {
		__activeDirty = true;
		modifiers.set(name, modifier);
		@:privateAccess modifier.pf = playfield;

		// update modifier identificators
		if (__idCount > (__sortedIDs.length - 1)) {
			final oldIDs = __sortedIDs.copy();
			__sortedIDs = new Vector<String>(oldIDs.length + 8);

			for (i in 0...oldIDs.length)
				__sortedIDs[i] = oldIDs[i];
		}
		__sortedIDs[__idCount++] = name;

		// update modifier list
		if (__modifierCount > (__sortedModifiers.length - 1)) {
			final oldMods = __sortedModifiers.copy();
			__sortedModifiers = new Vector<Modifier>(oldMods.length + 8);

			for (i in 0...oldMods.length)
				__sortedModifiers[i] = oldMods[i];
		}
		__sortedModifiers[__modifierCount++] = modifier;
	}

	@:noCompletion
	inline private function __getPercentTemplate():Vector<Float> {
		final vector = new Vector<Float>(Manager.playerCount());
		for (i in 0...vector.length)
			vector[i] = 0;
		return vector;
	}

	function __rememberPercent(id:Int, lowerName:String):Void {
		for (i in 0...__knownPercentCount)
			if (__knownPercentIDs[i] == id)
				return;

		if (__knownPercentCount >= __knownPercentIDs.length) {
			final oldIDs = __knownPercentIDs.copy();
			final oldNames = __knownPercentNames.copy();
			__knownPercentIDs = new Vector<Int>(oldIDs.length + 128);
			__knownPercentNames = new Vector<String>(oldNames.length + 128);
			for (i in 0...oldIDs.length) {
				__knownPercentIDs[i] = oldIDs[i];
				__knownPercentNames[i] = oldNames[i];
			}
		}

		__knownPercentIDs[__knownPercentCount] = id;
		__knownPercentNames[__knownPercentCount] = lowerName;
		__knownPercentCount++;
	}

	function __getDefaultPercent(name:String):Float {
		return switch (name) {
			case 'middlescroll': Manager.middleScroll() ? 1 : 0;
			case 'middlescrollalpha': 0.35;
			case 'downscroll': Manager.downscroll() ? 1 : 0;
			case 'xmod' | 'scale' | 'scalex' | 'scaley' | 'alpha' | 'notealpha' | 'receptoralpha' | 'holdalpha' | 'wavemult'
				| 'notescale' | 'notescalex' | 'notescaley' | 'holdscale' | 'holdscalex' | 'holdscaley'
				| 'receptorscale' | 'receptorscalex' | 'receptorscaley' | 'perspectivestrength'
				| 'swayspeed' | 'vibratespeed':
				1;
			case 'cmod' | 'mmod':
				-1;
			case 'blinkspeed':
				10;
			case 'blinkduty':
				0.5;
			case 'randomvanishstart':
				80;
			case 'randomvanishend':
				160;
			case 'expandperiod' | 'tanexpandperiod':
				3;
			case 'expandmin' | 'tanexpandmin' | 'pulsemin':
				0.75;
			case 'expandmax' | 'tanexpandmax':
				1.75;
			case 'pulsemax':
				1.25;
			case 'pulsespeed':
				1;
			case 'swayperiod' | 'tangentlimit' | 'distancescalemax':
				4;
			case 'distancescalerange':
				640;
			case 'distancescalemin':
				0.05;
			case 'shrinktomin':
				0.01;
			case 'shrinktomax':
				8;
			case 'vibratefrequency':
				30;
			case 'boomerangheight':
				1;
			case 'snapxinterval' | 'snapyinterval' | 'snapzinterval':
				64;
			case 'beatspeed' | 'beatxspeed' | 'beatyspeed' | 'beatzspeed':
				1;
			case 'bumpymult' | 'bumpyxmult' | 'bumpyymult' | 'bumpyzmult'
				| 'bumpyanglemult' | 'bumpyanglexmult' | 'bumpyangleymult' | 'bumpyanglezmult':
				1;
			case 'suddenstart' | 'hiddenstart':
				5;
			case 'suddenend' | 'hiddenend':
				3;
			case 'suddenglow' | 'hiddenglow':
				1;
			case 'spawntime':
				Config.DEFAULT_SPAWN_TIME_MS;
			case 'carouselstart' | 'carouselend':
				Math.NaN;
			default:
				if (__isXmodLane(name) || __isScaleLane(name) || __isAlphaLane(name) || __isDirectAlphaLane(name)
					|| __isNegativeSpeedLane(name) || __isBumpyMultLane(name))
					__isNegativeSpeedLane(name) ? -1 : 1;
				else
					0;
		}
	}

	inline function __isXmodLane(name:String):Bool
		return name.length > 4 && name.indexOf('xmod') == 0 && __isUnsignedInt(name.substr(4));

	inline function __isNegativeSpeedLane(name:String):Bool
		return name.length > 4 && (name.indexOf('cmod') == 0 || name.indexOf('mmod') == 0) && __isUnsignedInt(name.substr(4));

	function __isScaleLane(name:String):Bool {
		if (name.indexOf('scale') != 0)
			return false;

		var suffix = name.substr(5);
		if (suffix.length == 0)
			return false;
		if (suffix.charAt(0) == 'x' || suffix.charAt(0) == 'y')
			suffix = suffix.substr(1);
		return suffix.length > 0 && __isUnsignedInt(suffix);
	}

	inline function __isAlphaLane(name:String):Bool
		return name.length > 5 && name.indexOf('alpha') == 0 && __isUnsignedInt(name.substr(5));

	function __isDirectAlphaLane(name:String):Bool {
		for (prefix in ['notealpha', 'receptoralpha', 'holdalpha'])
			if (name.length > prefix.length && name.indexOf(prefix) == 0 && __isUnsignedInt(name.substr(prefix.length)))
				return true;
		return false;
	}

	function __isBumpyMultLane(name:String):Bool {
		if (name.indexOf('bumpy') != 0 || name.length <= 9)
			return false;
		if (name.lastIndexOf('mult') != name.length - 4)
			return false;

		var middle = name.substr(5, name.length - 9);
		if (middle.indexOf('angle') == 0)
			middle = middle.substr(5);
		if (middle.length > 0 && (middle.charAt(0) == 'x' || middle.charAt(0) == 'y' || middle.charAt(0) == 'z'))
			middle = middle.substr(1);
		return middle.length > 0 && __isUnsignedInt(middle);
	}

	function __isUnsignedInt(value:String):Bool {
		for (i in 0...value.length) {
			final c = StringTools.unsafeCodeAt(value, i);
			if (c < 48 || c > 57)
				return false;
		}
		return value.length > 0;
	}
}
