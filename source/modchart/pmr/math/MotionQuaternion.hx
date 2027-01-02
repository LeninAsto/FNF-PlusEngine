package modchart.pmr.math;

class MotionQuaternion {
	public var x:Float;
	public var y:Float;
	public var z:Float;
	public var w:Float;

	public function new(x:Float = 0, y:Float = 0, z:Float = 0, w:Float = 1) {
		this.x = x;
		this.y = y;
		this.z = z;
		this.w = w;
	}

	public static function fromEuler(pitch:Float, yaw:Float, roll:Float):MotionQuaternion {
		return new MotionQuaternion().setEuler(pitch,yaw,roll);
	}

	public function setEuler(pitch:Float, yaw:Float, roll:Float):MotionQuaternion {
		var p = pitch * Math.PI / 360;
		var y = yaw * Math.PI / 360;
		var r = roll * Math.PI / 360;
		var sp = Math.sin(p), cp = Math.cos(p);
		var sy = Math.sin(y), cy = Math.cos(y);
		var sr = Math.sin(r), cr = Math.cos(r);
		x = sp * cy * cr - cp * sy * sr;
		y = cp * sy * cr + sp * cy * sr;
		z = cp * cy * sr - sp * sy * cr;
		w = cp * cy * cr + sp * sy * sr;
		return this;
	}

	public function rotate(point:MotionVector3, out:MotionVector3):Void {
		var tx = 2 * (y * point.z - z * point.y);
		var ty = 2 * (z * point.x - x * point.z);
		var tz = 2 * (x * point.y - y * point.x);
		var px = point.x + w * tx + y * tz - z * ty;
		var py = point.y + w * ty + z * tx - x * tz;
		var pz = point.z + w * tz + x * ty - y * tx;
		out.x = px;
		out.y = py;
		out.z = pz;
	}
}
