package modchart.pmr.modifiers;

import modchart.pmr.modifiers.MotionModifier.MotionSample;

class Visibility {
	public static inline function fade(sample:MotionSample, name:String, opacity:Float, glowEnabled:Bool = true) {
		var amount = Math.max(0, Math.min(1, opacity));
		sample.opacity *= amount;
		if (glowEnabled && sample.center != false && amount > 0 && amount < 1) {
			var parameter = switch (name) {
				case 'alpha': 'alphaGlow';
				case 'noteAlpha': 'noteAlphaGlow';
				case 'holdAlpha': 'holdAlphaGlow';
				case 'receptorAlpha': 'receptorAlphaGlow';
				case 'stealth': 'stealthGlow';
				case 'dark': 'darkGlow';
				case 'mineStealth': 'mineStealthGlow';
				case 'blink': 'blinkGlow';
				case 'hidden': 'hiddenGlow';
				case 'sudden': 'suddenGlow';
				default: name + 'Glow';
			}
			var strength = sample.view.parameter(parameter, sample.line, 0, sample.lane);
			sample.glow += 4 * amount * (1 - amount) * strength;
		}
	}
}
