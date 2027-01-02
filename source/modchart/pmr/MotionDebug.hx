package modchart.pmr;

import modchart.pmr.views.PlayfieldView;

class MotionDebug {
	public static var enabled:Bool = false;
	public static var backend:String = 'none';
	public static var requested:Bool = false;
	public static var activeViews:Int = 0;
	public static var activeEffects:Int = 0;
	public static var activeModifiers:Int = 0;
	public static var activeNames:Array<String> = [];
	public static var activeValues:Array<String> = [];
	public static var queueItems:Int = 0;
	public static var pathItems:Int = 0;
	public static var holdItems:Int = 0;
	public static var tapItems:Int = 0;
	public static var receptorItems:Int = 0;
	public static var pathSamples:Int = 0;
	public static var pathSegments:Int = 0;
	public static var holdRows:Int = 0;
	public static var drawCalls:Int = 0;
	public static var triangles:Int = 0;
	public static var spawnCulls:Int = 0;
	public static var updateMs:Float = 0;
	public static var captureMs:Float = 0;
	public static var renderMs:Float = 0;
	public static var frameMs:Float = 0;
	public static var holdSubdivisions:Int = 4;
	public static var optimizeHolds:Bool = false;

	public static function resetFrame():Void {
		queueItems = pathItems = holdItems = tapItems = receptorItems = 0;
		pathSamples = pathSegments = holdRows = drawCalls = triangles = spawnCulls = 0;
		updateMs = captureMs = renderMs = frameMs = 0;
		activeNames.resize(0);
		activeValues.resize(0);
	}

	public static function collect(session:MotionSession):Void {
		requested = session.requested;
		holdSubdivisions = session.holdSubdivisions;
		optimizeHolds = session.optimizeHolds;
		activeViews = session.registry.ordered.length;
		activeEffects = 0;
		activeModifiers = 0;
		activeNames.resize(0);
		activeValues.resize(0);
		var names:Map<String,Bool> = [];
		for (view in session.registry.ordered) {
			var graph = view.graph;
			for (layer in graph.debugActive()) {
				activeEffects++;
				if (!names.exists(layer.name)) {
					names.set(layer.name,true);
					activeNames.push(layer.name);
				}
				activeValues.push('${layer.name} ${fmt(layer.value)} neutral=${fmt(layer.neutral)} p=${layer.priority} target=${layer.target} lane=${layer.lane}');
			}
		}
		activeModifiers = activeNames.length;
		if (activeValues.length > 24) activeValues.resize(24);
	}

	static inline function fmt(value:Float):String {
		return Math.abs(value) < 0.0005 ? '0' : Std.string(Math.round(value * 1000) / 1000);
	}
}
