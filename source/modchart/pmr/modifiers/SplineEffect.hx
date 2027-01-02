package modchart.pmr.modifiers;

import modchart.pmr.modifiers.MotionModifier.MotionSample;
import modchart.pmr.views.PlayfieldView;

private class SplineAxis {
	final positions:Array<Float> = [];
	final magnitudes:Array<Float> = [];
	var mode:Float = 0;

	public function new() {}

	public function prepare(view:PlayfieldView, line:String, lane:Int, axis:String) {
		positions.resize(0);
		magnitudes.resize(0);
		var global = 'spline' + axis;
		var local = 'spline' + lane + axis;
		mode = view.origin(local + 'type',line,view.parameter(global + 'type',line));
		var reset = Math.max(resetTime(view,global,line), resetTime(view,local,line));
		for (i in 0...40) {
			var offset = view.layer(local + 'offset' + i);
			var amount = view.layer(local + i);
			if (!usable(offset,amount,line,reset)) {
				offset = view.layer(global + 'offset' + i);
				amount = view.layer(global + i);
			}
			if (!usable(offset,amount,line,reset)) {
				if (i > 0 && (offset != null && offset.defined(line) || amount != null && amount.defined(line))) break;
				continue;
			}
			positions.push(offset == null ? 0 : offset.amount(line));
			magnitudes.push(amount == null ? 0 : amount.amount(line));
		}
	}

	static function resetTime(view:PlayfieldView, prefix:String, line:String):Float {
		var layer = view.layer(prefix + 'reset');
		return layer != null && layer.amount(line) != 0 ? layer.changedAt(line) : Math.NEGATIVE_INFINITY;
	}

	static function usable(offset:modchart.pmr.graph.EffectLayer, amount:modchart.pmr.graph.EffectLayer, line:String, reset:Float):Bool {
		return offset != null && offset.changedAt(line) > reset && offset.amount(line) != 0
			|| amount != null && amount.changedAt(line) > reset && amount.amount(line) != 0;
	}

	public function sample(distance:Float):Float {
		var previous = 0.0;
		var start = 0.0;
		for (i in 0...positions.length) {
			var position = positions[i], magnitude = magnitudes[i];
			if (distance <= position) {
				if (position <= start) return magnitude;
				var ratio = (distance - start) / (position - start);
				if (mode == 2 || mode >= 150) ratio *= ratio * (3 - 2 * ratio);
				else if (mode == 1 || mode >= 50) ratio = (1 - Math.cos(ratio * Math.PI)) * 0.5;
				return previous + (magnitude - previous) * ratio;
			}
			start = position;
			previous = magnitude;
		}
		return previous;
	}
}

private class LaneSpline {
	public final x = new SplineAxis();
	public final y = new SplineAxis();
	public final z = new SplineAxis();
	public var revision:Int = -1;
	public function new() {}
}

class SplineEffect implements MotionModifier {
	final lanes:Map<String,Map<Int,LaneSpline>> = [];
	public function new() {}

	public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var line = lanes.get(sample.line);
		if (line == null) {
			line = [];
			lanes.set(sample.line, line);
		}
		var spline = line.get(sample.lane);
		if (spline == null) {
			spline = new LaneSpline();
			line.set(sample.lane,spline);
		}
		if (spline.revision != sample.view.graph.revision) {
			spline.x.prepare(sample.view,sample.line,sample.lane,'x');
			spline.y.prepare(sample.view,sample.line,sample.lane,'y');
			spline.z.prepare(sample.view,sample.line,sample.lane,'z');
			spline.revision = sample.view.graph.revision;
		}
		var unit = Math.max(1,sample.arrowSize == null ? 112 : sample.arrowSize) * 0.01;
		var distance = Math.abs(sample.effectDistance) / unit;
		sample.x += spline.x.sample(distance) * unit;
		sample.y += spline.y.sample(distance) * unit;
		sample.z += spline.z.sample(distance) * unit;
	}
}
