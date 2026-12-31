package modchart.pmr.rendering;

import flixel.FlxStrip;
import modchart.pmr.math.MotionVector3;

class MotionStrip extends FlxStrip {
	public function clearMesh():Void {
		vertices.length = 0;
		indices.length = 0;
		uvtData.length = 0;
		colors.length = 0;
	}

	public function addQuad(a:MotionVector3, b:MotionVector3, c:MotionVector3, d:MotionVector3,
			u0:Float, v0:Float, u1:Float, v1:Float):Void {
		var start = Std.int(vertices.length / 2);
		vertices.push(a.x); vertices.push(a.y);
		vertices.push(b.x); vertices.push(b.y);
		vertices.push(c.x); vertices.push(c.y);
		vertices.push(d.x); vertices.push(d.y);
		uvtData.push(u0); uvtData.push(v0);
		uvtData.push(u1); uvtData.push(v0);
		uvtData.push(u1); uvtData.push(v1);
		uvtData.push(u0); uvtData.push(v1);
		indices.push(start); indices.push(start + 1); indices.push(start + 2);
		indices.push(start); indices.push(start + 2); indices.push(start + 3);
	}
}
