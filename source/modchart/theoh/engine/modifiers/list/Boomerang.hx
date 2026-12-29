package modchart.theoh.engine.modifiers.list;

class Boomerang extends Modifier {
	override public function shouldRun(params:modchart.theoh.backend.core.ModifierParameters):Bool return false;
	override public function isActive(player:Int):Bool return false;
}
