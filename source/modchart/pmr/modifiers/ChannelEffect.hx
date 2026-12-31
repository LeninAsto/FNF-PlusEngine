package modchart.pmr.modifiers;

import modchart.pmr.modifiers.MotionModifier.MotionSample;

class ChannelEffect implements MotionModifier {
	public final name:String;
	public final neutral:Float;
	public function new(name:String) {
		this.name = name;
		neutral = switch (name) {
			case 'cmod','mmod': -1;
			case 'scale', 'scaleX', 'scaleY', 'alpha', 'xmod', 'fieldScaleX', 'fieldScaleY', 'fieldScale', 'worldScaleX','worldScaleY','worldScaleZ','laneSpacing', 'perspective': 1;
			default: 0;
		}
	}

	public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var x = sample.localX == null ? 0 : sample.localX;
		var y = sample.localY == null ? 0 : sample.localY;
		var view = sample.view;
		var line = sample.line;
		var distance = sample.effectDistance;
		var size = sample.arrowSize == null ? 112.0 : sample.arrowSize;
		var height = view.camera.centerY > 0 ? view.camera.centerY * 2 : 720;
		switch (name) {
			case 'laneSpacing': sample.x += sample.laneOffset * (value - 1);
			case 'fieldScale':
				var centerX = sample.laneCenterX == null ? view.pivotX : sample.laneCenterX;
				sample.x += (sample.x - view.origin('fieldOriginX',line,centerX)) * (value - 1);
				sample.y += (sample.y - view.origin('fieldOriginY',line,view.pivotY)) * (value - 1);
			case 'x': sample.x += value;
			case 'y': sample.y += value;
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
			case 'angleX','angleY','angleZ','confusion','confusionX','confusionY','confusionOffset','confusionOffsetX','confusionOffsetY':
				var axis = StringTools.endsWith(name,'X') ? 'X' : StringTools.endsWith(name,'Y') ? 'Y' : 'Z';
				rotateLocal(sample, value, axis);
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
				scaleLocal(sample, 1 - value * 0.5, 1 - value * 0.5);
			case 'alpha': Visibility.fade(sample, name, value);
			case 'stealth': if (!sample.receptor) Visibility.fade(sample, name, 1 - value);
			case 'cmod','mmod':
				if (!sample.receptor && value >= 0 && sample.sampleTime != null && sample.songTime != null) {
					if (name == 'mmod') {
						var cmod = view.parameter('cmod',line,-1,sample.lane);
						var speed = cmod >= 0 ? cmod : sample.pixelsPerMs == null ? 0.45 : sample.pixelsPerMs;
						value = Math.min(value, speed);
					}
					var sign = sample.scrollSign == -1 ? -1 : 1;
					var travel = (sample.sampleTime - sample.songTime) * value * sign;
					sample.y += travel - sample.distance;
					sample.distance = travel;
					sample.effectDistance = travel * sign;
				}
			case 'xmod':
				sample.y += sample.distance * (value - 1);
				sample.distance *= value;
				sample.effectDistance *= value;
				if (sample.sustainEnd == true && value < 0) {
					sample.y -= 2 * y;
					sample.localY = -y;
				}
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
					if (Math.sin(phase) * 0.5 + 0.5 < view.parameter('blinkDuty',line,0.5,sample.lane)) Visibility.fade(sample, name, 1 - value);
				}
			case 'bumpyTan','bumpyTanX','bumpyTanY':
				var period = Math.max(0.01, 24 * (1 + view.parameter(name + 'Period',line,0,sample.lane)));
				var phase = (sample.timeDistance + view.parameter(name + 'Offset',line,0,sample.lane) * 100) / period;
				var shift = tangent(sample,phase) * 40 * value;
				if (name == 'bumpyTanX') sample.x += shift;
				else if (name == 'bumpyTanY') sample.y += shift;
				else sample.z += shift;
			case 'drunkTan':
				var speed = 1 + view.parameter('drunkTanSpeed',line,0,sample.lane);
				var period = 1 + view.parameter('drunkTanPeriod',line,0,sample.lane);
				var phase = songTime * 0.001 * speed + sample.lane * 0.2 + sample.timeDistance * 10 * period / height;
				sample.x += tangent(sample,phase + view.parameter('drunkTanOffset',line,0,sample.lane)) * size * 0.5 * value;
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
			case 'invert':
				var flip = view.parameter('flip',line,0,sample.lane);
				var pair = sample.flippedPairOffset == null ? -sample.invertOffset : sample.flippedPairOffset;
				sample.x += (sample.invertOffset + (pair - sample.invertOffset) * flip) * value;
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
			case 'tornado':
				var radius = size * ((sample.laneCount == null ? 4 : sample.laneCount) - 1) * 0.5;
				var laneX = sample.laneOffset == null ? sample.lane * size - radius : sample.laneOffset;
				if (radius > 0) {
					var phase = Math.acos(Math.max(-1, Math.min(1, laneX / radius)));
					phase += sample.timeDistance * 4.8 / height * (1 + view.parameter('tornadoPeriod',line,0,sample.lane));
					phase += view.parameter('tornadoOffset',line,0,sample.lane);
					sample.x += (Math.cos(phase) * radius - laneX) * value * view.parameter('tornadoSize',line,1,sample.lane);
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
			case 'zigzag': sample.x += Math.asin(Math.sin(distance * 0.01)) * 32 * value;
			case 'sawtooth','sawtoothY','sawtoothZ':
				var period = Math.max(0.01, 1 + view.parameter(name + 'Period',line,0,sample.lane));
				var phase = (sample.timeDistance + view.parameter(name + 'Offset',line,0,sample.lane) * 100) / (2 * size * period);
				var shift = size * (phase - Math.floor(phase)) * value;
				if (name == 'sawtoothY') sample.y += shift;
				else if (name == 'sawtoothZ') sample.z += shift;
				else sample.x += shift;
			case 'spiralaxis':
				var phase = distance * 0.01;
				sample.x += Math.sin(phase) * 64 * value;
				sample.z += (Math.cos(phase) - 1) * 64 * value;
			case 'boost','brake':
				if (distance != 0 && sample.timeDistance > 0) {
					var offset = sample.timeDistance;
					var target = name == 'boost' ? offset * 1.5 * height / (offset + height / 1.2) : offset * offset / height;
					var shift = Math.max(-400, Math.min(400, 0.75 * value * (target - offset)));
					sample.y += shift * sample.distance / distance;
				}
			case 'wave':
				var phase = sample.timeDistance / 96 * view.parameter('wavePeriod',line,1,sample.lane) + view.parameter('waveOffset',line,0,sample.lane);
				var direction = sample.scrollSign == -1 ? -1 : 1;
				if (sample.distance * direction < 0) direction = -direction;
				sample.y += direction * Math.sin(phase) * 20 * value * view.parameter('waveSize',line,1,sample.lane);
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
					Visibility.fade(sample, name, 1 - Math.max(0, Math.min(1, value)) * (name == 'hidden' ? 1 - fade : fade));
				}
			case 'dark': if (sample.receptor) Visibility.fade(sample, name, 1 - value);
			case 'skewX':
				var shift = y * Math.tan(value * Math.PI / 180);
				sample.x += shift;
				sample.localX = x + shift;
			case 'skewY':
				var shift = x * Math.tan(value * Math.PI / 180);
				sample.y += shift;
				sample.localY = y + shift;
			case 'opponentSwap': sample.x += sample.swapOffset * value;
			case 'centered2':
				var shift = height * 0.25 * value;
				sample.y += sample.scrollSign == -1 ? -shift : shift;
			case 'centered':
				var shift = sample.scrollOffset == null ? 0 : sample.scrollOffset;
				var offset = (sample.centerOffset - shift) * value;
				sample.y += offset;
				sample.scrollOffset = shift + offset;
			case 'drunkY': sample.y += modchart.pmr.modifiers.legacy.LegacyDrunk.offset(sample,value,songTime);
			case 'drunkZ': sample.z += modchart.pmr.modifiers.legacy.LegacyDrunk.offset(sample,value,songTime);
			case 'tipsyX': sample.x += modchart.pmr.modifiers.legacy.LegacyTipsy.offset(sample,value,songTime);
			case 'tipsyZ': sample.z += modchart.pmr.modifiers.legacy.LegacyTipsy.offset(sample,value,songTime);
			case 'dizzy','twirl','roll':
				var degrees = sample.timeDistance * 0.1 * value * (1 + view.parameter(name + 'Speed',line,0,sample.lane));
				if (sample.sustain) degrees *= view.parameter('dizzyHolds',line,1,sample.lane);
				rotateLocal(sample, degrees, name == 'dizzy' ? 'Z' : name == 'twirl' ? 'Y' : 'X');
			case 'tinyX': scaleLocal(sample, 1 - value * 0.5, 1);
			case 'tinyY': scaleLocal(sample, 1, 1 - value * 0.5);
			case 'tinyZ': sample.z += 128 * value;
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
				var travelY = sample.travelX == 0 && sample.travelY == 0 && sample.travelZ == 0 ? sample.distance : sample.travelY;
				var baseY = sample.receptorY == null ? sample.y - y - travelY : sample.receptorY;
				var offsetY = sample.y - y - baseY - (sample.scrollOffset == null ? 0 : sample.scrollOffset) - travelY;
				var targetX = view.camera.centerX + (c * radius + s * offsetY) * 0.7875;
				var targetY = view.camera.centerY + (s * radius + c * offsetY) * 0.6125;
				sample.x += (targetX - (sample.x - x)) * value;
				sample.y += (targetY - (sample.y - y)) * value;
				var pulse = 0.6 * Math.pow(1 - (sample.beat - Math.floor(sample.beat)), 3) * Math.max(0, Math.min(1, value));
				scaleLocal(sample, 1 + pulse, 1 + pulse);
			case 'parabola': sample.x += distance * distance * 0.001 * value;
			case 'spiral':
				sample.x += Math.sin(distance * 0.01) * distance * 0.3 * value;
				sample.z += Math.cos(distance * 0.01) * distance * 0.3 * value;
			case 'sway': sample.x += Math.sin(sample.beat * Math.PI * 0.5) * 64 * value;
			case 'wiggle': sample.x += Math.sin(distance * 0.04 + sample.beat * Math.PI) * 16 * value;
			case 'boomerang': sample.y -= distance * Math.abs(distance) / 720 * value;
			case 'receptorScroll':
				var beatTime = sample.beatDuration == null || sample.beatDuration <= 0 ? 500 : sample.beatDuration;
				var cycle = sample.songTime == null ? sample.beat / 4 : sample.songTime / (beatTime * 4);
				var position = cycle + (sample.sampleTime == null || sample.songTime == null ? 0 : (sample.sampleTime - sample.songTime) / (beatTime * 4));
				var index = Math.floor(position);
				var progress = position - index;
				var startBottom = view.parameter('receptorScrollStart',line,1,sample.lane) != 0;
				if ((index % 2 == 0) == startBottom) progress = 1 - progress;
				var travel = sample.reverseTravel == null ? height - 200 : sample.reverseTravel;
				var origin = sample.receptorY == null ? 50 + size * 0.5 : sample.receptorY;
				var target = Math.min(origin, origin + travel) + Math.abs(travel) * progress;
				sample.y += (target - (sample.y - y)) * value;
				if (Math.floor(cycle) % 2 != index % 2) sample.opacity *= 1 - 0.7 * Math.max(0, Math.min(1, value));
			case 'scrollAngleX','scrollAngleY','scrollAngleZ','curvedScrollX','curvedScrollY','curvedScrollZ':
				var degrees = value;
				if (name.indexOf('curved') == 0)
					degrees *= sample.timeDistance * 0.25 * (1 + view.parameter('curvedScrollPeriod',line,0,sample.lane));
				var radians = degrees * Math.PI / 180;
				switch (name) {
					case 'scrollAngleX','curvedScrollX': sample.scrollPitch += radians;
					case 'scrollAngleY','curvedScrollY': sample.scrollYaw += radians;
					default: sample.scrollRoll += radians;
				}
				var oldY = sample.travelX == 0 && sample.travelY == 0 && sample.travelZ == 0 ? sample.distance : sample.travelY;
				var rolledX = -sample.distance * Math.sin(sample.scrollRoll);
				var rolledY = sample.distance * Math.cos(sample.scrollRoll);
				var depth = -rolledX * Math.sin(sample.scrollYaw);
				var c = Math.cos(sample.scrollPitch), s = Math.sin(sample.scrollPitch);
				var nextX = rolledX * Math.cos(sample.scrollYaw);
				var nextY = rolledY * c - depth * s;
				var nextZ = rolledY * s + depth * c;
				sample.x += nextX - sample.travelX;
				sample.y += nextY - oldY;
				sample.z += nextZ - sample.travelZ;
				sample.travelX = nextX;
				sample.travelY = nextY;
				sample.travelZ = nextZ;
			case 'hallway','distant','incoming','space','perspectiveTilt','perspectiveSkew':
				var tilt = name == 'hallway' || name == 'incoming' ? -value : name == 'perspectiveSkew' ? 0 : value;
				var strength = view.parameter('perspective',line,1,sample.lane);
				var travel = sample.timeDistance * (sample.pixelsPerMs == null ? 0.45 : sample.pixelsPerMs);
				if (name == 'incoming' || name == 'space' || name == 'perspectiveSkew')
					sample.x += travel * value * (sample.player == 0 ? -1 : 1) * 0.35 * strength;
				sample.z -= Math.abs(travel) * tilt * strength;
				rotateLocal(sample, -tilt * 30 * strength, 'X');
			case 'fieldSkewX','fieldSkewY':
				var shear = Math.tan(value * Math.PI / 180);
				if (name == 'fieldSkewX') sample.x += (sample.y - view.pivotY) * shear;
				else sample.y += (sample.x - (sample.laneCenterX == null ? view.pivotX : sample.laneCenterX)) * shear;
			case 'fieldX','worldX','worldViewX': sample.x += value;
			case 'fieldY','worldY','worldViewY': sample.y += value;
			case 'fieldZ','worldZ','fieldDepth','worldViewZ': sample.z += value;
			case 'worldScaleX','worldScaleY','worldScaleZ','fieldRotateX','fieldRotateY','fieldRotateZ','worldViewPitch','fieldRoll','fieldPitch','fieldYaw','fieldScaleX','fieldScaleY','worldPitch','worldYaw','worldRoll',
				'rotateX','rotateY','rotateZ','legacyRotateX','legacyRotateY','legacyRotateZ',
				'centerRotateX','centerRotateY','centerRotateZ','legacyLocalRotateX','legacyLocalRotateY','legacyLocalRotateZ':
				var legacy = name.indexOf('legacy') == 0;
				var positionOnly = name.indexOf('field') != 0 && name.indexOf('world') != 0;
				var originX = sample.laneCenterX == null ? view.pivotX : sample.laneCenterX;
				var originY = legacy && sample.laneCenterY != null ? sample.laneCenterY : view.pivotY;
				var originZ = 0.0;
				if (name.indexOf('world') == 0) {
					originX = view.camera.centerX + view.parameter('worldOriginX',line);
					originY = view.camera.centerY + view.parameter('worldOriginY',line);
					originZ = view.parameter('worldOriginZ',line);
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
					case 'fieldRotateZ','fieldRoll','worldRoll','rotateZ','legacyRotateZ','centerRotateZ','legacyLocalRotateZ':
						sample.x += (c - 1) * dx - s * dy;
						sample.y += s * dx + (c - 1) * dy;
					case 'fieldRotateX','fieldPitch','worldPitch','worldViewPitch','rotateX','legacyRotateX','centerRotateX','legacyLocalRotateX':
						sample.y += (c - 1) * dy - s * dz;
						sample.z += s * dy + (c - 1) * dz;
					case 'fieldRotateY','fieldYaw','worldYaw','rotateY','legacyRotateY','centerRotateY','legacyLocalRotateY':
						sample.x += (c - 1) * dx + s * dz;
						sample.z += (c - 1) * dz - s * dx;
					case 'fieldScaleX','worldScaleX': sample.x += dx * (value - 1);
					case 'fieldScaleY','worldScaleY': sample.y += dy * (value - 1);
					case 'worldScaleZ': sample.z += dz * (value - 1);
				}
		}
	}
	static function tangent(sample:MotionSample, phase:Float):Float {
		var limit = Math.max(0.1, Math.abs(sample.view.parameter('tangentLimit',sample.line,4,sample.lane)));
		var wave = sample.view.parameter('cosecant',sample.line,0,sample.lane) > 0.5 ? 1 / Math.sin(phase) : Math.tan(phase);
		return Math.max(-limit, Math.min(limit, wave));
	}

	public static function scaleLocal(sample:MotionSample, sx:Float, sy:Float) {
		var x = sample.localX == null ? 0 : sample.localX;
		var y = sample.localY == null ? 0 : sample.localY;
		sample.localX = x * sx;
		sample.localY = y * sy;
		sample.x += sample.localX - x;
		sample.y += sample.localY - y;
	}

	public static function rotateLocal(sample:MotionSample, degrees:Float, axis:String) {
		if (degrees == 0) return;
		var x = sample.localX == null ? 0 : sample.localX;
		var y = sample.localY == null ? 0 : sample.localY;
		var z = sample.localZ == null ? 0 : sample.localZ;
		var radians = degrees * Math.PI / 180;
		var c = Math.cos(radians), s = Math.sin(radians);
		switch (axis) {
			case 'X':
				sample.localY = c * y - s * z;
				sample.localZ = s * y + c * z;
				sample.y += sample.localY - y;
				sample.z += sample.localZ - z;
			case 'Y':
				sample.localX = c * x + s * z;
				sample.localZ = c * z - s * x;
				sample.x += sample.localX - x;
				sample.z += sample.localZ - z;
			default:
				sample.localX = c * x - s * y;
				sample.localY = s * x + c * y;
				sample.x += sample.localX - x;
				sample.y += sample.localY - y;
		}
	}

	static inline function snap(position:Float, interval:Float):Float {
		return Math.round(position / interval) * interval - position;
	}
}
