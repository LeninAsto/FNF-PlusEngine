package modchart.theoh.engine.modifiers.list;

import flixel.math.FlxAngle;
import modchart.theoh.backend.core.ModifierParameters;
import modchart.theoh.backend.core.VisualParameters;
import modchart.theoh.backend.core.TransformMode;

class Skew extends Modifier {
	var xID = 0;
	var yID = 0;
	var noteSkewID = 0;
	var noteSkewXID = 0;
	var noteSkewYID = 0;
	var fieldXID = 0;
	var fieldYID = 0;

	// Per-lane IDs to avoid Std.string(lane) allocations in hot path
	var xLaneIDs:Array<Int>;
	var yLaneIDs:Array<Int>;
	var noteSkewLaneIDs:Array<Int>;
	var noteSkewXLaneIDs:Array<Int>;
	var noteSkewYLaneIDs:Array<Int>;

	public function new(pf) {
		super(pf);

		xID = findID('skewX');
		yID = findID('skewY');
		noteSkewID = findID('noteSkew');
		noteSkewXID = findID('noteSkewX');
		noteSkewYID = findID('noteSkewY');
		fieldXID = findID('fieldSkewX');
		fieldYID = findID('fieldSkewY');

		final maxKeys = 16;
		xLaneIDs = [for (i in 0...maxKeys) findID('skewX' + i)];
		yLaneIDs = [for (i in 0...maxKeys) findID('skewY' + i)];
		noteSkewLaneIDs = [for (i in 0...maxKeys) findID('noteSkew' + i)];
		noteSkewXLaneIDs = [for (i in 0...maxKeys) findID('noteSkewX' + i)];
		noteSkewYLaneIDs = [for (i in 0...maxKeys) findID('noteSkewY' + i)];
	}

	override public function render(curPos:Vector3, params:ModifierParameters) {
		final player = params.player;
		final fieldSkewX = getUnsafe(fieldXID, player);
		final fieldSkewY = getUnsafe(fieldYID, player);

		if (fieldSkewX == 0 && fieldSkewY == 0)
			return curPos;

		final keyCount = getKeyCount(player);
		if (keyCount <= 0)
			return curPos;

		final leftX = getReceptorX(0, player);
		final originX = leftX;
		final originY = 0.0;

		final dx = curPos.x - originX;
		final dy = curPos.y - originY;
		final skewYTan = fieldSkewY != 0 ? Math.tan(fieldSkewY * FlxAngle.TO_RAD) : 0.0;
		final skewXTan = fieldSkewX != 0 ? Math.tan(fieldSkewX * FlxAngle.TO_RAD) : 0.0;

		curPos.x = originX + dx + (dy * skewXTan);
		curPos.y = originY + dy + (dx * skewYTan);

		return curPos;
	}

	override public function visuals(data:VisualParameters, params:ModifierParameters):VisualParameters {
		final lane = getLaneSlot(params.lane, xLaneIDs.length);
		final player = params.player;

		data.skewX += getUnsafeLaneAdd(xID, xLaneIDs[lane], player);
		data.skewY += getUnsafeLaneAdd(yID, yLaneIDs[lane], player);
		if (!params.isHoldBody) {
			data.skewX += getUnsafeLaneAdd(noteSkewID, noteSkewLaneIDs[lane], player);
			data.skewX += getUnsafeLaneAdd(noteSkewXID, noteSkewXLaneIDs[lane], player);
			data.skewY += getUnsafeLaneAdd(noteSkewYID, noteSkewYLaneIDs[lane], player);
		}

		return data;
	}

	override public function shouldRun(params:ModifierParameters):Bool
		return true;

	override public function isActive(player:Int):Bool {
		if (getUnsafe(xID, player) != 0 || getUnsafe(yID, player) != 0 || getUnsafe(noteSkewID, player) != 0
			|| getUnsafe(noteSkewXID, player) != 0 || getUnsafe(noteSkewYID, player) != 0
			|| getUnsafe(fieldXID, player) != 0 || getUnsafe(fieldYID, player) != 0)
			return true;
		for (lane in 0...xLaneIDs.length)
			if (getUnsafe(xLaneIDs[lane], player) != 0 || getUnsafe(yLaneIDs[lane], player) != 0
				|| getUnsafe(noteSkewLaneIDs[lane], player) != 0 || getUnsafe(noteSkewXLaneIDs[lane], player) != 0
				|| getUnsafe(noteSkewYLaneIDs[lane], player) != 0)
				return true;
		return false;
	}

	override public function transformMode():TransformMode
		return TransformMode.FIELD;
}
