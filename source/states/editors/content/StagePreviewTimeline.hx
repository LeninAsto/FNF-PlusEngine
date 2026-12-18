package states.editors.content;

private typedef TimelineEntry = {
	var time:Float;
	var order:Int;
	var apply:Void->Void;
}

private typedef TimelineTween = {
	var start:Float;
	var duration:Float;
	var from:Float;
	var to:Float;
	var set:Float->Void;
	var ease:Float->Float;
}

/** Replays editor-owned events from a clean state; times and durations are in seconds. */
class StagePreviewTimeline {
	var reset:Void->Void;
	var entries:Array<TimelineEntry> = [];
	var active:Array<TimelineTween> = [];
	var nextOrder:Int = 0;
	var sorted:Bool = true;
	public var time(default, null):Float = 0;

	public function new(reset:Void->Void) {
		this.reset = reset;
	}

	public function addEvent(at:Float, apply:Void->Void):Void {
		if (!Math.isFinite(at) || apply == null) return;
		entries.push({time: Math.max(0, at), order: nextOrder++, apply: apply});
		sorted = false;
	}

	public function addTween(at:Float, duration:Float, from:Float, to:Float, set:Float->Void, ?ease:Float->Float):Void {
		if (!Math.isFinite(at) || !Math.isFinite(duration) || !Math.isFinite(from) || !Math.isFinite(to) || set == null) return;
		var tween:TimelineTween = {
			start: Math.max(0, at), duration: Math.max(0, duration), from: from, to: to,
			set: set, ease: ease != null ? ease : function(value) return value
		};
		addEvent(tween.start, function() {
			if (tween.duration == 0) tween.set(tween.to);
			else {
				tween.set(tween.from);
				active.push(tween);
			}
		});
	}

	public function seek(target:Float):Void {
		if (!Math.isFinite(target)) return;
		if (!sorted) {
			entries.sort(function(a, b) return a.time < b.time ? -1 : (a.time > b.time ? 1 : a.order - b.order));
			sorted = true;
		}
		time = Math.max(0, target);
		active.resize(0);
		reset();
		for (entry in entries) {
			if (entry.time > time) break;
			updateTweens(entry.time);
			entry.apply();
		}
		updateTweens(time);
	}

	function updateTweens(at:Float):Void {
		var index = 0;
		while (index < active.length) {
			var tween = active[index];
			var progress = Math.min(1, Math.max(0, (at - tween.start) / tween.duration));
			tween.set(tween.from + (tween.to - tween.from) * tween.ease(progress));
			if (progress >= 1) active.splice(index, 1); else index++;
		}
	}

	public function clear():Void {
		entries.resize(0);
		active.resize(0);
		nextOrder = 0;
		time = 0;
		sorted = true;
	}
}
