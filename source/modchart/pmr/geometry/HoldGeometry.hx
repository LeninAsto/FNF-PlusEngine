package modchart.pmr.geometry;

import modchart.pmr.math.MotionVector3;
import modchart.pmr.rendering.Projection;

class HoldGeometry {
	public static function align(left:MotionVector3, right:MotionVector3, next:MotionVector3, camera:Projection, sign:Float) {
		var x = (left.x + right.x) * 0.5;
		var y = (left.y + right.y) * 0.5;
		var z = (left.z + right.z) * 0.5;
		var widthX = right.x - left.x;
		var widthY = right.y - left.y;
		var widthZ = right.z - left.z;
		var width = Math.sqrt(widthX * widthX + widthY * widthY + widthZ * widthZ);
		var depth = camera.focalLength + z;
		var dx = (next.x - x) * depth - (x - camera.centerX) * (next.z - z);
		var dy = (next.y - y) * depth - (y - camera.centerY) * (next.z - z);
		var length = Math.sqrt(dx * dx + dy * dy);
		if (length < 0.000001) return;
		var factor = width * 0.5 * sign / length;
		left.set(x - dy * factor, y + dx * factor, z);
		right.set(x + dy * factor, y - dx * factor, z);
	}

	public static function extend(start:MotionVector3, direction:MotionVector3, end:MotionVector3, length:Float) {
		var dx = direction.x - start.x;
		var dy = direction.y - start.y;
		var dz = direction.z - start.z;
		var size = Math.sqrt(dx * dx + dy * dy + dz * dz);
		if (size < 0.000001) return;
		var factor = length / size;
		end.set(start.x + dx * factor, start.y + dy * factor, start.z + dz * factor);
	}
}
