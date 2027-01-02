package modchart.pmr.graph;

import modchart.pmr.modifiers.MotionModifier.MotionSample;
import modchart.pmr.modifiers.Visibility;
import modchart.pmr.modifiers.PathEffect;
import modchart.pmr.modifiers.scrolling.ScrollingEffect;
import modchart.pmr.views.PlayfieldView;
import modchart.pmr.math.MotionVector3;

class MotionGraph {
	public final byName:Map<String,EffectLayer> = [];
	public final layers:Array<EffectLayer> = [];
	var active:Array<EffectLayer> = [];
	final effects:Array<EffectLayer> = [];
	public final scheduled:Array<EffectLayer> = [];
	public var sharesHoldEdges(default,null):Bool = true;
	public var straightPath(default,null):Bool = true;
	public var centerline(default,null):Bool = false;
	public var revision(default,null):Int = 0;
	public var hasEffects(get,never):Bool;
	inline function get_hasEffects():Bool return active.length != 0;
	public function new() {}

	public function add(layer:EffectLayer) {
		byName.set(layer.name, layer);
		var index = layers.length;
		while (index > 0 && layers[index - 1].priority > layer.priority) index--;
		layers.insert(index, layer);
		if (!layer.parameter) {
			var at = effects.length;
			while (at > 0 && effects[at - 1].priority > layer.priority) at--;
			effects.insert(at,layer);
		}
	}

	public function track(layer:EffectLayer) {
		if (layer.scheduled) return;
		layer.scheduled = true;
		scheduled.push(layer);
	}

	public final nodes:Array<Void->Void> = [];
	public function debugActive():Array<EffectLayer> return active;
	public function prepare() {
		revision++;
		for (node in nodes) node();
		active.resize(0);
		sharesHoldEdges = straightPath = true;
		for (layer in effects) {
			if (!layer.active()) continue;
			if (layer.modifier is PathEffect && !cast(layer.modifier, PathEffect).hasRoutes()) continue;
			active.push(layer);
			if (!layer.sharesHoldEdges) sharesHoldEdges = false;
			if (!layer.keepsPathStraight) straightPath = false;
		}
		centerline = active.length == 1 && active[0].centerline;
	}

	public function debugActiveNames():Array<String> {
		var names:Array<String> = [];
		for (layer in active) names.push(layer.name);
		return names;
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
		sample.rawDistance = sample.distance;
		sample.reverseAmount = 0;
		sample.scrollPitch = sample.scrollYaw = sample.scrollRoll = 0;
		sample.travelX = sample.travelY = sample.travelZ = 0;
		var x = sample.x, y = sample.y, z = sample.z;
		var localX = sample.localX == null ? 0 : sample.localX;
		var localY = sample.localY == null ? 0 : sample.localY;
		sample.scrollBaseY = sample.y - localY;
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
			var dx = localY == 0 ? 0 : localY * Math.tan(view.parameter('noteSkewX',sample.line,0,sample.lane) * Math.PI / 180);
			var dy = localX == 0 ? 0 : localX * Math.tan(view.parameter('noteSkewY',sample.line,0,sample.lane) * Math.PI / 180);
			sample.x += dx;
			sample.y += dy;
			if (dx != 0) sample.localX = localX + dx;
			if (dy != 0) sample.localY = localY + dy;
		}
		if (sample.mine == true) Visibility.fade(sample, 'mineStealth', 1 - view.parameter('mineStealth',sample.line,0,sample.lane));
		if (sample.mine == true && view.parameter('disableMines',sample.line,0,sample.lane) != 0) sample.opacity = 0;
		if (sample.sustain && view.parameter('noHolds',sample.line,0,sample.lane) != 0) sample.opacity = 0;
		var straight = sample.sustain && view.parameter('straightHolds',sample.line,0,sample.lane) > 0;
		var angle = sample.scrollAngle == null ? 0 : sample.scrollAngle;
		for (layer in active) {
			if (angle != 0 && layer.priority > 0) {
				sample.scrollRoll = angle;
				ScrollingEffect.rotateTravel(sample);
				angle = 0;
			}
			if (!straight || layer.straight) layer.apply(sample, view.motionTime, x, y, z);
		}
		if (angle != 0) {
			sample.scrollRoll = angle;
			ScrollingEffect.rotateTravel(sample);
		}
		if (sample.glow > 0) sample.glow *= view.parameter('glow',sample.line,0,sample.lane);
		point.x = sample.x;
		point.y = sample.y;
		point.z = sample.z * (sample.depthFactor == null ? 1 : sample.depthFactor);
		return local ? 1 : view.lane(sample.line, sample.lane).world(point);
	}
}
