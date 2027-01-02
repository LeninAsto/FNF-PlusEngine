package modchart.pmr.modifiers.spatial;

import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class ObjectEffect extends ChannelEffect {
	final target:String;
	final property:String;

	public function new(target:String, property:String) {
		super(target + property);
		this.target = target;
		this.property = property;
		if (StringTools.startsWith(property, 'Scale')) neutral = 1;
	}

	override public function apply(sample:MotionSample, value:Float, songTime:Float) {
		if (target != (sample.receptor ? 'receptor' : sample.sustain ? 'hold' : 'note')) return;
		switch (property) {
			case 'X': sample.x += value;
			case 'Y': sample.y += value;
			case 'Z': sample.z += value;
			case 'Scale': ChannelEffect.scaleLocal(sample, value, value);
			case 'ScaleX': ChannelEffect.scaleLocal(sample, value, 1);
			case 'ScaleY': ChannelEffect.scaleLocal(sample, 1, value);
			default: ChannelEffect.rotateLocal(sample, value, property.charAt(5));
		}
	}
}
