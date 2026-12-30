package modchart.pmr.core;

class NoteSnapshot {
	public final id:EntityHandle;
	public var receptor:ReceptorSnapshot;
	public var sourceTime:Float;
	public var time:Float;
	public var distance:Float;
	public var x:Float;
	public var y:Float;
	public var sustain:Bool;
	public var hit:Bool;
	public var alpha:Float;
	public function new(id:EntityHandle) this.id = id;
	public function capture(receptor:ReceptorSnapshot, time:Float, distance:Float, x:Float, y:Float, sustain:Bool, hit:Bool, alpha:Float) {
		this.receptor = receptor;
		this.time = time;
		this.distance = distance;
		this.x = x;
		this.y = y;
		this.sustain = sustain;
		this.hit = hit;
		this.alpha = alpha;
	}
}
