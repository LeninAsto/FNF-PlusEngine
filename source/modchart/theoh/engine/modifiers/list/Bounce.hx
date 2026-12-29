package modchart.theoh.engine.modifiers.list;

import modchart.theoh.backend.core.ModifierParameters;

class Bounce extends Modifier {
	override public function render(curPos:Vector3, params:ModifierParameters) {
		var player = params.player;
		var speed = getPercent('bounceSpeed', player);
		var offset = getPercent('bounceOffset', player);

		var bounce = Math.abs(sin((params.curBeat + offset) * (1 + speed) * Math.PI)) * ARROW_SIZE;

		curPos.x += bounce * getPercent('bounceX', player);
		curPos.y += bounce * (getPercent('bounce', player) + getPercent('bounceY', player));
		curPos.z += bounce * getPercent('bounceZ', player);

		return curPos;
	}

	override public function shouldRun(params:ModifierParameters):Bool
		return true;

	override public function isActive(player:Int):Bool
		return getPercent('bounce', player) != 0 || getPercent('bounceX', player) != 0
			|| getPercent('bounceY', player) != 0 || getPercent('bounceZ', player) != 0;

	override public function allowOnStraightHolds():Bool
		return false;
}
