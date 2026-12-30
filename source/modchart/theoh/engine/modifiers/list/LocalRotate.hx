package modchart.theoh.engine.modifiers.list;

import modchart.theoh.backend.core.ModifierParameters;

class LocalRotate extends Rotate {
	private final localOrigin:Vector3 = new Vector3();

	override public function getOrigin(curPos:Vector3, params:ModifierParameters):Vector3 {
		localOrigin.setTo(getReceptorX(params.lane, params.player) + ARROW_SIZEDIV2,
			getReceptorY(params.lane, params.player) + ARROW_SIZEDIV2, 0);
		return localOrigin;
	}

	override public function getRotateName():String
		return 'localRotate';

	override public function shouldRun(params:ModifierParameters):Bool
		return true;
}
