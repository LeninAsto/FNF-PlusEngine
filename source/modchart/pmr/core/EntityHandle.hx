package modchart.pmr.core;

class EntityHandle {
	public final slot:Int;
	public final generation:Int;
	public function new(slot:Int, generation:Int) {
		this.slot = slot;
		this.generation = generation;
	}
}
