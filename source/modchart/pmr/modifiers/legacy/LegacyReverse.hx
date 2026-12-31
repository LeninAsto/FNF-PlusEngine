package modchart.pmr.modifiers.legacy;
import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class LegacyReverse implements MotionModifier {
	public function new() {}
	public function apply(sample:MotionSample, value:Float, songTime:Float):Void {
		var amount = value;
		if (sample.view.parameter('unboundedReverse',sample.line,0,sample.lane) == 0 && amount > 1) {
			amount %= 2;
			if (amount > 1) amount = 2 - amount;
		}
		reflect(sample, amount);
	}

	public static function reflect(sample:MotionSample, amount:Float) {
		var travel = sample.reverseTravel == null ? 0 : sample.reverseTravel;
		var shift = sample.scrollOffset == null ? 0 : sample.scrollOffset;
		var extra = sample.view.parameter('reverseOffset', sample.line, 0, sample.lane);
		var offset = (travel + extra - 2 * shift) * amount;
		sample.scrollOffset = shift + offset;
		sample.y += offset;
		if (!sample.receptor) {
			sample.y -= 2 * sample.distance * amount;
			sample.distance *= 1 - 2 * amount;
			if (sample.sustainEnd == true && amount > 0.5) {
				sample.y -= 2 * sample.localY;
				sample.localY = -sample.localY;
			}
		}
	}
}
