package modchart.pmr.modifiers.visibility;

import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;
import modchart.pmr.modifiers.Visibility;

class VisibilityEffect extends ChannelEffect {
	override public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var view = sample.view;
		var line = sample.line;
		var distance = sample.effectDistance;
		var height = view.camera.centerY > 0 ? view.camera.centerY * 2 : 720;
		switch (name) {
			case 'randomVanish':
				if (sample.receptor) return;
				var start = Math.max(0, view.parameter('randomVanishStart',line,80,sample.lane));
				var end = Math.max(start + 0.001, view.parameter('randomVanishEnd',line,160,sample.lane));
				var band = Math.abs(Math.abs(distance) - height * 0.5);
				var fade = Math.max(0, Math.min(1, (band - start) / (end - start)));
				Visibility.fade(sample, name, 1 - Math.max(0, Math.min(1,value)) * (1 - fade));
			case 'alpha': Visibility.fade(sample, name, value);
			case 'stealth': if (!sample.receptor) Visibility.fade(sample, name, 1 - value);
			case 'blink':
				if (!sample.receptor) {
					var phase = songTime * 0.001 * view.parameter('blinkSpeed',line,10,sample.lane) + view.parameter('blinkOffset',line,0,sample.lane);
					if (Math.sin(phase) * 0.5 + 0.5 < view.parameter('blinkDuty',line,0.5,sample.lane)) Visibility.fade(sample, name, 1 - value);
				}
			case 'hidden','sudden':
				if (!sample.receptor) {
					var start = view.parameter(name + 'Start',line,5,sample.lane) * 100;
					var end = view.parameter(name + 'End',line,3,sample.lane) * 100;
					var d = sample.timeDistance - view.parameter(name + 'Offset',line,0,sample.lane) * height * 0.5;
					var progress = start == end ? (d >= start ? 1.0 : 0.0) : (d - end) / (start - end);
					var fade = Math.max(0, Math.min(1, progress));
					var amount = Math.max(0, Math.min(1, value));
					var opacity = name == 'hidden' ? 1 - amount * (1 - fade) : 1 - amount * fade;
					if (name == 'hidden') {
						Visibility.fade(sample, name, opacity, false);
						var strength = view.parameter('hiddenGlow',line,0,sample.lane);
						sample.glow += 2 * fade * amount * strength;
					} else {
						Visibility.fade(sample, name, opacity);
					}
				}
			case 'dark': if (sample.receptor) Visibility.fade(sample, name, 1 - value);
		}
	}
}
