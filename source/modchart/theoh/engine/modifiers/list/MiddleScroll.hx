package modchart.theoh.engine.modifiers.list;

import modchart.theoh.backend.core.ModifierParameters;
import modchart.theoh.backend.core.VisualParameters;

class MiddleScroll extends Modifier {
	var valueID:Int;
	var alphaID:Int;

	public function new(pf) {
		super(pf);
		setPercent('middlescroll', Manager.middleScroll() ? 1 : 0, -1);
		setPercent('middlescrollAlpha', 0.35, -1);
		valueID = findID('middlescroll');
		alphaID = findID('middlescrollAlpha');
	}

	override public function render(curPos:Vector3, params:ModifierParameters) {
		final baseline = Manager.middleScroll() ? 1 : 0;
		final offset = PlayState.STRUM_X_MIDDLESCROLL - PlayState.STRUM_X;
		final shift = switch (params.player)
		{
			case 0: offset + 310 + (params.lane > 1 ? states.play.HudSafeZone.width() / 2 + 25 : 0);
			case 1: offset;
			default: 0;
		};
		curPos.x += shift * (getUnsafe(valueID, params.player) - baseline);
		return curPos;
	}

	override public function visuals(data:VisualParameters, params:ModifierParameters):VisualParameters {
		if (params.player != 0 || params.isSplash) return data;
		final amount = FlxMath.bound(getUnsafe(valueID, params.player), 0, 1);
		final middleAlpha = FlxMath.bound(getUnsafe(alphaID, params.player), 0, 1);
		final initialAlpha = Manager.middleScroll() ? 0.35 : 1;
		data.alpha *= (1 + (middleAlpha - 1) * amount) / initialAlpha;
		return data;
	}

	override public function shouldRun(params:ModifierParameters):Bool return true;
	override public function isActive(player:Int):Bool {
		final value = getUnsafe(valueID, player);
		final baseline = Manager.middleScroll() ? 1 : 0;
		return value != baseline || (player == 0 && baseline == 1 && getUnsafe(alphaID, player) != 0.35);
	}
}
