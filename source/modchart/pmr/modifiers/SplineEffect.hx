package modchart.pmr.modifiers;

import modchart.pmr.modifiers.MotionModifier.MotionSample;

class SplineEffect implements MotionModifier {
	public function new() {}

	public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var distance = Math.abs(sample.effectDistance) * 100 / Math.max(1, sample.arrowSize == null ? 112 : sample.arrowSize);
		var unit = (sample.arrowSize == null ? 112 : sample.arrowSize) * 0.01;
		sample.x += axis(sample, 'x', distance) * unit;
		sample.y += axis(sample, 'y', distance) * unit;
		sample.z += axis(sample, 'z', distance) * unit;
	}

	static function axis(sample:MotionSample, axis:String, distance:Float):Float {
		var view = sample.view;
		var line = sample.line;
		var global = 'spline' + axis;
		var lane = 'spline' + sample.lane + axis;
		var previous = 0.0;
		var start = 0.0;
		for (i in 0...40) {
			var position = view.parameter(lane + 'offset' + i,line);
			var magnitude = view.parameter(lane + i,line);
			if (position == 0 && magnitude == 0) {
				position = view.parameter(global + 'offset' + i,line);
				magnitude = view.parameter(global + i,line);
				if (position == 0 && magnitude == 0) {
					if (i > 0) break;
					continue;
				}
			}
			if (distance <= position) {
				if (position <= start) return magnitude;
				var t = (distance - start) / (position - start);
				var mode = view.parameter(lane + 'type',line,view.parameter(global + 'type',line));
				if (mode == 2 || mode >= 150) t *= t * (3 - 2 * t);
				else if (mode == 1 || mode >= 50) t = (1 - Math.cos(t * Math.PI)) * 0.5;
				return previous + (magnitude - previous) * t;
			}
			start = position;
			previous = magnitude;
		}
		return previous;
	}
}
