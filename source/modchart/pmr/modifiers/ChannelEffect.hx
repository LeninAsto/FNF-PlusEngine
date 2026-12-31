package modchart.pmr.modifiers;

import modchart.pmr.modifiers.MotionModifier.MotionSample;

class ChannelEffect implements MotionModifier {
	public final name:String;
	public final neutral:Float;
	public function new(name:String) {
		this.name = name;
		neutral = switch (name) {
			case 'scale', 'scaleX', 'scaleY', 'alpha', 'xmod', 'fieldScaleX', 'fieldScaleY', 'fieldScale', 'laneSpacing', 'perspective': 1;
			default: 0;
		}
	}

	public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var x = sample.localX == null ? 0 : sample.localX;
		var y = sample.localY == null ? 0 : sample.localY;
		var view = sample.view;
		var line = sample.line;
		var distance = sample.distance;
		var size = sample.arrowSize == null ? 112.0 : sample.arrowSize;
		var height = view.camera.centerY > 0 ? view.camera.centerY * 2 : 720;
		switch (name) {
			case 'laneSpacing': sample.x += sample.laneOffset * (value - 1);
			case 'fieldScale':
				sample.x += (sample.x - sample.centerX) * (value - 1);
				sample.y += (sample.y - sample.centerY) * (value - 1);
			case 'x': sample.x += value;
			case 'y': sample.y += sample.scrollSign == -1 ? -value : value;
			case 'z': sample.z += value;
			case 'zoom','localZoom':
				var factor = 1 - value * 0.5;
				var originX = name == 'localZoom' && sample.laneCenterX != null ? sample.laneCenterX : view.camera.centerX;
				var originY = view.camera.centerY;
				sample.x = originX + (sample.x - originX) * factor;
				sample.y = originY + (sample.y - originY) * factor;
				sample.z *= factor;
				sample.localX = x * factor;
				sample.localY = y * factor;
				if (sample.localZ != null) sample.localZ *= factor;
			case 'mini','stretch','squish':
				var sx = name == 'squish' ? 1 + value : 1 - value * 0.5;
				var sy = name == 'stretch' ? 1 + value : name == 'squish' && sx != 0 ? 1 / sx : 1 - value * 0.5;
				sample.x += x * (sx - 1);
				sample.y += y * (sy - 1);
				sample.localX = x * sx;
				sample.localY = y * sy;
			case 'scale','scaleX','scaleY':
				var factor = value;
				if (name != 'scaleY') {
					sample.x += x * (factor - 1);
					sample.localX = x * factor;
				}
				if (name != 'scaleX') {
					sample.y += y * (factor - 1);
					sample.localY = y * factor;
				}
			case 'angleX','angleY':
				var angle = value * Math.PI / 180;
				if (sample.sustain) angle *= view.parameter('dizzyHolds',line,1,sample.lane);
				var c = Math.cos(angle), s = Math.sin(angle);
				var z = sample.localZ == null ? 0 : sample.localZ;
				if (name == 'angleX') {
					sample.localY = c * y - s * z;
					sample.y += sample.localY - y;
					sample.localZ = s * y + c * z;
				} else {
					sample.localX = c * x + s * z;
					sample.x += sample.localX - x;
					sample.localZ = c * z - s * x;
				}
				sample.z += sample.localZ - z;
			case 'cubicX','cubicY','cubicZ','attenuate':
				var unit = view.camera.centerY > 0 ? view.camera.centerY / 240 : 1;
				var arrowUnit = 64 * unit;
				var t = distance / arrowUnit;
				if (name != 'attenuate') {
					var shift = value * t * t * t * unit;
					if (name == 'cubicX') sample.x += shift;
					else if (name == 'cubicY') sample.y += shift;
					else sample.z += shift;
				} else {
					t += view.parameter('attenuateXOffset', line, 0, sample.lane);
					var laneX = sample.laneCenterX == null ? sample.laneOffset : sample.x - x - sample.laneCenterX;
					if (laneX != null) sample.x += value * t * t * (laneX / arrowUnit) * unit;
				}
			case 'tiny':
				var factor = -value * 0.5;
				sample.x += x * factor;
				sample.y += y * factor;
			case 'confusion':
				var angle = value * Math.PI / 180;
				var c = Math.cos(angle), s = Math.sin(angle);
				sample.x += (c - 1) * x - s * y;
				sample.y += s * x + (c - 1) * y;
			case 'alpha': sample.opacity *= value;
			case 'stealth': if (!sample.receptor) sample.opacity *= 1 - value;
			case 'cmod':
				if (!sample.receptor && value > 0 && sample.sampleTime != null && sample.songTime != null) {
					var sign = sample.scrollSign == -1 ? -1 : 1;
					var travel = (sample.sampleTime - sample.songTime) * value * sign;
					sample.y += travel - distance;
					sample.distance = travel;
				}
			case 'xmod':
				sample.y += distance * (value - 1);
				sample.distance *= value;
				if (sample.sustainEnd == true && value < 0) {
					sample.y -= 2 * y;
					sample.localY = -y;
				}
			case 'bumpy','bumpyX','bumpyY':
				var wave = Math.sin(distance * 0.01 * view.parameter('bumpyPeriod',line,1,sample.lane) + view.parameter(name == 'bumpyY' ? 'bumpyYOffset' : 'bumpyOffset',line,0,sample.lane)) * 40 * value;
				if (name == 'bumpyY') wave *= view.parameter('bumpyYMult',line,1,sample.lane);
				if (name == 'bumpy') wave *= view.parameter('bumpyZMult',line,1,sample.lane);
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
			case 'snapX','snapY','snapZ':
				var interval = view.parameter(name + 'Interval',line,64,sample.lane);
				if (interval > 0) {
					if (name == 'snapX') sample.x += snap(sample.x - x, interval) * value;
					else if (name == 'snapY') sample.y += snap(sample.y - y, interval) * value;
					else sample.z += snap(sample.z, interval) * value;
				}
			case 'blink':
				if (!sample.receptor) {
					var phase = songTime * 0.001 * view.parameter('blinkSpeed',line,8,sample.lane) + view.parameter('blinkOffset',line,0,sample.lane);
					if (Math.sin(phase) * 0.5 + 0.5 < view.parameter('blinkDuty',line,0.5,sample.lane)) sample.opacity *= 1 - value;
				}
			case 'drunkTan':
				var speed = 1 + view.parameter('drunkTanSpeed',line,0,sample.lane);
				var period = 1 + view.parameter('drunkTanPeriod',line,0,sample.lane);
				var phase = songTime * 0.001 * speed + sample.lane * 0.2 + distance * 10 * period / height;
				var limit = Math.max(0.1, Math.abs(view.parameter('tangentLimit',line,4,sample.lane)));
				var wave = Math.tan(phase + view.parameter('drunkTanOffset',line,0,sample.lane));
				sample.x += Math.max(-limit, Math.min(limit, wave)) * size * 0.5 * value;
			case 'carousel':
				var start = view.parameter('carouselStart',line,0,sample.lane);
				var end = view.parameter('carouselEnd',line,0,sample.lane);
				if (start == 0 && end == 0) {
					start = -size * 2;
					end = view.camera.centerX * 2 + size * 2;
				}
				var width = end - start;
				if (width > 0) {
					var shift = songTime * 0.001 * size * value * Math.abs(view.parameter('carouselSpeed',line,1,sample.lane));
					var position = (sample.x - x + shift - start) % width;
					sample.x = start + (position < 0 ? position + width : position) + x;
				}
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
				if (applies) modchart.pmr.modifiers.legacy.LegacyReverse.reflect(sample, value);
			case 'beat','beatY','beatZ':
				var beat = sample.beat * view.parameter('beatSpeed',line,1,sample.lane) + view.parameter('beatOffset',line,0,sample.lane) + 0.2;
				var phase = beat - Math.floor(beat);
				if (beat > 0 && phase < 0.5) {
					var envelope = phase < 0.2 ? phase * phase * 25 : 1 - 4 * phase * phase;
					var sign = Math.floor(beat) % 2 == 0 ? 1 : -1;
					var frequency = 1 + view.parameter('beatMult',line,0,sample.lane);
					var pulse = sign * 20 * envelope * Math.cos(distance * 0.01 * frequency) * value;
					if (name == 'beatY') sample.y += pulse;
					else if (name == 'beatZ') sample.z += pulse;
					else sample.x += pulse;
				}
			case 'tornado':
				var phase = sample.distance * 0.008 * view.parameter('tornadoPeriod',line,1,sample.lane) + view.parameter('tornadoOffset',line,0,sample.lane);
				sample.x += (Math.sin(phase + sample.lane) - Math.sin(sample.lane)) * 90 * value * view.parameter('tornadoSize',line,1,sample.lane);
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
			case 'wave': sample.y += Math.sin(distance * 0.01 * view.parameter('wavePeriod',line,1,sample.lane) + view.parameter('waveOffset',line,0,sample.lane)) * 32 * value * view.parameter('waveSize',line,1,sample.lane);
			case 'vibrate':
				sample.x += Math.sin(songTime * 0.08 + sample.lane * 3) * 6 * value;
				sample.y += Math.cos(songTime * 0.09 + sample.lane * 2) * 6 * value;
			case 'hidden','sudden':
				if (!sample.receptor) {
					var start = view.parameter(name + 'Start',line,5,sample.lane) * 100;
					var end = view.parameter(name + 'End',line,3,sample.lane) * 100;
					var d = Math.abs(distance) - view.parameter(name + 'Offset',line,0,sample.lane) * height * 0.5;
					var progress = start == end ? (d >= start ? 1.0 : 0.0) : (d - end) / (start - end);
					var fade = Math.max(0, Math.min(1, progress));
					sample.opacity *= 1 - value * (name == 'hidden' ? 1 - fade : fade);
				}
			case 'dark': if (sample.receptor) sample.opacity *= 1 - value;
			case 'skewX': sample.x += y * Math.tan(value * Math.PI / 180);
			case 'skewY': sample.y += x * Math.tan(value * Math.PI / 180);
			case 'opponentSwap': sample.x += sample.swapOffset * value;
			case 'centered':
				var shift = sample.scrollOffset == null ? 0 : sample.scrollOffset;
				var offset = (sample.centerOffset - shift) * value;
				sample.y += offset;
				sample.scrollOffset = shift + offset;
			case 'drunkY': sample.y += modchart.pmr.modifiers.legacy.LegacyDrunk.offset(sample,value,songTime);
			case 'drunkZ': sample.z += modchart.pmr.modifiers.legacy.LegacyDrunk.offset(sample,value,songTime);
			case 'tipsyX': sample.x += modchart.pmr.modifiers.legacy.LegacyTipsy.offset(sample,value,songTime);
			case 'tipsyZ': sample.z += modchart.pmr.modifiers.legacy.LegacyTipsy.offset(sample,value,songTime);
			case 'dizzy':
				var angle = distance * 0.01 * value;
				sample.x += (Math.cos(angle) - 1) * x - Math.sin(angle) * y;
				sample.y += Math.sin(angle) * x + (Math.cos(angle) - 1) * y;
			case 'twirl','confusionY':
				var angle = name == 'twirl' ? distance * 0.01 * value : value * Math.PI / 180;
				if (sample.sustain) angle *= view.parameter('dizzyHolds',line,1,sample.lane);
				sample.x += (Math.cos(angle) - 1) * x;
				sample.z -= Math.sin(angle) * x;
			case 'roll','confusionX':
				var angle = name == 'roll' ? distance * 0.01 * value : value * Math.PI / 180;
				sample.y += (Math.cos(angle) - 1) * y;
				sample.z += Math.sin(angle) * y;
			case 'tinyX': sample.x -= x * value * 0.5;
			case 'tinyY': sample.y -= y * value * 0.5;
			case 'tinyZ': sample.z += 128 * value;
			case 'pulse':
				var pulse = Math.sin(sample.beat * Math.PI * 2) * value * 0.25;
				sample.x += x * pulse;
				sample.y += y * pulse;
			case 'expand': sample.y += distance * Math.sin(songTime * 0.002) * value * 0.5;
			case 'digital': sample.x += Math.round(Math.sin(distance * 0.01) * 3) * 16 * value;
			case 'tangent':
				var limit = Math.abs(view.parameter('tangentLimit',line,4,sample.lane));
				sample.x += Math.max(-limit, Math.min(limit, Math.tan(distance * 0.005))) * 24 * value;
			case 'radionic':
				var beatTime = sample.beatDuration == null || sample.beatDuration <= 0 ? 500 : sample.beatDuration;
				var beat = sample.beat + (sample.sampleTime == null || sample.songTime == null ? 0 : (sample.sampleTime - sample.songTime) / beatTime);
				var angle = beat * Math.PI * 0.25 + (sample.player == 1 ? Math.PI : 0);
				var radius = size * (sample.lane + 1);
				if (sample.receptorX != null) radius += sample.x - x - sample.receptorX;
				var c = Math.cos(angle), s = Math.sin(angle);
				var targetX = view.camera.centerX + (c * radius + s * distance) * 0.7875;
				var targetY = view.camera.centerY + (s * radius + c * distance) * 0.6125;
				sample.x += (targetX - (sample.x - x)) * value;
				sample.y += (targetY - (sample.y - y)) * value;
				var pulse = 0.6 * Math.pow(1 - (sample.beat - Math.floor(sample.beat)), 3) * Math.max(0, Math.min(1, value));
				sample.x += x * pulse;
				sample.y += y * pulse;
			case 'parabola': sample.x += distance * distance * 0.001 * value;
			case 'spiral':
				sample.x += Math.sin(distance * 0.01) * distance * 0.3 * value;
				sample.z += Math.cos(distance * 0.01) * distance * 0.3 * value;
			case 'sway': sample.x += Math.sin(sample.beat * Math.PI * 0.5) * 64 * value;
			case 'wiggle': sample.x += Math.sin(distance * 0.04 + sample.beat * Math.PI) * 16 * value;
			case 'boomerang': sample.y -= distance * Math.abs(distance) / 720 * value;
			case 'receptorScroll':
				var beatTime = sample.beatDuration == null || sample.beatDuration <= 0 ? 500 : sample.beatDuration;
				var cycle = sample.beat / 4;
				var position = cycle + (sample.sampleTime == null || sample.songTime == null ? 0 : (sample.sampleTime - sample.songTime) / (beatTime * 4));
				var index = Math.floor(position);
				var progress = position - index;
				if (index % 2 == 0) progress = 1 - progress;
				var travel = sample.reverseTravel == null ? height - 200 : sample.reverseTravel;
				var origin = sample.receptorY == null ? 50 + size * 0.5 : sample.receptorY;
				var target = origin + travel * progress;
				sample.y += (target - (sample.y - y)) * value;
				if (Math.floor(cycle) % 2 != index % 2) sample.opacity *= 1 - 0.7 * Math.max(0, Math.min(1, value));
			case 'scrollAngleX','scrollAngleY','scrollAngleZ','curvedScrollX','curvedScrollY','curvedScrollZ':
				var degrees = value;
				if (name.indexOf('curved') == 0) degrees *= distance * 0.25 * view.parameter('curvedScrollPeriod',line,1,sample.lane);
				var radians = degrees * Math.PI / 180;
				var c = Math.cos(radians), s = Math.sin(radians);
				var dx = sample.travelX == null ? 0 : sample.travelX;
				var dy = sample.travelY == null ? 0 : sample.travelY;
				var dz = sample.travelZ == null ? 0 : sample.travelZ;
				if (dx == 0 && dy == 0 && dz == 0) dy = distance;
				switch (name) {
					case 'scrollAngleX','curvedScrollX':
						sample.travelY = c * dy - s * dz;
						sample.travelZ = s * dy + c * dz;
						sample.y += sample.travelY - dy;
						sample.z += sample.travelZ - dz;
					case 'scrollAngleY','curvedScrollY':
						sample.travelX = c * dx + s * dz;
						sample.travelZ = c * dz - s * dx;
						sample.x += sample.travelX - dx;
						sample.z += sample.travelZ - dz;
					default:
						sample.travelX = c * dx - s * dy;
						sample.travelY = s * dx + c * dy;
						sample.x += sample.travelX - dx;
						sample.y += sample.travelY - dy;
				}
			case 'hallway','distant':
				var tilt = name == 'hallway' ? -value : value;
				var radians = -tilt * Math.PI / 6 * view.parameter('perspective',line,1,sample.lane);
				sample.z -= Math.abs(distance) * tilt;
				sample.y += y * (Math.cos(radians) - 1);
				sample.z += y * Math.sin(radians);
			case 'fieldSkewX','fieldSkewY':
				var shear = Math.tan(value * Math.PI / 180);
				if (name == 'fieldSkewX') sample.x += (sample.y - view.pivotY) * shear;
				else sample.y += (sample.x - (sample.laneCenterX == null ? view.pivotX : sample.laneCenterX)) * shear;
			case 'fieldX','worldX': sample.x += value;
			case 'fieldY','worldY': sample.y += value;
			case 'fieldZ','worldZ': sample.z += value;
			case 'fieldRoll','fieldPitch','fieldYaw','fieldScaleX','fieldScaleY','worldPitch','worldYaw','worldRoll',
				'rotateX','rotateY','rotateZ','legacyRotateX','legacyRotateY','legacyRotateZ',
				'centerRotateX','centerRotateY','centerRotateZ','legacyLocalRotateX','legacyLocalRotateY','legacyLocalRotateZ':
				var legacy = name.indexOf('legacy') == 0;
				var positionOnly = name.indexOf('field') != 0 && name.indexOf('world') != 0;
				var originX = sample.laneCenterX == null ? view.pivotX : sample.laneCenterX;
				var originY = legacy && sample.laneCenterY != null ? sample.laneCenterY : view.pivotY;
				var originZ = 0.0;
				if (name.indexOf('world') == 0) {
					originX = view.camera.centerX;
					originY = view.camera.centerY;
				} else if (!positionOnly) {
					originX = view.origin('fieldOriginX', line, view.customPivot ? view.pivotX : originX);
					originY = view.origin('fieldOriginY', line, originY);
					originZ = view.origin('fieldOriginZ', line, 0);
				} else if (name.indexOf('centerRotate') == 0) {
					originX = view.camera.centerX;
					originY = view.camera.centerY;
				} else if (name.indexOf('legacyLocalRotate') == 0) {
					if (sample.receptorX != null) originX = sample.receptorX;
					if (sample.receptorY != null) originY = sample.receptorY;
				}
				var dx = sample.x - originX;
				var dy = sample.y - originY;
				var dz = sample.z - originZ;
				if (positionOnly) {
					dx -= x;
					if (!sample.sustain) dy -= y;
					if (sample.localZ != null) dz -= sample.localZ;
				}
				var angle = value * Math.PI / 180;
				var c = Math.cos(angle), s = Math.sin(angle);
				switch (name) {
					case 'fieldRoll','worldRoll','rotateZ','legacyRotateZ','centerRotateZ','legacyLocalRotateZ':
						sample.x += (c - 1) * dx - s * dy;
						sample.y += s * dx + (c - 1) * dy;
					case 'fieldPitch','worldPitch','rotateX','legacyRotateX','centerRotateX','legacyLocalRotateX':
						sample.y += (c - 1) * dy - s * dz;
						sample.z += s * dy + (c - 1) * dz;
					case 'fieldYaw','worldYaw','rotateY','legacyRotateY','centerRotateY','legacyLocalRotateY':
						sample.x += (c - 1) * dx + s * dz;
						sample.z += (c - 1) * dz - s * dx;
					case 'fieldScaleX': sample.x += dx * (value - 1);
					case 'fieldScaleY': sample.y += dy * (value - 1);
				}
		}
	}
	static inline function snap(position:Float, interval:Float):Float {
		return Math.round(position / interval) * interval - position;
	}
}
