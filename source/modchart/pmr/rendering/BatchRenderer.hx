package modchart.pmr.rendering;

import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import flixel.math.FlxMatrix;
import modchart.pmr.math.MotionVector3;
import modchart.pmr.rendering.Clipping.Vertex;
import modchart.pmr.rendering.RenderQueue.RenderItem;

class BatchRenderer {
	final strip = new MotionStrip();
	final clipping = new Clipping();
	final quad = [for (_ in 0...4) new Vertex()];
	final projected = new MotionVector3();
	final matrix = new FlxMatrix();
	final tint = new openfl.geom.ColorTransform();

	public function new() {}

	public function draw(item:RenderItem, camera:FlxCamera, sampler:modchart.pmr.geometry.PathSampler) {
		var sprite = item.sprite;
		var frame = @:privateAccess sprite._frame;
		if (frame == null || frame.parent == null || frame.frame.width <= 0 || frame.frame.height <= 0) return;
		var view = item.view;
		var hold = item.note != null && item.note.sustain;
		var rows = hold ? sampler.session.holdSubdivisions : 1;
		frame.prepareMatrix(matrix, FlxFrameAngle.ANGLE_0, @:privateAccess sprite.checkFlipX(), @:privateAccess sprite.checkFlipY());
		matrix.translate(-sprite.origin.x, -sprite.origin.y);
		matrix.scale(sprite.scale.x, sprite.scale.y);
		matrix.rotate(sprite.angle * Math.PI / 180);
		matrix.translate(sprite.x - sprite.offset.x + sprite.origin.x, sprite.y - sprite.offset.y + sprite.origin.y);
		strip.clearMesh();
		for (row in 0...rows) {
			for (i in 0...4) {
				var u = i == 1 || i == 2 ? 1.0 : 0.0;
				var v = (row + (i >= 2 ? 1.0 : 0.0)) / rows;
				var x = u * frame.frame.width;
				var y = v * frame.frame.height;
				var vertex = quad[i];
				vertex.u = frame.uv.left + u * (frame.uv.right - frame.uv.left);
				vertex.v = frame.uv.top + v * (frame.uv.bottom - frame.uv.top);
				sampler.sample(item, matrix.a * x + matrix.c * y + matrix.tx, matrix.b * x + matrix.d * y + matrix.ty, vertex);
			}
			var polygon = clipping.nearPlane(quad, view.camera.near - view.camera.focalLength);
			if (polygon.length < 3) continue;
			var start = Std.int(strip.vertices.length / 2);
			for (vertex in polygon) {
				if (!view.camera.project(vertex, projected)) return;
				strip.vertices.push(projected.x - camera.scroll.x * sprite.scrollFactor.x);
				strip.vertices.push(projected.y - camera.scroll.y * sprite.scrollFactor.y);
				strip.uvtData.push(vertex.u);
				strip.uvtData.push(vertex.v);
			}
			for (i in 2...polygon.length) {
				strip.indices.push(start);
				strip.indices.push(start + i - 1);
				strip.indices.push(start + i);
			}
		}
		if (strip.indices.length == 0) return;
		var color = sprite.colorTransform;
		tint.redMultiplier = color.redMultiplier;
		tint.greenMultiplier = color.greenMultiplier;
		tint.blueMultiplier = color.blueMultiplier;
		tint.alphaMultiplier = item.opacity;
		tint.redOffset = color.redOffset;
		tint.greenOffset = color.greenOffset;
		tint.blueOffset = color.blueOffset;
		camera.drawTriangles(frame.parent, strip.vertices, strip.indices, strip.uvtData, null, null, sprite.blend, false, sprite.antialiasing, tint, sprite.shader);
	}

	public function destroy() strip.destroy();
}
