package modchart.pmr.scene;

import modchart.pmr.math.MotionQuaternion;
import modchart.pmr.math.MotionVector3;

class Transform3D {
	public var x:Float = 0;
	public var y:Float = 0;
	public var z:Float = 0;
	public var pitch:Float = 0;
	public var yaw:Float = 0;
	public var roll:Float = 0;
	public var scale:Float = 1;
	public var alpha:Float = 1;
	public var pivotX:Float = 0;
	public var pivotY:Float = 0;
	var rotation = new MotionQuaternion();
	public function new() {}

	public function prepare() {
		rotation = MotionQuaternion.fromEuler(pitch, yaw, roll);
	}

	public function apply(point:MotionVector3) {
		point.x = (point.x - pivotX) * scale;
		point.y = (point.y - pivotY) * scale;
		point.z *= scale;
		rotation.rotate(point, point);
		point.x += pivotX + x;
		point.y += pivotY + y;
		point.z += z;
	}
}
