package modchart.theoh.engine.modifiers.list;

import modchart.theoh.backend.core.ModifierParameters;

class StraightHolds extends Modifier {
	override public function shouldRun(params:ModifierParameters):Bool
		return false;
}