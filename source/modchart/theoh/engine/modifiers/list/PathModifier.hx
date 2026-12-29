package modchart.theoh.engine.modifiers.list;

import flixel.math.FlxMath;
import haxe.ds.Vector;
import modchart.theoh.backend.core.ModifierParameters;
import modchart.theoh.engine.PlayField;

/**
 * Manages path-based transformations for arrows.
 * 
 * This modifier interpolates arrow positions along a predefined path,
 * allowing smooth transitions and animations.
 * 
 * @author TheoDev
 */
class PathModifier extends Modifier {
	private static inline final MAX_PATH_NODES:Int = 4096;

	private var __path:Vector<PathNode>;
	private var __pathBound(default, set):Float;

	private var __boundDiv:Float;

	// Per-lane paths: Map<Lane, Vector<PathNode>>
	private var __lanePaths:Map<Int, Vector<PathNode>> = new Map<Int, Vector<PathNode>>();
	private final __sample:Vector3 = new Vector3();
	private final __originSample:Vector3 = new Vector3();

	function set___pathBound(value:Float):Float {
		if (!Math.isFinite(value) || value <= 0) {
			__boundDiv = 0;
			return __pathBound = 0;
		}
		__boundDiv = 1 / value;
		return __pathBound = value;
	}

	public var pathOffset:Vector3 = new Vector3();

	public function new(pf:PlayField, ?path:Array<PathNode>) {
		super(pf);

		__pathBound = 1500;
		loadPath(path);
	}

	public inline function setPathBound(value:Float):Void {
		__pathBound = value;
	}

	public inline function getPathBound():Float {
		return __pathBound;
	}

	private function copyValidPath(newPath:Array<PathNode>):Vector<PathNode> {
		if (newPath == null || newPath.length <= 0)
			return new Vector<PathNode>(0);

		final clean:Array<PathNode> = [];
		final limit = FlxMath.minInt(newPath.length, MAX_PATH_NODES);
		for (i in 0...limit) {
			final node = newPath[i];
			if (node == null || !Math.isFinite(node.x) || !Math.isFinite(node.y) || !Math.isFinite(node.z))
				continue;
			clean.push({x: node.x, y: node.y, z: node.z});
		}
		return Vector.fromArrayCopy(clean);
	}

	public function loadPath(newPath:Array<PathNode>) {
		__path = copyValidPath(newPath);
	}

	public function loadPathForLane(newPath:Array<PathNode>, lane:Int) {
		if (newPath == null || newPath.length <= 0) {
			__lanePaths.remove(lane);
			return;
		}
		final clean = copyValidPath(newPath);
		if (clean.length <= 0)
			__lanePaths.remove(lane);
		else
			__lanePaths.set(lane, clean);
	}

	public function loadBezier(start:PathNode, controlA:PathNode, controlB:PathNode, finish:PathNode, samples:Int = 24):Bool {
		final path = makeBezier(start, controlA, controlB, finish, samples);
		if (path == null)
			return false;
		loadPath(path);
		return true;
	}

	public function loadBezierForLane(start:PathNode, controlA:PathNode, controlB:PathNode, finish:PathNode, samples:Int, lane:Int):Bool {
		final path = makeBezier(start, controlA, controlB, finish, samples);
		if (path == null)
			return false;
		loadPathForLane(path, lane);
		return true;
	}

	public inline function clearLanePaths():Void {
		__lanePaths.clear();
	}

	public function getPathForLane(lane:Int):Vector<PathNode> {
		final lanePath = __lanePaths.get(lane);
		return lanePath != null ? lanePath : __path;
	}

	private static function makeBezier(start:PathNode, controlA:PathNode, controlB:PathNode, finish:PathNode, samples:Int):Null<Array<PathNode>> {
		if (!isValidNode(start) || !isValidNode(controlA) || !isValidNode(controlB) || !isValidNode(finish))
			return null;

		final count = FlxMath.minInt(MAX_PATH_NODES - 1, Std.int(Math.max(2, Math.min(256, samples))));
		final result:Array<PathNode> = [];
		for (i in 0...(count + 1)) {
			final t = i / count;
			final inv = 1 - t;
			final a = inv * inv * inv;
			final b = 3 * inv * inv * t;
			final c = 3 * inv * t * t;
			final d = t * t * t;
			result.push({
				x: a * start.x + b * controlA.x + c * controlB.x + d * finish.x,
				y: a * start.y + b * controlA.y + c * controlB.y + d * finish.y,
				z: a * start.z + b * controlA.z + c * controlB.z + d * finish.z
			});
		}
		return result;
	}

	private static inline function isValidNode(node:PathNode):Bool
		return node != null && Math.isFinite(node.x) && Math.isFinite(node.y) && Math.isFinite(node.z);

	private function samplePathInto(activePath:Vector<PathNode>, distance:Float, output:Vector3):Bool {
		final pathLength = activePath.length;
		if (pathLength <= 0)
			return false;

		if (pathLength == 1) {
			output.setTo(activePath[0].x, activePath[0].y, activePath[0].z);
		} else {
			final progress = (pathLength - 1) * FlxMath.bound(distance, 0, __pathBound) * __boundDiv;
			final nodeIndex = Std.int(Math.floor(progress));
			final nextNodeIndex = FlxMath.minInt(nodeIndex + 1, pathLength - 1);
			final ratio = progress - nodeIndex;
			final node = activePath[nodeIndex];
			final nextNode = activePath[nextNodeIndex];
			output.setTo(FlxMath.lerp(node.x, nextNode.x, ratio), FlxMath.lerp(node.y, nextNode.y, ratio),
				FlxMath.lerp(node.z, nextNode.z, ratio));
		}
		return true;
	}

	/**
	 * Samples and applies a path without per-call allocations. When originWeight
	 * is non-zero, the sampled origin is subtracted from every point. This makes
	 * a moving path window possible while its receptor remains anchored.
	 */
	public function computePathAt(pos:Vector3, lane:Int, distance:Float, percent:Float, relative:Bool = false, extraZ:Float = 0,
			originDistance:Float = 0, originWeight:Float = 0, useAnchor:Bool = false, anchorX:Float = 0, anchorY:Float = 0,
			anchorZ:Float = 0, frozenOriginX:Float = -1, frozenOriginY:Float = -1, frozenOriginZ:Float = -1):Vector3 {
		if (percent == 0 || !Math.isFinite(percent) || !Math.isFinite(distance) || __pathBound <= 0 || __boundDiv == 0)
			return pos;

		final activePath = getPathForLane(lane);
		if (!samplePathInto(activePath, distance, __sample))
			return pos;

		var pathX = __sample.x;
		var pathY = __sample.y;
		var pathZ = __sample.z;
		if (originWeight != 0 && Math.isFinite(originDistance) && samplePathInto(activePath, originDistance, __originSample)) {
			final weight = FlxMath.bound(originWeight, 0, 1);
			var originX = __originSample.x;
			var originY = __originSample.y;
			var originZ = __originSample.z;
			if (frozenOriginX >= 0 && Math.isFinite(frozenOriginX) && samplePathInto(activePath, frozenOriginX, __originSample))
				originX = __originSample.x;
			if (frozenOriginY >= 0 && Math.isFinite(frozenOriginY) && samplePathInto(activePath, frozenOriginY, __originSample))
				originY = __originSample.y;
			if (frozenOriginZ >= 0 && Math.isFinite(frozenOriginZ) && samplePathInto(activePath, frozenOriginZ, __originSample))
				originZ = __originSample.z;
			pathX -= originX * weight;
			pathY -= originY * weight;
			pathZ -= originZ * weight;
		}

		if (relative) {
			pos.x += pathX * percent;
			pos.y += pathY * percent;
			pos.z += pathZ * percent;
		} else {
			final offsetX = useAnchor ? anchorX : pathOffset.x;
			final offsetY = useAnchor ? anchorY : pathOffset.y;
			final offsetZ = useAnchor ? anchorZ : pathOffset.z + extraZ;
			pos.x += (pathX + offsetX - pos.x) * percent;
			pos.y += (pathY + offsetY - pos.y) * percent;
			pos.z += (pathZ + offsetZ - pos.z) * percent;
		}
		return pos;
	}

	public inline function computePath(pos:Vector3, params:ModifierParameters, percent:Float):Vector3
		return computePathAt(pos, params.lane, params.distance, percent);

	override public function shouldRun(params:ModifierParameters):Bool
		return true;
}

@:structInit
class PathNode {
	public var x:Float;
	public var y:Float;
	public var z:Float;
}
