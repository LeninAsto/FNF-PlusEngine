package modchart.pmr.modifiers;

import modchart.pmr.math.MotionVector3;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class PathEffect implements MotionModifier {
	public var bound:Float = 1000;
	public final offset = new MotionVector3();
	final paths:Map<Int,Array<MotionVector3>> = [];
	public function new() {}

	public function setPath(nodes:Array<MotionVector3>, lane:Int):Bool {
		if (nodes == null || nodes.length < 2 || lane < -1) return false;
		paths.set(lane, nodes);
		return true;
	}

	public function clearLanes() {
		var base = paths.get(-1);
		paths.clear();
		if (base != null) paths.set(-1, base);
	}

	public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var nodes = paths.get(sample.lane);
		if (nodes == null) nodes = paths.get(-1);
		if (nodes == null) return;
		var view = sample.view;
		var line = sample.line;
		var lane = sample.lane;
		var speed = view.parameter('pathTimeScale', line, 1, lane);
		var length = view.parameter('pathBound',line,1000,lane);
		if (length <= 0 || length == 1000) length = bound;
		if (length <= 0) return;
		var phase = view.parameter('pathPhase',line,0,lane);
		var local = view.parameter('pathLocal',line,0,lane) != 0;
		var mode = Math.round(view.parameter('pathMode',line,0,lane));
		var trail = sample.pathProbe == true ? sample.effectDistance : Math.abs(sample.effectDistance);
		if (mode == 1 && sample.sampleTime != null && sample.songTime != null)
			trail = sample.pathProbe == true ? sample.timeDistance : Math.max(0, sample.timeDistance);
		var head = mode == 0 ? phase * length : phase;
		if (mode >= 2) head += songTime * view.parameter('pathDriveSpeed',line,0,lane);
		var position = progress(head + trail * speed, length, mode);
		if (sample.pathProbe != true && position < 0) position = 0;
		head = progress(head, length, mode);
		var x = coordinate(nodes, position, length, 0) + offset.x + view.parameter('pathX',line,0,lane);
		var y = coordinate(nodes, position, length, 1) + offset.y + view.parameter('pathY',line,0,lane);
		var z = coordinate(nodes, position, length, 2) + offset.z + view.parameter('pathZ',line,0,lane);
		var follow = view.parameter('pathCameraFollow',line,0,lane);
		if (follow != 0) {
			var freezeX = view.parameter('pathCameraFreezeX',line,-1,lane);
			var freezeY = view.parameter('pathCameraFreezeY',line,-1,lane);
			var freezeZ = view.parameter('pathCameraFreezeZ',line,-1,lane);
			x -= coordinate(nodes, freezeX >= 0 ? freezeX : head, length, 0) * follow;
			y -= coordinate(nodes, freezeY >= 0 ? freezeY : head, length, 1) * follow;
			z -= coordinate(nodes, freezeZ >= 0 ? freezeZ : head, length, 2) * follow;
		}
		if (local && sample.receptorX != null && sample.receptorY != null) {
			var dx = sample.localX == null ? 0 : sample.localX;
			var dy = sample.localY == null ? 0 : sample.localY;
			var anchorX = sample.receptorX;
			var anchorY = sample.receptorY;
			if (sample.laneCenterX != null) anchorX += (view.camera.centerX - sample.laneCenterX) * view.parameter('pathCenter',line,0,lane);
			if (view.parameter('pathPreserveOffsets',line,0,lane) != 0) anchorX += sample.x - dx - sample.receptorX;
			anchorX += (view.camera.centerX - anchorX) * view.parameter('pathLaneCenter',line,0,lane);
			anchorY += (view.camera.centerY - anchorY) * view.parameter('pathCenterY',line,0,lane);
			sample.x += (anchorX + x + dx - sample.x) * value;
			sample.y += (anchorY + y + dy - sample.y) * value;
			sample.z += (z - sample.z) * value;
		} else {
			sample.x += x * value;
			var relative = view.parameter('pathRelative',line,0,lane);
			var direction = sample.scrollSign == -1 ? -1 : 1;
			if (sample.distance * direction < 0 && sample.effectDistance >= 0) direction = -direction;
			var travel = sample.travelX == 0 && sample.travelY == 0 && sample.travelZ == 0 ? sample.distance : sample.travelY;
			sample.x -= sample.travelX * (1 - relative) * value;
			sample.y += (y * direction - travel * (1 - relative)) * value;
			sample.z -= sample.travelZ * (1 - relative) * value;
			sample.z += z * value;
		}
	}

	static function progress(distance:Float, length:Float, mode:Int):Float {
		if (mode != 3 && mode != 4) return distance;
		var cycle = mode == 3 ? length * 2 : length;
		var position = distance % cycle;
		if (position < 0) position += cycle;
		return position > length ? cycle - position : position;
	}

	static inline function coordinate(nodes:Array<MotionVector3>, distance:Float, length:Float, axis:Int):Float {
		var position = Math.min(1, distance / length) * (nodes.length - 1);
		var index = Std.int(Math.max(0, Math.min(nodes.length - 2, Math.floor(position))));
		var t = position - index;
		var a = nodes[index], b = nodes[index + 1];
		return switch (axis) {
			case 0: a.x + (b.x - a.x) * t;
			case 1: a.y + (b.y - a.y) * t;
			default: a.z + (b.z - a.z) * t;
		}
	}

	public static function bezier(points:Array<MotionVector3>, steps:Int):Array<MotionVector3> {
		var result = [];
		for (i in 0...steps + 1) {
			var t = i / steps, s = 1 - t;
			var a = s * s * s, b = 3 * s * s * t, c = 3 * s * t * t, d = t * t * t;
			result.push(new MotionVector3(
				a * points[0].x + b * points[1].x + c * points[2].x + d * points[3].x,
				a * points[0].y + b * points[1].y + c * points[2].y + d * points[3].y,
				a * points[0].z + b * points[1].z + c * points[2].z + d * points[3].z));
		}
		return result;
	}
}
