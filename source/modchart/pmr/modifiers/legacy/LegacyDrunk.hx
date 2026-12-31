package modchart.pmr.modifiers.legacy;
import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class LegacyDrunk implements MotionModifier {
	public function new() {}
	public function apply(sample:MotionSample, value:Float, songTime:Float):Void {
		sample.x += offset(sample, value, songTime);
	}

	public static function offset(sample:MotionSample, value:Float, songTime:Float):Float {
		var view = sample.view;
		var speed = view.parameter('drunkSpeed',sample.line,1,sample.lane);
		var size = view.parameter('drunkSize',sample.line,1,sample.lane);
		var period = view.parameter('drunkPeriod',sample.line,1,sample.lane);
		var phase = view.parameter('drunkOffset',sample.line,0,sample.lane);
		var height = view.camera.centerY > 0 ? view.camera.centerY * 2 : 720;
		var width = sample.arrowSize == null ? 112.0 : sample.arrowSize;
		var angle = songTime * 0.001 * (1 + speed) + sample.lane * 0.2 * (1 + phase);
		angle += sample.timeDistance * (1 + period) * 10 / height;
		return Math.cos(angle) * width * 0.5 * value * size;
	}
}
