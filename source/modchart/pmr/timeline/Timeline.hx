package modchart.pmr.timeline;

private typedef MotionEvent = {
	var beat:Float;
	var duration:Float;
	var value:Float;
	var ease:Float->Float;
	var relative:Bool;
	var target:Float;
	var order:Int;
	var from:Float;
	var initial:Float;
}

class Timeline {
	var tracks:Map<String, Array<MotionEvent>> = [];
	var dirty:Map<String, Bool> = [];
	var nextOrder:Int = 0;

	public function new() {}

	public function add(target:String, beat:Float, duration:Float, value:Float, ease:String, initial:Float = 0, relative:Bool = false, ?curve:Float->Float):Bool {
		if (target == null || target.length == 0 || !Math.isFinite(beat) || !Math.isFinite(duration)
			|| !Math.isFinite(value) || duration < 0 || (curve == null && ease != 'linear' && ease != 'quadOut')) return false;
		var track = tracks.get(target);
		if (track == null) {
			track = [];
			tracks.set(target, track);
		}
		if (curve == null) curve = ease == 'quadOut' ? quadOut : linear;
		track.push({beat: beat, duration: duration, value: value, ease: curve, order: nextOrder++, from: 0,
			initial: initial, relative: relative, target: value});
		dirty.set(target, true);
		return true;
	}

	public function value(target:String, beat:Float, fallback:Float = 0):Float {
		if (target == null) return fallback;
		var track = tracks.get(target);
		if (track == null || track.length == 0 || !Math.isFinite(beat)) return fallback;
		prepare(target, track);
		var index = latest(track, beat);
		return index < 0 ? fallback : evaluate(track[index], beat);
	}

	public function start(target:String, beat:Float):Float {
		if (target == null) return Math.NEGATIVE_INFINITY;
		var track = tracks.get(target);
		if (track == null) return Math.NEGATIVE_INFINITY;
		prepare(target, track);
		var index = latest(track, beat);
		return index < 0 ? Math.NEGATIVE_INFINITY : track[index].beat;
	}

	static function latest(track:Array<MotionEvent>, beat:Float):Int {
		var low = 0;
		var high = track.length;
		while (low < high) {
			var mid = (low + high) >> 1;
			if (track[mid].beat <= beat) low = mid + 1; else high = mid;
		}
		return low - 1;
	}

	public function remove(target:String):Void {
		tracks.remove(target);
		dirty.remove(target);
	}

	public function clear():Void {
		tracks.clear();
		dirty.clear();
		nextOrder = 0;
	}

	function prepare(target:String, track:Array<MotionEvent>):Void {
		if (!dirty.exists(target)) return;
		track.sort((a, b) -> a.beat < b.beat ? -1 : (a.beat > b.beat ? 1 : a.order - b.order));
		for (i in 0...track.length) {
			var event = track[i];
			event.from = i == 0 ? event.initial : evaluate(track[i - 1], event.beat);
			event.target = event.relative ? event.from + event.value : event.value;
		}
		dirty.remove(target);
	}

	static function linear(p:Float):Float return p;
	static function quadOut(p:Float):Float return 1 - (1 - p) * (1 - p);

	static function evaluate(event:MotionEvent, beat:Float):Float {
		var p = event.duration == 0 ? 1.0 : Math.min(1, Math.max(0, (beat - event.beat) / event.duration));
		return event.from + (event.target - event.from) * event.ease(p);
	}
}
