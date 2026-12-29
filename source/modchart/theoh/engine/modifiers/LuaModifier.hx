package modchart.theoh.engine.modifiers;

import modchart.theoh.backend.core.ModifierParameters;
import modchart.theoh.backend.core.TransformMode;
import modchart.theoh.backend.core.VisualParameters;
import modchart.theoh.backend.math.Vector3;
import modchart.theoh.engine.PlayField;
import openfl.geom.Vector3D;
import psychlua.backend.FunkinLua;
import psychlua.backend.LuaUtils;

using StringTools;

/**
 * Modifier backed by callbacks inside the owning FunkinLua script.
 *
 * Lua can either mutate the incoming `pos` / `visuals` objects and return them,
 * or return a table like `{x = pos.x + 10, y = pos.y, z = pos.z}`.
 */
class LuaModifier extends Modifier {
	static final visualFields:Array<String> = ['scaleX', 'scaleY', 'alpha', 'glow', 'glowR', 'glowG', 'glowB', 'angleX', 'angleY', 'angleZ',
		'fieldAngleX', 'fieldAngleY', 'fieldAngleZ', 'skewX', 'skewY', 'holdDirection', 'holdAngle', 'holdWidth', 'holdSection',
		'planeXX', 'planeXY', 'planeXZ', 'planeYX', 'planeYY', 'planeYZ'];
	public var modifierName(default, null):String;
	public var funk(default, null):FunkinLua;
	public var renderCallback:String;
	public var visualsCallback:String;
	public var shouldRunCallback:String;
	public var allowStraightHoldsCallback:String;
	public var transformModeValue:TransformMode = TransformMode.ALL;
	public var alwaysRun:Bool = false;
	public var nullSafety:Bool = true;
	public var allowStraightHoldsValue:Bool = true;
	public var valueNames:Array<String> = [];

	var __skipRender:Bool = false;
	var __skipVisuals:Bool = false;
	var __skipShouldRun:Bool = false;
	var __skipStraightHolds:Bool = false;
	var __luaPos:Dynamic = {x: 0.0, y: 0.0, z: 0.0, w: 0.0};
	var __luaParams:Dynamic = {};
	var __luaVisuals:Dynamic = {};
	var __renderCallArgs:Array<Dynamic>;
	var __visualCallArgs:Array<Dynamic>;
	var chartRelativeTimes:Bool = false;

	public static function usesChartRelativeClock(funk:FunkinLua):Bool {
		if (funk == null || funk.modFolder != 'In The Galaxy Port') return false;
		final path = funk.scriptName.replace('\\', '/').toLowerCase();
		return path.endsWith('/data/peace/peace modchart.lua') || path.endsWith('/data/destiny/destiny modchart.lua');
	}

	public function new(pf:PlayField, modifierName:String, funk:FunkinLua, ?options:Dynamic) {
		super(pf);

		this.modifierName = modifierName;
		this.funk = funk;
		chartRelativeTimes = usesChartRelativeClock(funk)
			&& (modifierName == 'peacemotion' || modifierName == 'peaceechomotion' || modifierName == 'destinymotion');
		__renderCallArgs = [__luaPos, __luaParams, modifierName];
		__visualCallArgs = [__luaVisuals, __luaParams, modifierName];

		if (Std.isOfType(options, String)) {
			renderCallback = Std.string(options);
		} else {
			renderCallback = readString(options, ['render', 'getPos', 'pos', 'func'], modifierName + 'Render');
			visualsCallback = readString(options, ['visuals', 'getVisuals', 'visual'], modifierName + 'Visuals');
			shouldRunCallback = readString(options, ['shouldRun', 'active', 'enabled'], modifierName + 'ShouldRun');
			allowStraightHoldsCallback = readString(options, ['allowOnStraightHoldsFunc', 'allowStraightHoldsFunc'], null);
			alwaysRun = readBool(options, ['alwaysRun', 'forceRun'], false);
			nullSafety = readBool(options, ['nullSafety', 'safe'], true);
			allowStraightHoldsValue = readBool(options, ['allowOnStraightHolds', 'allowStraightHolds'], true);
			transformModeValue = readTransformMode(readDynamic(options, ['transformMode', 'mode', 'target']), TransformMode.ALL);
			final rawValues:Dynamic = readDynamic(options, ['values', 'valueNames', 'params']);
			if (Std.isOfType(rawValues, Array)) {
				for (value in (cast rawValues:Array<Dynamic>)) {
					final valueName = Std.string(value).trim();
					if (valueName.length > 0 && !valueNames.contains(valueName))
						valueNames.push(valueName);
				}
			}
		}
	}

	override public function transformMode():TransformMode
		return transformModeValue;

	override public function allowOnStraightHolds():Bool {
		if (__skipStraightHolds || allowStraightHoldsCallback == null || funk.isKnownMissingHook(allowStraightHoldsCallback))
			return allowStraightHoldsValue;

		final ret:Dynamic = funk.call(allowStraightHoldsCallback, [modifierName]);
		if (isContinue(ret))
			return allowStraightHoldsValue;

		if (Std.isOfType(ret, Bool))
			return cast ret;

		__skipStraightHolds = true;
		return allowStraightHoldsValue;
	}

	override public function shouldRun(params:ModifierParameters):Bool {
		if (alwaysRun)
			return true;

		if (!__skipShouldRun && shouldRunCallback != null && !funk.isKnownMissingHook(shouldRunCallback)) {
			final ret:Dynamic = funk.call(shouldRunCallback, [copyParams(params, {}), modifierName]);
			if (!isContinue(ret)) {
				if (Std.isOfType(ret, Bool))
					return cast ret;
				if (Std.isOfType(ret, Float) || Std.isOfType(ret, Int))
					return toFloat(ret) != 0;

				__skipShouldRun = true;
			}
		}

		return getPercent(modifierName, params.player) != 0;
	}

	override public function render(position:Vector3, params:ModifierParameters):Vector3 {
		if (__skipRender || renderCallback == null || funk.isKnownMissingHook(renderCallback))
			return position;

		// llua.Convert cannot serialize Vector3D/class instances. Always bridge
		// through a plain object; otherwise Lua receives nil and repeated path
		// samples can flood the Lua stack with native errors.
		final luaPos:Dynamic = nullSafety ? {} : __luaPos;
		luaPos.x = position.x;
		luaPos.y = position.y;
		luaPos.z = position.z;
		luaPos.w = position.w;
		final luaParams = copyParams(params, nullSafety ? {} : __luaParams);
		final ret:Dynamic = nullSafety ? funk.call(renderCallback, [luaPos, luaParams, modifierName])
			: funk.callModifierPosition(renderCallback, __renderCallArgs, position);

		if (isContinue(ret))
			return position;

		final resolved = vectorFromDynamic(ret, position);
		if (resolved == null) {
			if (nullSafety) {
				trace('[FunkinModchart::LuaModifier] Failed to parse render return for "' + modifierName + '". Disabling render callback.');
				__skipRender = true;
			}
			return position;
		}

		return resolved;
	}

	override public function visuals(data:VisualParameters, params:ModifierParameters):VisualParameters {
		if (__skipVisuals || visualsCallback == null || funk.isKnownMissingHook(visualsCallback))
			return data;

		final luaData:Dynamic = nullSafety ? {} : __luaVisuals;
		copyVisuals(data, luaData);
		final luaParams = copyParams(params, nullSafety ? {} : __luaParams);
		if (!nullSafety) {
			funk.callModifierVisuals(visualsCallback, __visualCallArgs, data, visualFields);
			return data;
		}
		final ret:Dynamic = funk.call(visualsCallback, [luaData, luaParams, modifierName]);

		if (isContinue(ret))
			return data;

		final resolved = visualsFromDynamic(ret, data);
		if (resolved == null) {
			if (nullSafety) {
				trace('[FunkinModchart::LuaModifier] Failed to parse visuals return for "' + modifierName + '". Disabling visuals callback.');
				__skipVisuals = true;
			}
			return data;
		}

		return resolved;
	}

	inline function copyParams(params:ModifierParameters, target:Dynamic):Dynamic {
		target.songTime = chartRelativeTimes ? params.songTime - backend.ClientPrefs.data.noteOffset : params.songTime;
		target.hitTime = params.hitTime;
		target.distance = params.distance;
		target.sourceTime = params.sourceTime;
		target.strumTime = params.strumTime;
		target.sampleTime = params.sampleTime;
		if (chartRelativeTimes && params.isTapArrow) {
			final offset = backend.ClientPrefs.data.noteOffset;
			target.sourceTime = params.sourceTime - offset;
			target.strumTime = params.strumTime - offset;
			target.sampleTime = params.sampleTime - offset;
		}
		target.isPath = params.isPath;
		target.curBeat = params.curBeat;
		target.lane = params.lane;
		target.player = params.player;
		target.isTapArrow = params.isTapArrow;
		target.straightHolds = params.straightHolds;
		target.isHoldBody = params.isHoldBody;
		target.percent = getPercent(modifierName, params.player);
		for (valueName in valueNames)
			Reflect.setField(target, valueName, getPercent(valueName, params.player));
		return target;
	}

	static inline function copyVisuals(data:VisualParameters, target:Dynamic):Void {
		target.scaleX = data.scaleX;
		target.scaleY = data.scaleY;
		target.alpha = data.alpha;
		target.glow = data.glow;
		target.glowR = data.glowR;
		target.glowG = data.glowG;
		target.glowB = data.glowB;
		target.angleX = data.angleX;
		target.angleY = data.angleY;
		target.angleZ = data.angleZ;
		target.fieldAngleX = data.fieldAngleX;
		target.fieldAngleY = data.fieldAngleY;
		target.fieldAngleZ = data.fieldAngleZ;
		target.skewX = data.skewX;
		target.skewY = data.skewY;
		target.holdDirection = data.holdDirection;
		target.holdAngle = data.holdAngle;
		target.holdWidth = data.holdWidth;
		target.holdSection = data.holdSection;
		target.planeXX = data.planeXX;
		target.planeXY = data.planeXY;
		target.planeXZ = data.planeXZ;
		target.planeYX = data.planeYX;
		target.planeYY = data.planeYY;
		target.planeYZ = data.planeYZ;
	}

	static function vectorFromDynamic(value:Dynamic, fallback:Vector3):Null<Vector3> {
		if (value == null)
			return fallback;
		if (Std.isOfType(value, Vector3D))
			return cast value;

		if (Std.isOfType(value, Array)) {
			final arr:Array<Dynamic> = cast value;
			return new Vector3(
				toFloat(arr.length > 0 ? arr[0] : null, fallback.x),
				toFloat(arr.length > 1 ? arr[1] : null, fallback.y),
				toFloat(arr.length > 2 ? arr[2] : null, fallback.z),
				toFloat(arr.length > 3 ? arr[3] : null, fallback.w)
			);
		}

		if (Reflect.hasField(value, 'x') || Reflect.hasField(value, 'y') || Reflect.hasField(value, 'z')) {
			fallback.x = toFloat(Reflect.field(value, 'x'), fallback.x);
			fallback.y = toFloat(Reflect.field(value, 'y'), fallback.y);
			fallback.z = toFloat(Reflect.field(value, 'z'), fallback.z);
			fallback.w = toFloat(Reflect.field(value, 'w'), fallback.w);
			return fallback;
		}

		return null;
	}

	static function visualsFromDynamic(value:Dynamic, fallback:VisualParameters):Null<VisualParameters> {
		if (value == null)
			return fallback;

		var copied = false;
		for (field in visualFields) {
			final fieldValue = Reflect.field(value, field);
			if (fieldValue == null && !Reflect.hasField(value, field))
				continue;
			if (fieldValue != null) {
				if (Std.isOfType(fieldValue, Float) || Std.isOfType(fieldValue, Int))
					Reflect.setField(fallback, field, fieldValue);
				else
					Reflect.setField(fallback, field, toFloat(fieldValue, Reflect.field(fallback, field)));
			}
			copied = true;
		}

		return copied || Reflect.fields(value).length > 0 ? fallback : null;
	}

	static function readDynamic(options:Dynamic, names:Array<String>):Dynamic {
		if (options == null || Std.isOfType(options, String))
			return null;
		for (name in names) {
			if (Reflect.hasField(options, name))
				return Reflect.field(options, name);
		}
		return null;
	}

	static function readString(options:Dynamic, names:Array<String>, fallback:Null<String>):Null<String> {
		final value = readDynamic(options, names);
		if (value == null)
			return fallback;
		final text = Std.string(value).trim();
		return text.length > 0 ? text : fallback;
	}

	static function readBool(options:Dynamic, names:Array<String>, fallback:Bool):Bool {
		final value = readDynamic(options, names);
		if (value == null)
			return fallback;
		if (Std.isOfType(value, Bool))
			return cast value;
		final text = Std.string(value).toLowerCase().trim();
		return text == 'true' || text == '1' || text == 'yes' || text == 'on';
	}

	static function readTransformMode(value:Dynamic, fallback:TransformMode):TransformMode {
		if (value == null)
			return fallback;
		if (Std.isOfType(value, Int) || Std.isOfType(value, Float))
			return cast Std.int(value);

		var out:Int = 0;
		final parts = Std.string(value).toLowerCase().replace('|', ',').replace('+', ',').split(',');
		for (part in parts) {
			switch (part.trim()) {
				case 'all':
					out |= TransformMode.ALL;
				case 'field':
					out |= TransformMode.FIELD;
				case 'note', 'notes':
					out |= TransformMode.NOTE;
				case 'receptor', 'receptors', 'strum', 'strums':
					out |= TransformMode.RECEPTOR;
				case 'splash', 'splashes':
					out |= TransformMode.SPLASH;
				case 'none':
					out |= TransformMode.NONE;
			}
		}
		return out != 0 ? cast out : fallback;
	}

	static inline function isContinue(value:Dynamic):Bool {
		return Std.isOfType(value, String) && (cast value:String) == LuaUtils.Function_Continue;
	}

	static function toFloat(value:Dynamic, fallback:Float = 0):Float {
		if (value == null)
			return fallback;
		if (Std.isOfType(value, Float) || Std.isOfType(value, Int))
			return value;
		final parsed = Std.parseFloat(Std.string(value));
		return Math.isNaN(parsed) ? fallback : parsed;
	}
}
