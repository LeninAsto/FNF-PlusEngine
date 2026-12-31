package modchart.pmr.graph;

import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class EffectLayer {
	public final name:String;
	public var modifier:MotionModifier;
	public final priority:Int;
	public final mode:String;
	public final weight:Float;
	public final lane:Int;
	public final target:String;
	public var value:Float = 0;
	public var neutral:Float = 0;
	public var always:Bool = false;
	public var parameter:Bool = false;
	public var assigned:Bool = false;
	public final overrides:Map<String,Float> = [];
	public final lines:Array<String> = [];
	public final lineTracks:Map<String,String> = [];
	public final live:Map<String,Float> = [];
	public final liveAt:Map<String,Float> = [];
	public var immediate:Null<Float>;
	public var immediateAt:Float = 0;
	public var track:String;
	public function new(name:String, modifier:MotionModifier, priority:Int, mode:String, weight:Float, lane:Int, target:String) {
		this.name = name;
		this.modifier = modifier;
		this.priority = priority;
		this.mode = mode;
		this.weight = weight;
		this.lane = lane;
		this.target = target;
	}

	public inline function amount(line:String):Float return overrides.exists(line) ? overrides.get(line) : value;

	public function apply(sample:MotionSample, time:Float, baseX:Float, baseY:Float, baseZ:Float) {
		if (lane >= 0 && sample.lane != lane) return;
		if (target != 'all' && target != (sample.receptor ? 'receptor' : sample.sustain ? 'hold' : 'note')) return;
		var x = sample.x, y = sample.y, z = sample.z;
		var strength = amount(sample.line);
		if (strength == neutral && !always) return;
		modifier.apply(sample, strength, time);
		sample.x = mix(baseX, x, sample.x);
		sample.y = mix(baseY, y, sample.y);
		sample.z = mix(baseZ, z, sample.z);
	}

	inline function mix(base:Float, previous:Float, result:Float):Float {
		var delta = result - previous;
		if (delta == 0) return previous;
		return switch (mode) {
			case 'replace': base + delta;
			case 'multiply': base + (previous - base) * (1 + delta);
			case 'blend': previous + (base + delta - previous) * weight;
			default: result;
		}
	}
}
