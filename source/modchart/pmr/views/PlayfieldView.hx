package modchart.pmr.views;

import modchart.pmr.scene.SceneNode;
import modchart.pmr.graph.MotionGraph;

class PlayfieldView extends SceneNode {
	public final sources:Array<String>;
	public final rendererIndex:Int;
	public var startBeat:Float = Math.NEGATIVE_INFINITY;
	public var endBeat:Float = Math.POSITIVE_INFINITY;
	public final graph = new MotionGraph();
	public final camera = new CameraRig();
	public final values:Map<String,Float> = [];
	public var motionTime(default,null):Float = 0;
	public var paused:Bool = false;
	var lastTime:Null<Float>;
	public var motionBeat(default,null):Float = 0;
	var lastBeat:Float = 0;
	var lanes:Map<String, LaneView> = [];

	public function new(id:String, sources:Array<String>, index:Int) {
		super(id);
		this.sources = sources.copy();
		rendererIndex = index;
	}

	public function layer(name:String):modchart.pmr.graph.EffectLayer {
		for (layer in graph.layers) if (layer.name == name) return layer;
		return null;
	}

	public function activeAt(beat:Float):Bool return beat >= startBeat && beat < endBeat;

	public function accepts(line:String):Bool return sources.contains('all') || sources.contains(line);

	public function lane(line:String, index:Int):LaneView {
		var key = line + ':' + index;
		var result = lanes.get(key);
		if (result == null) {
			result = new LaneView(line, index);
			result.attach(this);
			lanes.set(key, result);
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
		for (lane in lanes) lane.prepare();
	}
}
