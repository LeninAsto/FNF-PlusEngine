package modchart.pmr.views;

import modchart.pmr.rendering.Projection;

class CameraRig extends Projection {
	public var fov:Float = 60;
	public function new() {
		super(0, 0, 1, 8);
	}
	public function resize(width:Float, height:Float) {
		centerX = width * 0.5;
		centerY = height * 0.5;
		focalLength = centerY / Math.tan(Math.max(1, Math.min(170, fov)) * Math.PI / 360);
	}
}
