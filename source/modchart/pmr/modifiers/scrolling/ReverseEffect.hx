package modchart.pmr.modifiers.scrolling;
import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class ReverseEffect implements MotionModifier {
	public function new() {}
	public function apply(sample:MotionSample, value:Float, songTime:Float):Void {
		reflect(sample, value);
	}

	public static function reflect(sample:MotionSample, amount:Float) {
		sample.reverseAmount += amount;
		var reverse = sample.reverseAmount;
		if (sample.view.parameter('unboundedReverse',sample.line,0,sample.lane) == 0 && reverse > 1) {
			reverse %= 2;
			if (reverse > 1) reverse = 2 - reverse;
		}
		var travel = sample.reverseTravel == null ? 0 : sample.reverseTravel;
		var extra = sample.view.parameter('reverseOffset', sample.line, 0, sample.lane);
		var shift = (travel + extra) * reverse;
		sample.y += shift - (sample.scrollOffset == null ? 0 : sample.scrollOffset);
		sample.scrollOffset = shift;
		if (!sample.receptor) {
			var signed = sample.effectDistance * (sample.scrollSign == -1 ? -1 : 1);
			var next = signed * (1 - 2 * reverse);
			sample.y += next - sample.distance;
			sample.distance = next;
			if (sample.sustainEnd == true && sample.localY != null) {
				var direction = (sample.scrollSign == -1 ? -1 : 1) * (reverse > 0.5 ? -1 : 1);
				var edge = Math.abs(sample.localY) * direction;
				sample.y += edge - sample.localY;
				sample.localY = edge;
			}
		}
	}
}
