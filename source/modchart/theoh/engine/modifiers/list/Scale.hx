package modchart.theoh.engine.modifiers.list;

import modchart.theoh.backend.core.ModifierParameters;
import modchart.theoh.backend.core.VisualParameters;
import modchart.theoh.backend.core.TransformMode;

class Scale extends Modifier {
	// Pre-computed IDs indexed by axisIdx (0='', 1='x', 2='y') to avoid Std.string(lane) allocations.
	static final AXES_S = ['', 'x', 'y'];

	var scaleIDs:Array<Int>;
	var scaleLaneIDs:Array<Array<Int>>;
	var tinyIDs:Array<Int>;
	var tinyLaneIDs:Array<Array<Int>>;
	var miniID:Int;
	var miniLaneIDs:Array<Int>;
	var squishID:Int;
	var squishLaneIDs:Array<Int>;
	var stretchID:Int;
	var stretchLaneIDs:Array<Int>;

	public function new(pf) {
		super(pf);

		setPercent('scale', 1, -1);
		setPercent('scaleX', 1, -1);
		setPercent('scaleY', 1, -1);
		setPercent('squish', 0, -1);
		setPercent('stretch', 0, -1);

		final maxKeys = 16;
		scaleIDs = [for (a in AXES_S) findID('scale' + a)];
		scaleLaneIDs = [for (a in AXES_S) [for (l in 0...maxKeys) findID('scale' + a + l)]];
		tinyIDs = [for (a in AXES_S) findID('tiny' + a)];
		tinyLaneIDs = [for (a in AXES_S) [for (l in 0...maxKeys) findID('tiny' + a + l)]];
		miniID = findID('mini');
		miniLaneIDs = [for (l in 0...maxKeys) findID('mini' + l)];
		squishID = findID('squish');
		squishLaneIDs = [for (l in 0...maxKeys) findID('squish' + l)];
		stretchID = findID('stretch');
		stretchLaneIDs = [for (l in 0...maxKeys) findID('stretch' + l)];
	}

	// axisIdx: 0='' 1='x' 2='y'; realAxisIdx: 0=both 1=x 2=y
	private inline function applyScale(vis:VisualParameters, params:ModifierParameters, axisIdx:Int, realAxisIdx:Int) {
		final lane = getLaneSlot(params.lane, scaleLaneIDs[axisIdx].length);
		final player = params.player;

		var scaleV = getUnsafe(scaleIDs[axisIdx], player);
		var tinyV = getUnsafe(tinyIDs[axisIdx], player);
		var miniV = getUnsafe(miniID, player);
		if (Config.COLUMN_SPECIFIC_MODIFIERS) {
			scaleV = getUnsafeLaneMultiply(scaleIDs[axisIdx], scaleLaneIDs[axisIdx][lane], player);
			tinyV = getUnsafeLaneAdd(tinyIDs[axisIdx], tinyLaneIDs[axisIdx][lane], player);
			miniV = getUnsafeLaneAdd(miniID, miniLaneIDs[lane], player);
		}

		var scale = scaleV;
		scale *= 1 - tinyV * 0.5;
		scale *= 1 - miniV * 0.5;

		if (realAxisIdx == 1) vis.scaleX *= scale;
		else if (realAxisIdx == 2) vis.scaleY *= scale;
		else { vis.scaleX *= scale; vis.scaleY *= scale; }
	}

	override public function visuals(data:VisualParameters, params:ModifierParameters) {
		applyScale(data, params, 0, 0); // '' → both
		applyScale(data, params, 1, 1); // 'x' → x
		applyScale(data, params, 2, 2); // 'y' → y

		// stretch sub-mod: compress X and elongate Y
		var stretchV = getUnsafe(stretchID, params.player);
		if (Config.COLUMN_SPECIFIC_MODIFIERS)
			stretchV = getUnsafeLaneAdd(stretchID, stretchLaneIDs[getLaneSlot(params.lane, stretchLaneIDs.length)], params.player);
		if (stretchV != 0) {
			data.scaleX *= 1.0 - 0.5 * stretchV;
			data.scaleY *= 1.0 + stretchV;
		}

		// squish sub-mod: widen X and compress Y, matching NMV's ScaleModifier.
		var squishV = getUnsafe(squishID, params.player);
		if (Config.COLUMN_SPECIFIC_MODIFIERS)
			squishV = getUnsafeLaneAdd(squishID, squishLaneIDs[getLaneSlot(params.lane, squishLaneIDs.length)], params.player);
		if (squishV != 0) {
			final squishScale = 1.0 + squishV;
			if (squishScale != 0) {
				data.scaleX *= squishScale;
				data.scaleY /= squishScale;
			}
		}

		return data;
	}

	override public function shouldRun(params:ModifierParameters):Bool
		return true;

	override public function isActive(player:Int):Bool {
		for (axis in 0...scaleIDs.length) {
			if (getUnsafe(scaleIDs[axis], player) != 1 || getUnsafe(tinyIDs[axis], player) != 0)
				return true;
			if (Config.COLUMN_SPECIFIC_MODIFIERS)
				for (lane in 0...scaleLaneIDs[axis].length)
					if ((hasUnsafeForPlayer(scaleLaneIDs[axis][lane], player) && getUnsafe(scaleLaneIDs[axis][lane], player) != 1)
						|| getUnsafe(tinyLaneIDs[axis][lane], player) != 0)
						return true;
		}
		if (getUnsafe(miniID, player) != 0 || getUnsafe(squishID, player) != 0 || getUnsafe(stretchID, player) != 0)
			return true;
		if (Config.COLUMN_SPECIFIC_MODIFIERS)
			for (lane in 0...miniLaneIDs.length)
				if (getUnsafe(miniLaneIDs[lane], player) != 0 || getUnsafe(squishLaneIDs[lane], player) != 0 || getUnsafe(stretchLaneIDs[lane], player) != 0)
					return true;
		return false;
	}

	override public function transformMode():TransformMode
		return TransformMode.FIELD;
}
