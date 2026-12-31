package modchart.pmr.modifiers;

import modchart.pmr.modifiers.MotionModifier.MotionSample;

class Visibility {
	public static inline function fade(sample:MotionSample, name:String, opacity:Float) {
		var amount = Math.max(0, Math.min(1, opacity));
		sample.opacity *= amount;
		if (sample.center != false && amount > 0 && amount < 1) {
			var strength = sample.view.parameter(name + 'Glow', sample.line, 1, sample.lane);
			sample.glow += 4 * amount * (1 - amount) * strength;
		}
	}
}
