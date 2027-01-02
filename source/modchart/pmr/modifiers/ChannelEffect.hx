package modchart.pmr.modifiers;

import modchart.pmr.modifiers.MotionModifier.MotionSample;

class ChannelEffect implements MotionModifier {
	public final name:String;
	public var neutral(default,null):Float;
	public function new(name:String) {
		this.name = name;
		neutral = switch (name) {
			case 'cmod','mmod': -1;
			case 'scale', 'scaleX', 'scaleY', 'alpha', 'xmod', 'fieldScaleX', 'fieldScaleY', 'fieldScale', 'worldScaleX','worldScaleY','worldScaleZ','laneSpacing', 'perspective': 1;
			default: 0;
		}
	}

	public function apply(sample:MotionSample, value:Float, songTime:Float):Void {}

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

}
