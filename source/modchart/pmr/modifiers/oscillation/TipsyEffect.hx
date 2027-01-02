package modchart.pmr.modifiers.oscillation;
import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class TipsyEffect implements MotionModifier {
	public function new() {}
	public function apply(sample:MotionSample, value:Float, songTime:Float):Void {
		sample.y += offset(sample, value, songTime);
	}

	public static function offset(sample:MotionSample, value:Float, songTime:Float, axis:String = "Y"):Float {
		var view = sample.view;
		var speed = view.origin('tipsy' + axis + 'Speed',sample.line,view.parameter('tipsySpeed',sample.line,0,sample.lane),sample.lane);
		var size = view.parameter('tipsySize',sample.line,1,sample.lane);
		var period = view.parameter('tipsyPeriod',sample.line,1,sample.lane);
		var phase = view.origin('tipsy' + axis + 'Offset',sample.line,view.parameter('tipsyOffset',sample.line,0,sample.lane),sample.lane);
		var width = sample.arrowSize == null ? 112.0 : sample.arrowSize;
		var angle = songTime * 0.001 * 1.2 * (1 + speed) + sample.lane * 1.8 * (1 + phase) * period;
		return Math.cos(angle) * width * 0.4 * value * size;
	}
}
