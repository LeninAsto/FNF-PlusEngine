package modchart.theoh.engine.modifiers.list;

import modchart.theoh.backend.core.ModifierParameters;

class LegacyLocalRotate extends Rotate {
	final legacyOrigin:Vector3 = new Vector3();

	override public function getOrigin(curPos:Vector3, params:ModifierParameters):Vector3 {
		final lane = Math.round(getKeyCount(params.player) * 0.5);
		legacyOrigin.setTo(getReceptorX(lane, params.player), getReceptorY(lane, params.player), 0);
		return legacyOrigin;
	}

	override public function getRotateName():String return 'legacyLocalRotate';
}
