package modchart.pmr.modifiers.legacy;
import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class LegacyTipsy implements MotionModifier {
	public function new() {}
	public function apply(sample:MotionSample, value:Float, songTime:Float):Void {
		sample.y += Math.sin(songTime * 0.001 + sample.lane * 1.8) * 40 * value;
	}
}
