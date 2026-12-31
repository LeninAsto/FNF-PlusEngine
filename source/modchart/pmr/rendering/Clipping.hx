package modchart.pmr.rendering;

import modchart.pmr.math.MotionVector3;

class Vertex extends MotionVector3 {
	public var u:Float = 0;
	public var v:Float = 0;
	public function new() super();

	public function intersect(a:Vertex, b:Vertex, limit:Float) {
		var t = (limit - a.z) / (b.z - a.z);
		x = a.x + (b.x - a.x) * t;
		y = a.y + (b.y - a.y) * t;
		z = limit;
		u = a.u + (b.u - a.u) * t;
		v = a.v + (b.v - a.v) * t;
	}
}

class Clipping {
	final intersections = [new Vertex(), new Vertex(), new Vertex(), new Vertex()];
	public final polygon:Array<Vertex> = [];
	public function new() {}

	public function nearPlane(quad:Array<Vertex>, limit:Float):Array<Vertex> {
		polygon.resize(0);
		var last = quad[quad.length - 1];
		var count = 0;
		for (current in quad) {
			if ((last.z >= limit) != (current.z >= limit)) {
				var edge = intersections[count++];
				edge.intersect(last, current, limit);
				polygon.push(edge);
			}
			if (current.z >= limit) polygon.push(current);
			last = current;
		}
		return polygon;
	}
}
