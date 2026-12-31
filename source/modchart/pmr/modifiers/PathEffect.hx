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
		var position = Math.min(1, Math.abs(sample.distance) / bound) * (nodes.length - 1);
		var index = Std.int(Math.min(nodes.length - 2, Math.floor(position)));
		var t = position - index;
		var a = nodes[index], b = nodes[index + 1];
		sample.x += (a.x + (b.x - a.x) * t + offset.x) * value;
		sample.y += (a.y + (b.y - a.y) * t + offset.y - sample.distance) * value;
		sample.z += (a.z + (b.z - a.z) * t + offset.z) * value;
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
