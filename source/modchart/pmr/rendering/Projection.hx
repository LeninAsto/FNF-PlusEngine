package modchart.pmr.rendering;
import modchart.pmr.math.MotionVector3;

class Projection {
	public var centerX:Float;
	public var centerY:Float;
	public var focalLength:Float;
	public var near:Float;

	public function new(centerX:Float, centerY:Float, focalLength:Float, near:Float = 1) {
		if (!Math.isFinite(focalLength) || !Math.isFinite(near) || focalLength <= 0 || near <= 0) throw 'Invalid perspective camera';
		this.centerX = centerX;
		this.centerY = centerY;
		this.focalLength = focalLength;
		this.near = near;
	}

	public function project(point:MotionVector3, out:MotionVector3):Bool {
		var depth = focalLength + point.z;
		if (!Math.isFinite(point.x) || !Math.isFinite(point.y) || !Math.isFinite(depth) || point.z < near - focalLength) return false;
		var factor = focalLength / depth;
		var x = centerX + (point.x - centerX) * factor;
		var y = centerY + (point.y - centerY) * factor;
		if (!Math.isFinite(x) || !Math.isFinite(y) || !Math.isFinite(factor)) return false;
		out.x = x;
		out.y = y;
		out.z = factor;
		return true;
	}
}
