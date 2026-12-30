package modchart.pmr.modifiers.legacy;
import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class LegacyReverse implements MotionModifier {
	public function new() {}
	public function apply(sample:MotionSample, value:Float, songTime:Float):Void {
		if (!sample.receptor) sample.y -= 2 * sample.distance * value;
	}
}
