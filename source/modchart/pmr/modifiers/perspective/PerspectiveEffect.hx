package modchart.pmr.modifiers.perspective;

import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;

class PerspectiveEffect extends ChannelEffect {
	override public function apply(sample:MotionSample, value:Float, songTime:Float) {
		var view = sample.view;
		var line = sample.line;
		switch (name) {
			case 'hallway','distant','incoming','space','perspectiveTilt','perspectiveSkew':
				var tilt = name == 'hallway' || name == 'incoming' ? -value : name == 'perspectiveSkew' ? 0 : value;
				var strength = view.parameter('perspective',line,1,sample.lane);
				var travel = sample.timeDistance * (sample.pixelsPerMs == null ? 0.45 : sample.pixelsPerMs);
				if (name == 'incoming' || name == 'space' || name == 'perspectiveSkew')
					sample.x += travel * value * (sample.player == 0 ? -1 : 1) * 0.35 * strength;
				sample.z -= Math.abs(travel) * tilt * strength;
				ChannelEffect.rotateLocal(sample, -tilt * 30 * strength, 'X');
		}
	}
}
