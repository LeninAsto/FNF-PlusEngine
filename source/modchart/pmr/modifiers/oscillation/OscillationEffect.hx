package modchart.pmr.modifiers.oscillation;

import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class OscillationEffect extends ChannelEffect {
	override public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var x = sample.localX == null ? 0 : sample.localX;
		var y = sample.localY == null ? 0 : sample.localY;
		var view = sample.view;
		var line = sample.line;
		var distance = sample.effectDistance;
		var size = sample.arrowSize == null ? 112.0 : sample.arrowSize;
		var height = view.camera.centerY > 0 ? view.camera.centerY * 2 : 720;
		switch (name) {
			case 'bumpy','bumpyX','bumpyY':
				var mult = view.parameter(name == 'bumpy' ? 'bumpyZMult' : name + 'Mult',line,1,sample.lane);
				var offset = view.parameter(name + 'Offset',line,0,sample.lane);
				var period = view.parameter(name + 'Period',line,0,sample.lane);
				var speed = sample.pixelsPerMs == null ? 0.45 : sample.pixelsPerMs;
				var divisor = 1 + period * mult;
				if (Math.abs(divisor) < 0.0001 || Math.abs(speed * mult) < 0.0001) return;
				var phase = (sample.timeDistance * 0.01 + 100 * offset / (24 * divisor)) * 2 / (speed * mult);
				var wave = Math.sin(phase) * 20 * (sample.laneCount == null ? 4 : sample.laneCount) * value;
				if (name == 'bumpyX') sample.x += wave;
				else if (name == 'bumpyY') sample.y += wave;
				else sample.z += wave;
			case 'bounce','bounceX','bounceY','bounceZ':
				var speed = 1 + view.parameter('bounceSpeed',line,0,sample.lane);
				var phase = (sample.beat + view.parameter('bounceOffset',line,0,sample.lane)) * speed;
				var shift = Math.abs(Math.sin(phase * Math.PI)) * size * value;
				if (name == 'bounceX') sample.x += shift;
				else if (name == 'bounceZ') sample.z += shift;
				else sample.y += shift;
			case 'bumpyTan','bumpyTanX','bumpyTanY':
				var period = Math.max(0.01, 24 * (1 + view.parameter(name + 'Period',line,0,sample.lane)));
				var phase = (sample.timeDistance + view.parameter(name + 'Offset',line,0,sample.lane) * 100) / period;
				var shift = tangent(sample,phase) * 40 * value;
				if (name == 'bumpyTanX') sample.x += shift;
				else if (name == 'bumpyTanY') sample.y += shift;
				else sample.z += shift;
			case 'drunkTan','drunkTanY','drunkTanZ','tipsyTan','tipsyTanX','tipsyTanZ':
				var drunk = StringTools.startsWith(name,'drunk');
				var speed = 1 + view.parameter(name + 'Speed',line,0,sample.lane);
				var phase = songTime * 0.001 * speed * (drunk ? 1 : 1.2) + sample.lane * (drunk ? 0.2 : 1.8);
				if (drunk) phase += sample.timeDistance * 10 * (1 + view.parameter(name + 'Period',line,0,sample.lane)) / height;
				var shift = tangent(sample, phase + view.parameter(name + 'Offset',line,0,sample.lane)) * size * (drunk ? 0.5 : 0.4) * value;
				if (name == 'drunkTan' || name == 'tipsyTanX') sample.x += shift;
				else if (name == 'tipsyTan' || name == 'drunkTanY') sample.y += shift;
				else sample.z += shift;
			case 'beat','beatY','beatZ':
				var beat = sample.beat * view.parameter(name + 'Speed',line,1,sample.lane) + view.parameter(name + 'Offset',line,0,sample.lane) + 0.2;
				var phase = beat - Math.floor(beat);
				if (beat > 0 && phase < 0.5) {
					var envelope = phase < 0.2 ? phase * phase * 25 : 1 - 4 * phase * phase;
					var sign = Math.floor(beat) % 2 == 0 ? 1 : -1;
					var frequency = 1 + view.parameter(name + 'Mult',line,0,sample.lane);
					var pulse = sign * 20 * envelope * Math.cos(sample.timeDistance * 0.01 * frequency) * value;
					if (name == 'beatY') sample.y += pulse;
					else if (name == 'beatZ') sample.z += pulse;
					else sample.x += pulse;
				}
			case 'square','squareY','squareZ':
				var period = Math.max(0.01, 1 + view.parameter(name + 'Period',line,0,sample.lane));
				var phase = (sample.timeDistance + view.parameter(name + 'Offset',line,0,sample.lane) * 100) / (size * period);
				var shift = size * 0.5 * (Math.floor(phase) % 2 == 0 ? 1 : -1) * value;
				if (name == 'squareY') sample.y += shift;
				else if (name == 'squareZ') sample.z += shift;
				else sample.x += shift;
			case 'spiralX','spiralY','spiralZ':
				var radius = -sample.timeDistance * 0.25 + view.parameter(name + 'Spacing',line,0,sample.lane) * size * 0.5 * sample.lane;
				var phase = sample.timeDistance * 0.01 * (1 + view.parameter(name + 'Period',line,0,sample.lane));
				phase += sample.beat * view.parameter(name + 'Speed',line,0,sample.lane) + view.parameter(name + 'Offset',line,0,sample.lane);
				if (name == 'spiralX') sample.x += Math.cos(phase) * radius * value;
				else if (name == 'spiralY') sample.y += Math.sin(phase) * radius * value;
				else sample.z += Math.sin(phase) * radius * value;
			case 'zigzag','zigzagY','zigzagZ':
				var period = Math.max(0.01, 1 + view.parameter(name + 'Period',line,0,sample.lane));
				var offset = view.parameter(name + 'Offset',line,0,sample.lane);
				var theta = -(sample.timeDistance + offset * 100) * Math.PI / (size * period);
				var shift = (Math.acos(Math.cos(theta + Math.PI * 0.5)) * 2 / Math.PI - 1) * size * 0.5 * value;
				if (name == 'zigzagY') sample.y += shift;
				else if (name == 'zigzagZ') sample.z += shift;
				else sample.x += shift;
			case 'sawtooth','sawtoothY','sawtoothZ':
				var period = Math.max(0.01, 1 + view.parameter(name + 'Period',line,0,sample.lane));
				var phase = (sample.timeDistance + view.parameter(name + 'Offset',line,0,sample.lane) * 100) / (2 * size * period);
				var shift = size * (phase - Math.floor(phase)) * value;
				if (name == 'sawtoothY') sample.y += shift;
				else if (name == 'sawtoothZ') sample.z += shift;
				else sample.x += shift;
			case 'wave':
				var phase = sample.timeDistance / 96 * view.parameter('wavePeriod',line,1,sample.lane) + view.parameter('waveOffset',line,0,sample.lane);
				var direction = sample.scrollSign == -1 ? -1 : 1;
				if (sample.distance * direction < 0) direction = -direction;
				sample.y += direction * Math.sin(phase) * 20 * value * view.parameter('waveSize',line,1,sample.lane);
			case 'vibrate','vibrateX','vibrateY','vibrateZ':
				var frequency = Math.max(1,Math.abs(view.parameter('vibrateFrequency',line,30,sample.lane)));
				var tick = Math.floor(songTime * 0.001 * frequency * view.parameter('vibrateSpeed',line,1,sample.lane));
				var source = sample.sourceTime == null ? songTime + sample.timeDistance : sample.sourceTime;
				var seed = tick * 12.9898 + source * 0.017 + sample.lane * 78.233 + (sample.player == null ? 0 : sample.player) * 37.719;
				if (name == 'vibrate' || name == 'vibrateX') sample.x += noise(seed) * value * 20;
				if (name == 'vibrate' || name == 'vibrateY') sample.y += noise(seed + 19.19) * value * 20;
				if (name == 'vibrateZ') sample.z += noise(seed + 47.47) * value * 20;
			case 'drugged':
				var wave = drugWave(sample.timeDistance * 0.009 + sample.lane * 0.125, -songTime * 0.00325);
				sample.x += wave * size * 0.8 * value;
				var pulse = Math.max(-1, Math.min(1, drugWave(sample.timeDistance * 0.025 + sample.lane * 0.3, -songTime * 0.0065)));
				ChannelEffect.scaleLocal(sample,1 + Math.max(0,pulse) * 0.6 * value,1 + Math.max(0,-pulse) * 0.6 * value);
			case 'schmovinDrunk':
				sample.x += Math.sin(sample.beat * Math.PI * 0.25 + sample.lane * 0.5 + sample.timeDistance * Math.PI / 222) * size * 0.5 * value;
			case 'schmovinTipsy':
				sample.y += Math.sin(sample.beat * Math.PI * 0.25 + sample.lane) * size * 0.5 * value;
			case 'paradiseDistortWiggle':
				var period = 200 + view.parameter(name + 'Period',line,0,sample.lane);
				if (Math.abs(period) > 0.00001)
					sample.x += Math.sin(sample.y / period + sample.beat + view.parameter(name + 'Scratch',line,0,sample.lane)) * value * 20;
			case 'drunkY': sample.y += modchart.pmr.modifiers.oscillation.DrunkEffect.offset(sample,value,songTime,"Y");
			case 'drunkZ': sample.z += modchart.pmr.modifiers.oscillation.DrunkEffect.offset(sample,value,songTime,"Z");
			case 'tipsyX': sample.x += modchart.pmr.modifiers.oscillation.TipsyEffect.offset(sample,value,songTime,"X");
			case 'tipsyZ': sample.z += modchart.pmr.modifiers.oscillation.TipsyEffect.offset(sample,value,songTime,"Z");
			case 'pulse','pulseX','pulseY','pulseInner','pulseOuter':
				var offset = view.parameter('pulseOffset',line,0,sample.lane);
				var factor = 1.0;
				if (name == 'pulseInner') factor = Math.max(0.01, 1 + value * 0.5);
				else if (name == 'pulseOuter') {
					var period = Math.max(0.05, 1 + view.parameter('pulsePeriod',line,0,sample.lane));
					var phase = (distance + 100 * (offset + view.parameter('pulsePathOffset',line,0,sample.lane))) / (0.4 * size * period);
					factor = Math.max(0.01, 1 + Math.sin(phase) * value * 0.5);
				} else {
					var phase = sample.beat * view.parameter('pulseSpeed',line,1,sample.lane) + offset;
					var wave = 0.5 + 0.5 * Math.sin(phase * Math.PI * 2);
					var low = view.parameter('pulseMin',line,0.75,sample.lane);
					var high = view.parameter('pulseMax',line,1.25,sample.lane);
					factor += value * (low + (high - low) * wave - 1);
				}
				if (name != 'pulseY') {
					sample.x += x * (factor - 1);
					sample.localX = x * factor;
				}
				if (name != 'pulseX') {
					sample.y += y * (factor - 1);
					sample.localY = y * factor;
				}
			case 'ellipse':
				var phase = sample.beat * view.parameter('ellipseSpeed',line,1,sample.lane) * Math.PI * 0.5;
				phase += view.parameter('ellipsePhase',line,0,sample.lane) * Math.PI / 180;
				var mode = Math.round(view.parameter('ellipseMode',line,0,sample.lane));
				if (mode == 1 && sample.player == 1) phase += Math.PI;
				var rx = view.parameter('ellipseRadiusX',line,0,sample.lane);
				var ry = view.parameter('ellipseRadiusY',line,0,sample.lane);
				sample.x += Math.cos(phase) * rx * value;
				sample.y += Math.sin(mode == 2 ? phase * 2 : phase) * ry * value;
			case 'digital','digitalY','digitalZ','tanDigital','tanDigitalY','tanDigitalZ':
				var period = Math.max(0.05, 1 + view.parameter(name + 'Period',line,0,sample.lane));
				var offset = view.parameter(name + 'Offset',line,0,sample.lane);
				var steps = Math.max(1, Math.round(8 * Math.max(0.125,view.parameter(name + 'Steps',line,1,sample.lane))));
				var angle = (sample.timeDistance / (size * period) + offset) * Math.PI;
				var wave = StringTools.startsWith(name, 'tan') ? tangent(sample,angle) : Math.sin(angle);
				var shift = Math.round(wave * steps) / steps * size * value;
				if (StringTools.endsWith(name,'Y')) sample.y += shift;
				else if (StringTools.endsWith(name,'Z')) sample.z += shift;
				else sample.x += shift;
			case 'tangent':
				var limit = Math.abs(view.parameter('tangentLimit',line,4,sample.lane));
				sample.x += Math.max(-limit, Math.min(limit, Math.tan(distance * 0.005))) * 24 * value;
			case 'sway','swayY','swayZ':
				var period = Math.max(0.001,Math.abs(view.parameter('swayPeriod',line,4,sample.lane)));
				var phase = sample.beat * view.parameter('swaySpeed',line,1,sample.lane) / period
					+ view.parameter('swayOffset',line,0,sample.lane) + sample.lane * view.parameter('swayLanePhase',line,0,sample.lane);
				var shift = Math.sin(phase * Math.PI * 2) * value;
				if (name == 'swayY') sample.y += shift;
				else if (name == 'swayZ') sample.z += shift;
				else sample.x += shift;
			case 'wiggle':
				sample.x += Math.sin(sample.beat) * 20 * value;
				sample.y += Math.sin(sample.beat + 1) * 20 * value;
		}
	}
	static inline function noise(seed:Float):Float return (Math.abs(Math.sin(seed) * 43758.5453123) % 1) * 2 - 1;

	static function drugWave(x:Float, t:Float):Float {
		return (Math.sin(x) + Math.sin(x * 2.1 + t) * 4.5 + Math.sin(x * 1.72 + t * 1.121) * 4
			+ Math.sin(x * 2.221 + t * 0.437) * 5 + Math.sin(x * 3.1122 + t * 4.269) * 2.5) * 0.06;
	}

	public static function tangent(sample:MotionSample, phase:Float):Float {
		var limit = Math.max(0.1, Math.abs(sample.view.parameter('tangentLimit',sample.line,4,sample.lane)));
		var wave = sample.view.parameter('cosecant',sample.line,0,sample.lane) > 0.5 ? 1 / Math.sin(phase) : Math.tan(phase);
		return Math.max(-limit, Math.min(limit, wave));
	}

}
