package modchart.pmr.modifiers.legacy;
import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class LegacyDrunk implements MotionModifier {
	public function new() {}
	public function apply(sample:MotionSample, value:Float, songTime:Float):Void {
		sample.x += Math.sin(songTime * 0.001 + sample.lane * 0.2 + sample.distance * 0.01) * 40 * value;
	}
}
