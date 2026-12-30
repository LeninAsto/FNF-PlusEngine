package modchart.pmr.modifiers;

import modchart.pmr.modifiers.MotionModifier.MotionSample;

class ChannelEffect implements MotionModifier {
	public final name:String;
	public final neutral:Float;
	public function new(name:String) {
		this.name = name;
		neutral = switch (name) {
			case 'scale', 'scaleX', 'scaleY', 'alpha', 'xmod', 'fieldScaleX', 'fieldScaleY': 1;
			default: 0;
		}
	}

	public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var x = sample.localX == null ? 0 : sample.localX;
		var y = sample.localY == null ? 0 : sample.localY;
		switch (name) {
			case 'x': sample.x += value;
			case 'y': sample.y += value;
			case 'z': sample.z += value;
			case 'scale':
				sample.x += x * (value - 1);
				sample.y += y * (value - 1);
			case 'scaleX': sample.x += x * (value - 1);
			case 'scaleY': sample.y += y * (value - 1);
			case 'tiny':
				var factor = Math.pow(0.5, value) - 1;
				sample.x += x * factor;
				sample.y += y * factor;
			case 'confusion':
				var angle = value * Math.PI / 180;
				var c = Math.cos(angle), s = Math.sin(angle);
				sample.x += (c - 1) * x - s * y;
				sample.y += s * x + (c - 1) * y;
			case 'alpha': sample.opacity *= value;
			case 'stealth': if (!sample.receptor) sample.opacity *= 1 - value;
			case 'xmod': sample.y += sample.distance * (value - 1);
			case 'bumpy': sample.z += Math.sin(sample.distance * 0.01) * 40 * value;
			case 'bounce': sample.x += Math.abs(Math.sin(sample.distance * 0.01)) * 40 * value;
			case 'flip': sample.x += sample.flipOffset * value;
			case 'invert': sample.x += sample.invertOffset * value;
			case 'alternate', 'split', 'cross':
				var count = sample.laneCount;
				var quarter = count >> 2;
				var applies = switch (name) {
					case 'alternate': sample.lane % 2 != 0;
					case 'split': sample.lane >= (count >> 1);
					default: sample.lane >= quarter && sample.lane < count - quarter;
				}
				if (applies) sample.y -= 2 * sample.distance * value;
			case 'beat':
				var phase = sample.beat - Math.floor(sample.beat);
				var sign = Math.floor(sample.beat) % 2 == 0 ? 1 : -1;
				sample.x += sign * Math.max(0, 1 - phase * 2) * 32 * value;
			case 'tornado':
				var phase = sample.distance * 0.008;
				sample.x += (Math.sin(phase + sample.lane) - Math.sin(sample.lane)) * 90 * value;
			case 'square': sample.x += (Math.sin(sample.distance * 0.01) < 0 ? -1 : 1) * 40 * value;
			case 'zigzag': sample.x += Math.asin(Math.sin(sample.distance * 0.01)) * 32 * value;
			case 'sawtooth':
				var phase = sample.distance * 0.002;
				sample.x += (phase - Math.floor(phase) - 0.5) * 80 * value;
			case 'spiralaxis':
				var phase = sample.distance * 0.01;
				sample.x += Math.sin(phase) * 64 * value;
				sample.z += (Math.cos(phase) - 1) * 64 * value;
			case 'boost':
				var distance = sample.distance;
				sample.y += distance * (1 - Math.min(1, Math.abs(distance) / 720)) * value;
			case 'brake': sample.y -= sample.distance * (1 - Math.min(1, Math.abs(sample.distance) / 720)) * value;
			case 'wave': sample.y += Math.sin(sample.distance * 0.01) * 32 * value;
			case 'vibrate':
				sample.x += Math.sin(songTime * 0.08 + sample.lane * 3) * 6 * value;
				sample.y += Math.cos(songTime * 0.09 + sample.lane * 2) * 6 * value;
			case 'hidden': if (!sample.receptor) sample.opacity *= 1 - value * Math.max(0, 1 - Math.abs(sample.distance) / 250);
			case 'sudden': if (!sample.receptor) sample.opacity *= 1 - value * Math.min(1, Math.abs(sample.distance) / 250);
			case 'dark': if (sample.receptor) sample.opacity *= 1 - value;
			case 'skewX': sample.x += y * value;
			case 'skewY': sample.y += x * value;
			case 'opponentSwap': sample.x += sample.swapOffset * value;
			case 'centered': sample.y += sample.centerOffset * value;
			case 'drunkY': sample.y += Math.sin(songTime * 0.001 + sample.lane * 0.2 + sample.distance * 0.01) * 40 * value;
			case 'drunkZ': sample.z += Math.sin(songTime * 0.001 + sample.lane * 0.2 + sample.distance * 0.01) * 40 * value;
			case 'tipsyX': sample.x += Math.sin(songTime * 0.001 + sample.lane * 1.8) * 40 * value;
			case 'tipsyZ': sample.z += Math.sin(songTime * 0.001 + sample.lane * 1.8) * 40 * value;
			case 'fieldX': sample.x += value;
			case 'fieldY': sample.y += value;
			case 'fieldZ': sample.z += value;
			case 'fieldRoll', 'fieldPitch', 'fieldYaw', 'fieldScaleX', 'fieldScaleY':
				var dx = sample.x - sample.centerX;
				var dy = sample.y - sample.centerY;
				var angle = value * Math.PI / 180;
				switch (name) {
					case 'fieldRoll':
						var c = Math.cos(angle), s = Math.sin(angle);
						sample.x += (c - 1) * dx - s * dy;
						sample.y += s * dx + (c - 1) * dy;
					case 'fieldPitch':
						sample.y += (Math.cos(angle) - 1) * dy;
						sample.z += Math.sin(angle) * dy;
					case 'fieldYaw':
						sample.x += (Math.cos(angle) - 1) * dx;
						sample.z -= Math.sin(angle) * dx;
					case 'fieldScaleX': sample.x += dx * (value - 1);
					case 'fieldScaleY': sample.y += dy * (value - 1);
				}
		}
	}
}
