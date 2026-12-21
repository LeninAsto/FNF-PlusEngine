package modchart.engine.modifiers.list;

import modchart.backend.core.ModifierParameters;
import modchart.backend.core.VisualParameters;

class MiddleScroll extends Modifier {
	var valueID:Int;
	var alphaID:Int;

	public function new(pf) {
		super(pf);
		setPercent('middlescroll', Adapter.instance.getMiddleScrollLayout() ? 1 : 0, -1);
		setPercent('middlescrollAlpha', 0.35, -1);
		valueID = findID('middlescroll');
		alphaID = findID('middlescrollAlpha');
	}

	override public function render(curPos:Vector3, params:ModifierParameters) {
		final baseline = Adapter.instance.getMiddleScrollLayout() ? 1 : 0;
		curPos.x += Adapter.instance.getMiddleScrollOffset(params.player, params.lane) * (getUnsafe(valueID, params.player) - baseline);
		return curPos;
	}

	override public function visuals(data:VisualParameters, params:ModifierParameters):VisualParameters {
		if (params.player != 0 || params.isSplash) return data;
		final amount = FlxMath.bound(getUnsafe(valueID, params.player), 0, 1);
		final middleAlpha = FlxMath.bound(getUnsafe(alphaID, params.player), 0, 1);
		final initialAlpha = Adapter.instance.getMiddleScrollLayout() ? 0.35 : 1;
		data.alpha *= (1 + (middleAlpha - 1) * amount) / initialAlpha;
		return data;
	}

	override public function shouldRun(params:ModifierParameters):Bool return true;
	override public function isActive(player:Int):Bool {
		final value = getUnsafe(valueID, player);
		final baseline = Adapter.instance.getMiddleScrollLayout() ? 1 : 0;
		return value != baseline || (player == 0 && baseline == 1 && getUnsafe(alphaID, player) != 0.35);
	}
}
