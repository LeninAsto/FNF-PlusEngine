package modchart.pmr.modifiers.scrolling;

import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class ScrollingEffect extends ChannelEffect {
	override public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var y = sample.localY == null ? 0 : sample.localY;
		var view = sample.view;
		var line = sample.line;
		var distance = sample.effectDistance;
		var size = sample.arrowSize == null ? 112.0 : sample.arrowSize;
		var height = view.camera.centerY > 0 ? view.camera.centerY * 2 : 720;
		switch (name) {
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
			case 'alternate', 'split', 'cross':
				var count = sample.laneCount;
				var quarter = count >> 2;
				var applies = switch (name) {
					case 'alternate': sample.lane % 2 != 0;
					case 'split': sample.lane >= (count >> 1);
					default: sample.lane >= quarter && sample.lane < count - quarter;
				}
				if (applies) modchart.pmr.modifiers.scrolling.ReverseEffect.reflect(sample, value);
			case 'boost','brake':
				if (distance != 0 && sample.timeDistance > 0) {
					var offset = sample.timeDistance;
					var target = name == 'boost' ? offset * 1.5 * height / (offset + height / 1.2) : offset * offset / height;
					var shift = Math.max(-400, Math.min(400, 0.75 * value * (target - offset)));
					sample.y += shift * sample.distance / distance;
				}
			case 'centered2':
				var shift = height * 0.25 * value;
				sample.y += sample.scrollSign == -1 ? -shift : shift;
			case 'centered':
				var shift = sample.scrollOffset == null ? 0 : sample.scrollOffset;
				var offset = (sample.centerOffset - shift) * value;
				sample.y += offset;
				sample.scrollOffset = shift + offset;
			case 'downscroll':
				var base = view.initialDownScroll ? 1 : 0;
				var amount = Math.max(0, Math.min(1,value));
				modchart.pmr.modifiers.scrolling.ReverseEffect.reflect(sample, Math.abs(amount - base));
			case 'xmode':
				sample.x += distance * (sample.player == 0 ? -1 : 1) * value;
			case 'randomSpeed','expand','tanExpand','boomerang':
				if (sample.receptor) return;
				var next = distance;
				if (name == 'randomSpeed') {
					if (sample.timeDistance <= 0 || value <= 0) return;
					var source = sample.sourceTime == null ? sample.timeDistance + songTime : sample.sourceTime;
					var seed = source * 0.001 * 12.9898 + sample.lane * 78.233 + (sample.player == null ? 0 : sample.player) * 37.719;
					var random = Math.abs(Math.sin(seed) * 43758.5453123) % 1;
					next *= Math.max(0.05, 1 + (random * 2 - 1) * value);
				} else if (name == 'boomerang') {
					var scale = Math.max(0.01, view.parameter('boomerangHeight',line,1,sample.lane));
					next += (distance * 0.5 - distance * distance / (height * scale)) * value;
				} else {
					var frequency = Math.max(0,view.parameter(name + 'Period',line,3,sample.lane)) * (1 + view.parameter(name + 'Speed',line,0,sample.lane));
					var angle = songTime * 0.001 * frequency + view.parameter(name + 'Offset',line,0,sample.lane);
					var wave = name == 'expand' ? (Math.cos(angle) + 1) * 0.5 : (Math.max(-4,Math.min(4,Math.tan(angle))) + 4) * 0.125;
					var min = view.parameter(name + 'Min',line,0.75,sample.lane);
					var max = view.parameter(name + 'Max',line,1.75,sample.lane);
					next *= 1 + (min + (max - min) * wave - 1) * value;
				}
				var sign = sample.scrollSign == -1 ? -1 : 1;
				sample.y += (next - distance) * sign;
				sample.distance += (next - distance) * sign;
				sample.effectDistance = next;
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
				var baseY = sample.scrollBaseY == null ? sample.y - y : sample.scrollBaseY;
				sample.y += (target - baseY) * value;
				if (Math.floor(cycle) % 2 != index % 2) sample.opacity *= 1 - 0.7 * Math.max(0, Math.min(1, value));
			case 'scrollAngleX','scrollAngleY','scrollAngleZ','curvedScrollX','curvedScrollY','curvedScrollZ':
				var degrees = value;
				if (name.indexOf('curved') == 0)
					degrees *= (sample.rawDistance == null ? sample.distance : sample.rawDistance) * 0.25
						* (1 + view.parameter('curvedScrollPeriod',line,0,sample.lane));
				var radians = degrees * Math.PI / 180;
				switch (name) {
					case 'scrollAngleX','curvedScrollX': sample.scrollPitch += radians;
					case 'scrollAngleY','curvedScrollY': sample.scrollYaw += radians;
					default: sample.scrollRoll += radians;
				}
				rotateTravel(sample);
		}
	}

	public static function rotateTravel(sample:MotionSample) {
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
	}
}
