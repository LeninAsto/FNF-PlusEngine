package modchart.pmr.modifiers.trajectory;

import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class TrajectoryEffect extends ChannelEffect {
	override public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var x = sample.localX == null ? 0 : sample.localX;
		var y = sample.localY == null ? 0 : sample.localY;
		var view = sample.view;
		var line = sample.line;
		var distance = sample.effectDistance;
		var size = sample.arrowSize == null ? 112.0 : sample.arrowSize;
		var height = view.camera.centerY > 0 ? view.camera.centerY * 2 : 720;
		switch (name) {
			case 'cubicX','cubicY','cubicZ','parabola','parabolaY','parabolaZ':
				var t = sample.timeDistance / height + view.parameter(name + 'Offset',line,0,sample.lane);
				var shift = t * t * size * value;
				if (StringTools.startsWith(name,'cubic')) shift *= t;
				if (StringTools.endsWith(name,'Y')) sample.y += shift;
				else if (StringTools.endsWith(name,'Z')) sample.z += shift;
				else sample.x += shift;
			case 'attenuate','attenuateY','attenuateZ':
				var axis = name == 'attenuate' ? 'attenuateX' : name;
				var offset = view.parameter(axis + 'Offset',line,0,sample.lane) * size;
				var factor = value * Math.max(0,sample.timeDistance + offset) / height;
				if (name == 'attenuateZ') sample.z += (sample.z - (sample.localZ == null ? 0 : sample.localZ)) * factor;
				else if (name == 'attenuateY') sample.y += (sample.y - y - (sample.receptorY == null ? sample.y - y - sample.distance : sample.receptorY)) * factor;
				else sample.x += (sample.x - x - (sample.receptorX == null ? sample.x - x : sample.receptorX)) * factor;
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
			case 'tornado','tornadoY','tornadoZ':
				var phase = sample.timeDistance * 4.8 / height * (1 + view.parameter('tornadoPeriod',line,0,sample.lane))
					+ view.parameter('tornadoOffset',line,0,sample.lane);
				if (name == 'tornado') {
					var width = size * (1.5 - sample.lane);
					sample.x += (1 - Math.cos(phase)) * width * value * view.parameter('tornadoSize',line,1,sample.lane);
				} else {
					phase = phase * (1 + view.parameter(name + 'Period',line,0,sample.lane)) + view.parameter(name + 'Offset',line,0,sample.lane);
					if (name == 'tornadoY') sample.y += Math.sin(phase) * size * 1.5 * value;
					else sample.z += Math.cos(phase) * size * 1.5 * value;
				}
			case 'schmovinTornado':
				var column = sample.lane * Math.PI / 3;
				sample.x += (Math.cos(column) - Math.cos(sample.timeDistance / 135 - column)) * size * 1.5 * value;
			case 'spiralaxis':
				var phase = distance * 0.01;
				sample.x += Math.sin(phase) * 64 * value;
				sample.z += (Math.cos(phase) - 1) * 64 * value;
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
				ChannelEffect.scaleLocal(sample, 1 + pulse, 1 + pulse);
			case 'spiral','counterClockWise','infinite':
				var beatTime = sample.beatDuration == null || sample.beatDuration <= 0 ? 500 : sample.beatDuration;
				var beat = sample.beat == null ? songTime / beatTime : sample.beat;
				var time = sample.timeDistance;
				var targetX = view.camera.centerX;
				var targetY = view.camera.centerY;
				var targetZ = 0.0;
				if (name == 'infinite') {
					var phase = -time * Math.PI * 0.001 + (sample.lane % 2 == 0 ? 1 : -1) * Math.PI * 0.5;
					var factor = 2 / (3 - Math.cos(phase * 2));
					targetX += factor * Math.cos(phase) * 580;
					targetY += factor * Math.sin(phase * 2) * 375;
				} else if (name == 'counterClockWise') {
					var phase = (songTime + time) / beatTime * Math.PI * 0.25;
					var radius = 200 + size * (sample.lane - 1.5) * Math.cos(phase / 16);
					targetX += Math.cos(phase) * radius;
					targetY += Math.sin(phase) * radius;
				} else {
					var radius = -time * 0.25 + view.parameter('spiralDist',line,0,sample.lane) * sample.lane;
					var phase = -time / beatTime * Math.PI;
					targetX += Math.cos(phase + sample.beat * Math.PI * 0.25) * radius;
					targetY += Math.sin(phase - sample.beat * Math.PI * 0.25) * radius;
					targetZ = (radius / (height * 2) - 1) * 1000;
				}
				sample.x += (targetX - sample.x + x) * value;
				sample.y += (targetY - sample.y + y) * value;
				sample.z += (targetZ - sample.z + (sample.localZ == null ? 0 : sample.localZ)) * value;
		}
	}
}
