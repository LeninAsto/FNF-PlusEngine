package modchart.pmr.graph;

import modchart.pmr.modifiers.MotionModifier.MotionSample;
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

	public function evaluate(view:PlayfieldView, sample:MotionSample, point:MotionVector3, local:Bool = false):Float {
		if (!sample.receptor && sample.sampleTime != null && sample.songTime != null && sample.sampleTime > sample.songTime) {
			var length = view.parameter('scrollSlowLength', sample.line, 0, sample.lane);
			if (length > 0) {
				var start = view.parameter('scrollSlowStart', sample.line, 0, sample.lane);
				var rate = view.parameter('scrollSlowRate', sample.line, 1, sample.lane);
				var overlap = Math.max(0, Math.min(sample.sampleTime, start + length) - Math.max(sample.songTime, start));
				var reduction = overlap * (1 - rate);
				var delta = sample.distance * reduction / (sample.sampleTime - sample.songTime);
				sample.distance -= delta;
				sample.y -= delta;
				sample.sampleTime -= reduction;
			}
		}
		var x = sample.x, y = sample.y, z = sample.z;
		var localX = sample.localX == null ? 0 : sample.localX;
		var localY = sample.localY == null ? 0 : sample.localY;
		if (sample.receptor) sample.opacity *= view.parameter('receptorAlpha', sample.line, 1, sample.lane);
		else {
			sample.opacity *= view.parameter('noteAlpha', sample.line, 1, sample.lane);
			if (sample.sustain) sample.opacity *= view.parameter('holdAlpha', sample.line, 1, sample.lane);
		}
		if (sample.sustain) sample.x += localX * (view.parameter('holdGirth', sample.line, 1, sample.lane) - 1);
		if (!sample.receptor) {
			sample.x += localY * Math.tan(view.parameter('noteSkewX',sample.line,0,sample.lane) * Math.PI / 180);
			sample.y += localX * Math.tan(view.parameter('noteSkewY',sample.line,0,sample.lane) * Math.PI / 180);
		}
		if (sample.mine == true) sample.opacity *= 1 - view.parameter('mineStealth',sample.line,0,sample.lane);
		for (layer in active) layer.apply(sample, view.motionTime, x, y, z);
		point.x = sample.x;
		point.y = sample.y;
		point.z = sample.z * view.parameter('perspective',sample.line,1,sample.lane);
		return local ? 1 : view.lane(sample.line, sample.lane).world(point);
	}
}
