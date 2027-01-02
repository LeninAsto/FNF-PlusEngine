package modchart.pmr.modifiers.trajectory;

import modchart.pmr.math.MotionVector3;
import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class ShapeEffect extends ChannelEffect {
	final points:Array<MotionVector3> = [];
	final distances:Array<Float> = [];
	var loaded = false;

	function load() {
		loaded = true;
		var file = name == 'eyeShape' ? 'modchart/eyeShape.csv' : 'modchart/arrowShape.csv';
		#if openfl
		var data = backend.Paths.getTextFromFile(file);
		#elseif sys
		var data = sys.FileSystem.exists('assets/' + file) ? sys.io.File.getContent('assets/' + file) : null;
		#else
		var data:String = null;
		#end
		if (data == null) return;
		var scale = name == 'eyeShape' ? 600 : 200;
		for (row in data.split('\n')) {
			var fields = row.split(';');
			if (fields.length < 3) continue;
			var x = Std.parseFloat(fields[0]) * scale;
			var y = Std.parseFloat(fields[1]) * scale;
			var z = Std.parseFloat(fields[2]) * scale;
			if (!Math.isFinite(x) || !Math.isFinite(y) || !Math.isFinite(z)) continue;
			var length = 0.0;
			if (points.length > 0) {
				var previous = points[points.length - 1];
				var dx = x - previous.x, dy = y - previous.y, dz = z - previous.z;
				length = distances[distances.length - 1] + Math.sqrt(dx * dx + dy * dy + dz * dz);
			}
			points.push(new MotionVector3(x, y, z));
			distances.push(length);
		}
	}

	override public function apply(sample:MotionSample, value:Float, songTime:Float) {
		if (name == 'arrowShape' && sample.receptor) return;
		if (!loaded) load();
		if (points.length < 2) return;
		var eye = name == 'eyeShape';
		var progress = sample.timeDistance / (eye ? 2000 : 1500);
		var last = points.length - 1;
		var index = 0;
		var ratio = 0.0;
		if (name == 'arrowShape') {
			var position = Math.min(1, Math.max(0, progress)) * last;
			index = Std.int(Math.min(last - 1, Math.floor(position)));
			ratio = position - index;
		} else if (progress >= 0 && progress <= 1) {
			var distance = progress * distances[last];
			var high = last;
			while (high - index > 1) {
				var mid = (high + index) >> 1;
				if (distances[mid] <= distance) index = mid;
				else high = mid;
			}
			var span = distances[high] - distances[index];
			if (span > 0) ratio = (distance - distances[index]) / span;
		}
		var a = points[index], b = points[index + 1];
		var x = sample.view.camera.centerX + (eye ? -536 : 0) + a.x + (b.x - a.x) * ratio;
		var y = sample.view.camera.centerY + (eye ? 20 : 280) + a.y + (b.y - a.y) * ratio;
		var z = a.z + (b.z - a.z) * ratio;
		if (name == 'schmovinArrowShape') z += sample.lane * sample.view.parameter('schmovinArrowShapeOffset', sample.line, 0, sample.lane);
		sample.x += (x - sample.x + (sample.localX == null ? 0 : sample.localX)) * value;
		sample.y += (y - sample.y + (sample.localY == null ? 0 : sample.localY)) * value;
		sample.z += (eye ? z - sample.z + (sample.localZ == null ? 0 : sample.localZ) : z) * value;
	}
}
