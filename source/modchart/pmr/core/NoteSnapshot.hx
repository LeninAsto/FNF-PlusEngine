package modchart.pmr.core;

class NoteSnapshot {
	public final id:EntityHandle;
	public var receptor:ReceptorSnapshot;
	public var mine:Bool = false;
	public var sourceTime:Float;
	public var time:Float;
	public var distance:Float;
	public var x:Float;
	public var y:Float;
	public var sustain:Bool;
	public var sustainEnd:Bool;
	public var stepTime:Float;
	public var span:Float;
	public var trim:Float;
	public var hit:Bool;
	public var alpha:Float;
	public function new(id:EntityHandle) this.id = id;
	public function setSpan(stepTime:Float, speed:Float, clip:Bool, endHeight:Float = 0) {
		sustainEnd = endHeight > 0;
		var pixelsPerMs = 0.45 * speed;
		this.stepTime = sustainEnd && pixelsPerMs > 0 ? endHeight / pixelsPerMs : stepTime;
		span = (sustainEnd ? endHeight : stepTime * pixelsPerMs) * receptor.scrollSign;
		trim = clip && span != 0 ? Math.max(0, Math.min(1, -distance / span)) : 0;
	}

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
