package modchart.engine.modifiers.list;

import flixel.math.FlxMath;
import modchart.backend.core.ModifierParameters;
import modchart.backend.util.ModchartUtil;

// Default modifier
// Handles scroll speed, scroll angle and reverse modifiers
class Reverse extends Modifier {
	public static inline var DEFAULT_SPAWN_TIME:Float = Config.DEFAULT_SPAWN_TIME_MS;

	// Pre-computed hashed IDs for all lane-specific percent keys. Avoids Std.string(lane) allocation in hot path.
	var _splitID:Int;
	var _alternateID:Int;
	var _crossID:Int;
	var _reverseID:Int;
	var _downscrollID:Int;
	var _reverseIDs:Array<Int>;
	var _unboundedReverseID:Int;
	var _centeredID:Int;
	var _xmodID:Int;
	var _cmodID:Int;
	var _mmodID:Int;
	var _randomSpeedID:Int;
	var _xmodIDs:Array<Int>;
	var _cmodIDs:Array<Int>;
	var _mmodIDs:Array<Int>;
	var _scrollAngleXID:Int;
	var _scrollAngleYID:Int;
	var _scrollAngleZID:Int;
	var _scrollAngleXIDs:Array<Int>;
	var _scrollAngleYIDs:Array<Int>;
	var _scrollAngleZIDs:Array<Int>;
	var _curvedScrollPeriodID:Int;
	var _curvedScrollXID:Int;
	var _curvedScrollYID:Int;
	var _curvedScrollZID:Int;
	var _spawnTimeID:Int;
	var _boomerangID:Int;
	var _boomerangHeightID:Int;
	var _expandID:Int;
	var _expandSpeedID:Int;
	var _expandPeriodID:Int;
	var _expandOffsetID:Int;
	var _expandMinID:Int;
	var _expandMaxID:Int;
	var _tanExpandID:Int;
	var _tanExpandSpeedID:Int;
	var _tanExpandPeriodID:Int;
	var _tanExpandOffsetID:Int;
	var _tanExpandMinID:Int;
	var _tanExpandMaxID:Int;
	var _curvedScrollXIDs:Array<Int>;
	var _curvedScrollYIDs:Array<Int>;
	var _curvedScrollZIDs:Array<Int>;
	var _boomerangIDs:Array<Int>;
	var _expandIDs:Array<Int>;
	var _tanExpandIDs:Array<Int>;
	final _scrollRotation:Vector3 = new Vector3();

	public function new(pf) {
		super(pf);

		setPercent('xmod', 1, -1);
		setPercent('cmod', -1, -1);
		setPercent('mmod', -1, -1);
		setPercent('boomerangHeight', 1, -1);
		setPercent('expandPeriod', 3, -1);
		setPercent('expandMin', 0.75, -1);
		setPercent('expandMax', 1.75, -1);
		setPercent('tanExpandPeriod', 3, -1);
		setPercent('tanExpandMin', 0.75, -1);
		setPercent('tanExpandMax', 1.75, -1);

		final maxKeys = 16;
		_splitID = findID('split');
		_alternateID = findID('alternate');
		_crossID = findID('cross');
		_reverseID = findID('reverse');
		_downscrollID = findID('downscroll');
		_unboundedReverseID = findID('unboundedReverse');
		_centeredID = findID('centered');
		_xmodID = findID('xmod');
		_cmodID = findID('cmod');
		_mmodID = findID('mmod');
		_randomSpeedID = findID('randomspeed');
		_scrollAngleXID = findID('scrollAngleX');
		_scrollAngleYID = findID('scrollAngleY');
		_scrollAngleZID = findID('scrollAngleZ');
		_curvedScrollPeriodID = findID('curvedScrollPeriod');
		_curvedScrollXID = findID('curvedScrollX');
		_curvedScrollYID = findID('curvedScrollY');
		_curvedScrollZID = findID('curvedScrollZ');
		_spawnTimeID = findID('spawnTime');
		_boomerangID = findID('boomerang');
		_boomerangHeightID = findID('boomerangHeight');
		_expandID = findID('expand');
		_expandSpeedID = findID('expandSpeed');
		_expandPeriodID = findID('expandPeriod');
		_expandOffsetID = findID('expandOffset');
		_expandMinID = findID('expandMin');
		_expandMaxID = findID('expandMax');
		_tanExpandID = findID('tanExpand');
		_tanExpandSpeedID = findID('tanExpandSpeed');
		_tanExpandPeriodID = findID('tanExpandPeriod');
		_tanExpandOffsetID = findID('tanExpandOffset');
		_tanExpandMinID = findID('tanExpandMin');
		_tanExpandMaxID = findID('tanExpandMax');

		_reverseIDs = [for (i in 0...maxKeys) findID('reverse' + i)];
		_xmodIDs = [for (i in 0...maxKeys) findID('xmod' + i)];
		_cmodIDs = [for (i in 0...maxKeys) findID('cmod' + i)];
		_mmodIDs = [for (i in 0...maxKeys) findID('mmod' + i)];
		for (id in _cmodIDs)
			setUnsafe(id, -1, -1);
		for (id in _mmodIDs)
			setUnsafe(id, -1, -1);
		_scrollAngleXIDs = [for (i in 0...maxKeys) findID('scrollAngleX' + i)];
		_scrollAngleYIDs = [for (i in 0...maxKeys) findID('scrollAngleY' + i)];
		_scrollAngleZIDs = [for (i in 0...maxKeys) findID('scrollAngleZ' + i)];
		_curvedScrollXIDs = [for (i in 0...maxKeys) findID('curvedScrollX' + i)];
		_curvedScrollYIDs = [for (i in 0...maxKeys) findID('curvedScrollY' + i)];
		_curvedScrollZIDs = [for (i in 0...maxKeys) findID('curvedScrollZ' + i)];
		_boomerangIDs = [for (i in 0...maxKeys) findID('boomerang' + i)];
		_expandIDs = [for (i in 0...maxKeys) findID('expand' + i)];
		_tanExpandIDs = [for (i in 0...maxKeys) findID('tanExpand' + i)];
	}

	public inline function getSpawnTime(player:Int = 0):Float {
		final value = getUnsafe(_spawnTimeID, player);
		return value > 0 ? value : Adapter.instance.getSpawnWindow();
	}

	public function getReverseValue(dir:Int, player:Int) {
		var kNum = getKeyCount(player);
		final lane = getLaneSlot(dir, _reverseIDs.length);
		var val:Float = 0;
		if (dir >= Math.floor(kNum * 0.5))
			val = val + getUnsafe(_splitID, player);

		if ((dir % 2) == 1)
			val = val + getUnsafe(_alternateID, player);

		var first = kNum * 0.25;
		var last = kNum - 1 - first;

		if (dir >= first && dir <= last)
			val = val + getUnsafe(_crossID, player);

		val = val + getUnsafeLaneAdd(_reverseID, _reverseIDs[lane], player);

		if (getUnsafe(_unboundedReverseID, player) == 0) {
			val %= 2;
			if (val > 1)
				val = 2 - val;
		}

		var downscroll = hasUnsafeForPlayer(_downscrollID, player)
			? FlxMath.bound(getUnsafe(_downscrollID, player), 0, 1) : (Adapter.instance.getDownscroll() ? 1 : 0);
		return downscroll + (1 - 2 * downscroll) * val;
	}

	override public function render(curPos:Vector3, params:ModifierParameters) {
		var player = params.player;
		var initialY = Adapter.instance.getDefaultReceptorY(params.lane, player) + ARROW_SIZEDIV2;
		var reversePerc = getReverseValue(params.lane, player);
		var shift = FlxMath.lerp(initialY, HEIGHT - initialY, reversePerc);

		var centerPercent = getUnsafe(_centeredID, params.player);
		shift = FlxMath.lerp(shift, (HEIGHT * 0.5) - ARROW_SIZEDIV2, centerPercent);

		var distance = getVisualDistance(params);
		final spawnTime = getSpawnTime(player);
		if (spawnTime > 0)
			distance = distance < 0 ? Math.max(distance, -spawnTime) : Math.min(distance, spawnTime);

		final lane = getLaneSlot(params.lane, _cmodIDs.length);
		var scrollSpeed = getUnsafe(_cmodIDs[lane], player);
		if (scrollSpeed < 0)
			scrollSpeed = getUnsafe(_cmodID, player);
		if (scrollSpeed < 0)
			scrollSpeed = Adapter.instance.getCurrentScrollSpeed();
		var maxSpeed = getUnsafe(_mmodIDs[lane], player);
		if (maxSpeed < 0)
			maxSpeed = getUnsafe(_mmodID, player);
		if (maxSpeed >= 0)
			scrollSpeed = Math.min(scrollSpeed, maxSpeed);
		distance *= scrollSpeed;

		final boomerang = getUnsafeLaneAdd(_boomerangID, _boomerangIDs[lane], player);
		if (boomerang != 0) {
			final height = Math.max(0.01, getUnsafe(_boomerangHeightID, player));
			final curved = (-distance * distance / (HEIGHT * height)) + (1.5 * distance);
			distance = FlxMath.lerp(distance, curved, boomerang);
		}

		final expand = getUnsafeLaneAdd(_expandID, _expandIDs[lane], player);
		if (expand != 0) {
			final frequency = Math.max(0, getUnsafe(_expandPeriodID, player)) * (1 + getUnsafe(_expandSpeedID, player));
			final wave = (cos(params.songTime * 0.001 * frequency + getUnsafe(_expandOffsetID, player)) + 1) * 0.5;
			final multiplier = FlxMath.lerp(getUnsafe(_expandMinID, player), getUnsafe(_expandMaxID, player), wave);
			distance *= FlxMath.lerp(1, multiplier, expand);
		}

		final tanExpand = getUnsafeLaneAdd(_tanExpandID, _tanExpandIDs[lane], player);
		if (tanExpand != 0) {
			final frequency = Math.max(0, getUnsafe(_tanExpandPeriodID, player)) * (1 + getUnsafe(_tanExpandSpeedID, player));
			final tangent = ModchartUtil.clamp(tan(params.songTime * 0.001 * frequency + getUnsafe(_tanExpandOffsetID, player)), -4, 4);
			final wave = (tangent + 4) * 0.125;
			final multiplier = FlxMath.lerp(getUnsafe(_tanExpandMinID, player), getUnsafe(_tanExpandMaxID, player), wave);
			distance *= FlxMath.lerp(1, multiplier, tanExpand);
		}

		// Reuse curPos as a scroll accumulator to avoid allocating a new Vector3.
		// Save original x/z, then use them as the scroll start (0,lerped,0).
		var origX = curPos.x;
		var origZ = curPos.z;
		curPos.x = 0;
		curPos.y = FlxMath.lerp(distance, -distance, reversePerc);
		curPos.z = 0;

		applyScrollMods(curPos, params);

		curPos.x = origX + curPos.x;
		curPos.y = shift + curPos.y;
		curPos.z = origZ + curPos.z;

		return curPos;
	}

	// Modifies scroll in-place
	function applyScrollMods(scroll:Vector3, params:ModifierParameters) {
		var player = params.player;
		var lane = getLaneSlot(params.lane, _xmodIDs.length);
		var angleX = 0.;
		var angleY = 0.;
		var angleZ = 0.;

		// Speed (no string allocation)
		scroll.y = scroll.y * getUnsafeLaneMultiply(_xmodID, _xmodIDs[lane], player);

		final randomSpeed = Math.max(0, getUnsafe(_randomSpeedID, player));
		if (randomSpeed > 0 && params.distance > 0)
		{
			final randomOffset = (__stableRandom(params.sourceTime, lane, player) * 2) - 1;
			final randomMultiplier = Math.max(0.05, 1 + (randomOffset * randomSpeed));
			scroll.y *= randomMultiplier;
		}

		// Main
		angleX = angleX + getUnsafeLaneAdd(_scrollAngleXID, _scrollAngleXIDs[lane], player);
		angleY = angleY + getUnsafeLaneAdd(_scrollAngleYID, _scrollAngleYIDs[lane], player);
		angleZ = angleZ + getUnsafeLaneAdd(_scrollAngleZID, _scrollAngleZIDs[lane], player);

		// Curved
		final shiftCurved:Float = params.distance * 0.25 * (1 + getUnsafe(_curvedScrollPeriodID, player));

		angleX = angleX + shiftCurved * getUnsafeLaneAdd(_curvedScrollXID, _curvedScrollXIDs[lane], player);
		angleY = angleY + shiftCurved * getUnsafeLaneAdd(_curvedScrollYID, _curvedScrollYIDs[lane], player);
		angleZ = angleZ + shiftCurved * getUnsafeLaneAdd(_curvedScrollZID, _curvedScrollZIDs[lane], player);

		// angleY doesnt do anything if angleX and angleZ are disabled
		if (angleX == 0 && angleZ == 0)
			return;

		var rotated = ModchartUtil.rotate3DVectorInto(scroll, angleX, angleY, angleZ, _scrollRotation);
		scroll.x = rotated.x;
		scroll.y = rotated.y;
		scroll.z = rotated.z;
	}

	inline function __stableRandom(sourceTime:Float, lane:Int, player:Int):Float {
		final seed = (sourceTime * 0.001 * 12.9898) + (lane * 78.233) + (player * 37.719);
		return Math.abs(sin(seed) * 43758.5453123) % 1;
	}

	override public function shouldRun(params:ModifierParameters):Bool
		return true;
}
