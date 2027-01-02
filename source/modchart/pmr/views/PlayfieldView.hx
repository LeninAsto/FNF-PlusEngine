package modchart.pmr.views;

import modchart.pmr.scene.SceneNode;
import modchart.pmr.graph.MotionGraph;

class PlayfieldView extends SceneNode {
	public final sources:Array<String>;
	public final rendererIndex:Int;
	public var startBeat:Float = Math.NEGATIVE_INFINITY;
	public var endBeat:Float = Math.POSITIVE_INFINITY;
	final previousWindows:Array<{start:Float, end:Float}> = [];
	public final graph = new MotionGraph();
	public final camera = new CameraRig();
	public var customPivot:Bool = false;
	public var initialMiddleScroll:Bool = false;
	public var initialDownScroll:Bool = false;
	public final copiesX:Array<Float> = [];
	public final values:Map<String,Float> = [];
	public var motionTime(default,null):Float = 0;
	public var paused:Bool = false;
	var lastTime:Null<Float>;
	public var motionBeat(default,null):Float = 0;
	var lastBeat:Float = 0;
	var lanes:Map<String, Map<Int,LaneView>> = [];

	public function new(id:String, sources:Array<String>, index:Int) {
		super(id);
		this.sources = sources.copy();
		rendererIndex = index;
	}

	public function resize(width:Float, height:Float) {
		camera.resize(width, height);
		if (!customPivot) {
			pivotX = camera.centerX;
			pivotY = camera.centerY;
		}
	}

	public function parameter(name:String, line:String, fallback:Float = 0, lane:Int = -1):Float {
		var effect = graph.byName.get(name);
		if (effect == null) return fallback;
		var specific = effect.forLane(lane);
		return specific != null && specific.defined(line) ? specific.amount(line) : effect.amount(line);
	}

	public function pathAlpha(line:String, lane:Int):Float {
		var path = graph.byName.get('path');
		var alpha = graph.byName.get('arrowPathAlpha');
		var lanePath = path.forLane(lane);
		var laneAlpha = alpha.forLane(lane);
		if (lanePath != null && lanePath.defined(line)) path = lanePath;
		if (laneAlpha != null && laneAlpha.defined(line)) alpha = laneAlpha;
		return alpha.defined(line) && alpha.changedAt(line) >= path.changedAt(line) ? alpha.amount(line) : path.amount(line);
	}

	public function origin(name:String, line:String, fallback:Float, lane:Int = -1):Float {
		var effect = graph.byName.get(name);
		if (effect == null) return fallback;
		var specific = effect.forLane(lane);
		if (specific != null && specific.defined(line)) return specific.amount(line);
		return effect.defined(line) ? effect.amount(line) : fallback;
	}

	public function layer(name:String):modchart.pmr.graph.EffectLayer {
		return graph.byName.get(name);
	}

	public function reopen(at:Float):Bool {
		if (at < endBeat || endBeat == Math.POSITIVE_INFINITY) return false;
		previousWindows.push({start:startBeat, end:endBeat});
		startBeat = at;
		endBeat = Math.POSITIVE_INFINITY;
		return true;
	}

	public function activeAt(beat:Float):Bool {
		if (beat >= startBeat) return beat < endBeat;
		for (window in previousWindows) if (beat >= window.start && beat < window.end) return true;
		return false;
	}

	public function accepts(line:String):Bool return sources.contains('all') || sources.contains(line);

	public function lane(line:String, index:Int):LaneView {
		var group = lanes.get(line);
		if (group == null) {
			group = [];
			lanes.set(line,group);
		}
		var result = group.get(index);
		if (result == null) {
			result = new LaneView(line, index);
			result.attach(this);
			group.set(index, result);
		}
		return result;
	}

	public final channels:Array<String> = [];
	final bases:Map<String,Float> = [];

	public function baseline(name:String):Float {
		if (!bases.exists(name)) {
			channels.push(name);
			bases.set(name, switch (name) {
				case 'x': x;
				case 'y': y;
				case 'z': z;
				case 'pitch': pitch;
				case 'yaw': yaw;
				case 'roll': roll;
				case 'scale': scale;
				case 'alpha': alpha;
				default: 0;
			});
		}
		return bases.get(name);
	}

	public function setChannel(name:String, value:Float) {
		switch (name) {
			case 'x': x = value;
			case 'y': y = value;
			case 'z': z = value;
			case 'pitch': pitch = value;
			case 'yaw': yaw = value;
			case 'roll': roll = value;
			case 'scale': scale = value;
			case 'alpha': alpha = value;
		}
	}

	public function tick(time:Float, beat:Float, seek:Bool) {
		if (lastTime == null || seek) motionTime = time;
		else if (!paused) motionTime += time - lastTime;
		if (lastTime == null || seek) motionBeat = beat;
		else if (!paused) motionBeat += beat - lastBeat;
		lastBeat = beat;
		lastTime = time;
		for (group in lanes) for (lane in group) lane.prepare();
	}
}
