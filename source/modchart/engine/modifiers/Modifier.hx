package modchart.engine.modifiers;

import flixel.FlxG;
import haxe.ds.StringMap;
import modchart.Manager;
import modchart.backend.core.ModifierParameters;
import modchart.backend.core.VisualParameters;
import modchart.backend.core.TransformMode;
import modchart.engine.PlayField;

using StringTools;

#if !openfl_debug
@:fileXml('tags="haxe,release"')
@:noDebug
#end
class Modifier {
	private var pf:PlayField;
	private var __valueIDs:StringMap<Int> = new StringMap();

	public function new(pf:PlayField) {
		this.pf = pf;
	}

	public function render(curPos:Vector3, params:ModifierParameters) {
		return curPos;
	}

	public function visuals(data:VisualParameters, params:ModifierParameters):VisualParameters {
		return data;
	}

	public function transformMode():TransformMode
		return TransformMode.ALL;

	public function shouldRun(params:ModifierParameters):Bool
		return false;

	/** Coarse per-frame gate. Scripted/dynamic modifiers stay active by default. */
	public function isActive(player:Int):Bool
		return true;

	public inline function supportsMode(mode:TransformMode):Bool {
		final myMode = transformMode();
		return myMode == TransformMode.ALL || mode == TransformMode.ALL || myMode.has(mode);
	}

	public function allowOnStraightHolds():Bool
		return true;

	public inline function findID(name:String):Int {
		return pf.modifiers.percents.getID(name);
	}

	public inline function getUnsafe(id:Int, player:Int)
		return @:privateAccess pf.modifiers.__getUnsafe(id, player);

	public inline function hasUnsafe(id:Int)
		return @:privateAccess pf.modifiers.__hasUnsafe(id);

	public inline function hasUnsafeForPlayer(id:Int, player:Int)
		return @:privateAccess pf.modifiers.__hasUnsafeForPlayer(id, player);

	public inline function getUnsafeLaneOverride(globalID:Int, laneID:Int, player:Int):Float
		return hasUnsafeForPlayer(laneID, player) ? getUnsafe(laneID, player) : getUnsafe(globalID, player);

	public inline function getUnsafeLaneAdd(globalID:Int, laneID:Int, player:Int):Float
		return getUnsafe(globalID, player) + (hasUnsafeForPlayer(laneID, player) ? getUnsafe(laneID, player) : 0);

	public inline function getUnsafeLaneMultiply(globalID:Int, laneID:Int, player:Int):Float
		return getUnsafe(globalID, player) * (hasUnsafeForPlayer(laneID, player) ? getUnsafe(laneID, player) : 1);

	public inline function setUnsafe(id:Int, value:Float, player:Int = -1)
		return @:privateAccess pf.modifiers.__setUnsafe(id, value, player);

	public inline function setPercent(name:String, value:Float, player:Int = -1) {
		pf.setPercent(name, value, player);
	}

	public inline function getPercent(name:String, player:Int):Float {
		var id = __valueIDs.get(name);
		if (id == null) {
			id = findID(name);
			__valueIDs.set(name, id);
		}
		return getUnsafe(id, player);
	}

	private inline function getKeyCount(player:Int = 0):Int {
		return Adapter.instance.getKeyCount(player);
	}

	private inline function getPlayerCount():Int {
		return Adapter.instance.getPlayerCount();
	}

	private inline function getLaneSlot(lane:Int, max:Int):Int {
		if (max <= 1 || lane <= 0)
			return 0;
		if (lane >= max)
			return lane % max;
		return lane;
	}

	// Helpers Functions
	private inline function getVisualDistance(params:ModifierParameters):Float {
		var distance = params.distance;
		if (distance <= 0) return distance;
		final noteTime = params.songTime + distance;
		final stopLength = getPercent('scrollStopLength', params.player);
		if (stopLength > 0) {
			final start = getPercent('scrollStopStart', params.player);
			distance -= Math.max(0, Math.min(noteTime, start + stopLength) - Math.max(params.songTime, start));
		}
		final slowLength = getPercent('scrollSlowLength', params.player);
		if (slowLength > 0) {
			final start = getPercent('scrollSlowStart', params.player);
			final rate = Math.max(0, Math.min(1, getPercent('scrollSlowRate', params.player)));
			distance -= Math.max(0, Math.min(noteTime, start + slowLength) - Math.max(params.songTime, start)) * (1 - rate);
		}
		return distance;
	}

	private inline function getScrollSpeed():Float
		return Adapter.instance.getCurrentScrollSpeed();

	public inline function getFieldCenterX(player:Int):Float {
		final lastLane = Std.int(Math.max(0, getKeyCount(player) - 1));
		return (getReceptorX(0, player) + getReceptorX(lastLane, player)) * 0.5 + ARROW_SIZEDIV2;
	}

	public inline function getReceptorY(lane:Int, player:Int)
		return Adapter.instance.getDefaultReceptorY(lane, player);

	public inline function getReceptorX(lane:Int, player:Int)
		return Adapter.instance.getDefaultReceptorX(lane, player);

	private var WIDTH(get, never):Float;
	private var HEIGHT(get, never):Float;
	private var ARROW_SIZE(get, never):Float;
	private var ARROW_SIZEDIV2(get, never):Float;

	private inline function get_WIDTH():Float
		return FlxG.width;

	private inline function get_HEIGHT():Float
		return FlxG.height;

	private inline function get_ARROW_SIZE():Float
		return Manager.ARROW_SIZE;

	private inline function get_ARROW_SIZEDIV2():Float
		return Manager.ARROW_SIZEDIV2;

	private inline function sin(rad:Float):Float
		return ModchartUtil.sin(rad);

	private inline function cos(rad:Float):Float
		return ModchartUtil.cos(rad);

	private inline function tan(rad:Float):Float
		return ModchartUtil.tan(rad);

	public function toString():String {
		var classn:String = Type.getClassName(Type.getClass(this));
		classn = classn.substring(classn.lastIndexOf('.') + 1);
		return 'Modifier[$classn]';
	}
}
