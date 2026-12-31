package modchart.pmr.graph;

import modchart.pmr.modifiers.MotionModifier.MotionSample;
import modchart.pmr.modifiers.Visibility;
import modchart.pmr.views.PlayfieldView;
import modchart.pmr.math.MotionVector3;

class MotionGraph {
	public final byName:Map<String,EffectLayer> = [];
	public final layers:Array<EffectLayer> = [];
	var active:Array<EffectLayer> = [];
	public function new() {}

	public function add(layer:EffectLayer) {
		byName.set(layer.name, layer);
		var index = layers.length;
		while (index > 0 && layers[index - 1].priority > layer.priority) index--;
		layers.insert(index, layer);
	}

	public final nodes:Array<Void->Void> = [];
	public function prepare() {
		for (node in nodes) node();
		active.resize(0);
		for (layer in layers) if (!layer.parameter && (layer.always || layer.value != layer.neutral || layer.lines.length > 0)) active.push(layer);
	}

	static inline function overlap(sample:MotionSample, start:Float, length:Float):Float {
		return Math.max(0, Math.min(sample.sampleTime, start + length) - Math.max(sample.songTime, start));
	}

	public function evaluate(view:PlayfieldView, sample:MotionSample, point:MotionVector3, local:Bool = false):Float {
		if (!sample.receptor && sample.sampleTime != null && sample.songTime != null && sample.sampleTime > sample.songTime) {
			var stop = view.parameter('scrollStopLength', sample.line, 0, sample.lane);
			var slow = view.parameter('scrollSlowLength', sample.line, 0, sample.lane);
			var reduction = 0.0;
			if (stop > 0) reduction += overlap(sample, view.parameter('scrollStopStart', sample.line, 0, sample.lane), stop);
			if (slow > 0) {
				var rate = Math.max(0, Math.min(1, view.parameter('scrollSlowRate', sample.line, 1, sample.lane)));
				reduction += overlap(sample, view.parameter('scrollSlowStart', sample.line, 0, sample.lane), slow) * (1 - rate);
			}
			if (reduction > 0) {
				var duration = sample.sampleTime - sample.songTime;
				reduction = Math.min(reduction, duration);
				var delta = sample.distance * reduction / duration;
				sample.distance -= delta;
				sample.y -= delta;
				sample.sampleTime -= reduction;
			}
		}
		sample.effectDistance = sample.distance * (sample.scrollSign == -1 ? -1 : 1);
		sample.timeDistance = sample.sampleTime != null && sample.songTime != null ? sample.sampleTime - sample.songTime : sample.effectDistance;
		sample.reverseAmount = 0;
		sample.scrollPitch = sample.scrollYaw = sample.scrollRoll = 0;
		sample.travelX = sample.travelY = sample.travelZ = 0;
		var x = sample.x, y = sample.y, z = sample.z;
		var localX = sample.localX == null ? 0 : sample.localX;
		var localY = sample.localY == null ? 0 : sample.localY;
		sample.glow = 0;
		if (sample.receptor) Visibility.fade(sample, 'receptorAlpha', view.parameter('receptorAlpha', sample.line, 1, sample.lane));
		else {
			Visibility.fade(sample, 'noteAlpha', view.parameter('noteAlpha', sample.line, 1, sample.lane));
			if (sample.sustain) Visibility.fade(sample, 'holdAlpha', view.parameter('holdAlpha', sample.line, 1, sample.lane));
		}
		if (sample.sustain) {
			sample.localX = localX * view.parameter('holdGirth', sample.line, 1, sample.lane);
			sample.x += sample.localX - localX;
		}
		if (!sample.receptor) {
			var dx = localY * Math.tan(view.parameter('noteSkewX',sample.line,0,sample.lane) * Math.PI / 180);
			var dy = localX * Math.tan(view.parameter('noteSkewY',sample.line,0,sample.lane) * Math.PI / 180);
			sample.x += dx;
			sample.y += dy;
			if (dx != 0) sample.localX = localX + dx;
			if (dy != 0) sample.localY = localY + dy;
		}
		if (sample.mine == true) Visibility.fade(sample, 'mineStealth', 1 - view.parameter('mineStealth',sample.line,0,sample.lane));
		for (layer in active) layer.apply(sample, view.motionTime, x, y, z);
		if (sample.glow > 0) sample.glow *= view.parameter('glow',sample.line,1,sample.lane);
		point.x = sample.x;
		point.y = sample.y;
		point.z = sample.z * (sample.depthFactor == null ? 1 : sample.depthFactor);
		return local ? 1 : view.lane(sample.line, sample.lane).world(point);
	}
}
