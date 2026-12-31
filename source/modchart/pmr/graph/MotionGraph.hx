package modchart.pmr.graph;

import modchart.pmr.modifiers.MotionModifier.MotionSample;
import modchart.pmr.views.PlayfieldView;
import modchart.pmr.math.MotionVector3;

class MotionGraph {
	public final layers:Array<EffectLayer> = [];
	var active:Array<EffectLayer> = [];
	public function new() {}

	public function add(layer:EffectLayer) {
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

	public function evaluate(view:PlayfieldView, sample:MotionSample, point:MotionVector3):Float {
		var x = sample.x, y = sample.y, z = sample.z;
		for (layer in active) layer.apply(sample, view.motionTime, x, y, z);
		point.x = sample.x;
		point.y = sample.y;
		point.z = sample.z;
		return view.lane(sample.line, sample.lane).world(point);
	}
}
