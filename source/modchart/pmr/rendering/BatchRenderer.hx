package modchart.pmr.rendering;

import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import modchart.pmr.geometry.PathSampler;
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
	final tangentStart = new MotionVector3();
	final tangentEnd = new MotionVector3();
	final tint = new openfl.geom.ColorTransform();
	var pathPixel:FlxSprite;
	final pathTint = new openfl.geom.ColorTransform();

	public function new() {}

	public function drawPath(item:RenderItem, camera:FlxCamera, sampler:PathSampler) {
		var view = item.view;
		var receptor = item.receptor;
		var alpha = view.parameter('arrowPathAlpha', receptor.line, 0, receptor.lane);
		if (alpha <= 0) return;
		var halfWidth = view.parameter('arrowPathThickness', receptor.line, 2, receptor.lane) * 0.5;
		if (halfWidth <= 0) return;
		var x = receptor.x + receptor.width * 0.5;
		var y = receptor.y + receptor.height * 0.5;
		var previous = tangentStart;
		var next = tangentEnd;
		strip.clearMesh();
		var visible = false;
		for (i in 0...33) {
			var distance = i * camera.height / 32 * receptor.scrollSign;
			sampler.sample(item, x, y, next, false, false, 0, 0, distance);
			var valid = view.camera.project(next, next);
			if (valid && visible) {
				var dx = next.x - previous.x;
				var dy = next.y - previous.y;
				var length = Math.sqrt(dx * dx + dy * dy);
				if (length > 0.001) {
					var nx = -dy * halfWidth / length;
					var ny = dx * halfWidth / length;
					quad[0].set(previous.x + nx, previous.y + ny, 0);
					quad[1].set(previous.x - nx, previous.y - ny, 0);
					quad[2].set(next.x - nx, next.y - ny, 0);
					quad[3].set(next.x + nx, next.y + ny, 0);
					strip.addQuad(quad[0], quad[1], quad[2], quad[3], 0, 0, 1, 1);
				}
			}
			visible = valid;
			var swap = previous;
			previous = next;
			next = swap;
		}
		if (strip.indices.length == 0) return;
		if (pathPixel == null) pathPixel = new FlxSprite().makeGraphic(1, 1, 0xffffffff);
		pathTint.alphaMultiplier = Math.min(1, alpha) * receptor.alpha;
		camera.drawTriangles(pathPixel.graphic, strip.vertices, strip.indices, strip.uvtData, null, null, null, false, true, pathTint);
	}

	public function draw(item:RenderItem, camera:FlxCamera, sampler:PathSampler) {
		var sprite = item.sprite;
		var hold = item.note != null && item.note.sustain;
		var frame = @:privateAccess sprite._frame;
		if (hold && sprite.clipRect != null && sprite.frames != null && sprite.animation.frameIndex >= 0)
			frame = sprite.frames.frames[sprite.animation.frameIndex];
		if (frame == null || frame.parent == null || frame.frame.width <= 0 || frame.frame.height <= 0) return;
		var view = item.view;
		var rows = hold && !item.note.sustainEnd ? sampler.session.holdSubdivisions : 1;
		if (!hold) {
			prepareMatrix(sprite, frame);
			var x = item.attachment ? item.receptor.x + item.receptor.width * 0.5 : sprite.x + sprite.width * 0.5;
			var y = item.attachment ? item.receptor.y + item.receptor.height * 0.5 : sprite.y + sprite.height * 0.5;
			var rotation = 0.0;
			if (item.hold != null) {
				var angle = holdAngle(item, sampler);
				if (angle != null) rotation = angle - sprite.angle * Math.PI / 180;
			} else {
				var orient = view.parameter('orient', item.receptor.line, 0, item.receptor.lane);
				if (orient != 0) rotation = pathAngle(item, sampler, x, y) * orient;
			}
			if (rotation != 0) {
				matrix.translate(-x, -y);
				matrix.rotate(rotation);
				matrix.translate(x, y);
			}
		}
		strip.clearMesh();
		for (row in 0...rows) {
			for (i in 0...4) {
				var u = i == 1 || i == 2 ? 1.0 : 0.0;
				var v = (row + (i >= 2 ? 1.0 : 0.0)) / rows;
				if (hold) v = item.note.trim + v * (1 - item.note.trim);
				var vertex = quad[i];
				vertex.u = frame.uv.left + u * (frame.uv.right - frame.uv.left);
				vertex.v = frame.uv.top + v * (frame.uv.bottom - frame.uv.top);
				if (hold) {
					var across = (u - 0.5) * frame.frame.width * sprite.scale.x;
					if (@:privateAccess sprite.checkFlipX()) across = -across;
					sampler.holdPoint(item, across, v, vertex);
				} else {
					var x = u * frame.frame.width;
					var y = v * frame.frame.height;
					sampler.sample(item, matrix.a * x + matrix.c * y + matrix.tx, matrix.b * x + matrix.d * y + matrix.ty, vertex);
				}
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
				strip.uvtData.push(projected.z);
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

	function prepareMatrix(sprite:FlxSprite, frame:FlxFrame) {
		frame.prepareMatrix(matrix, FlxFrameAngle.ANGLE_0, @:privateAccess sprite.checkFlipX(), @:privateAccess sprite.checkFlipY());
		matrix.translate(-sprite.origin.x, -sprite.origin.y);
		matrix.scale(sprite.scale.x, sprite.scale.y);
		matrix.rotate(sprite.angle * Math.PI / 180);
		matrix.translate(sprite.x - sprite.offset.x + sprite.origin.x, sprite.y - sprite.offset.y + sprite.origin.y);
	}

	function pathAngle(item:RenderItem, sampler:PathSampler, x:Float, y:Float):Float {
		var sign = item.receptor.scrollSign;
		sampler.sample(item, x, y, tangentStart, false, true);
		sampler.sample(item, x, y, tangentEnd, false, true, 0, 0, sign);
		var dx = (tangentEnd.x - tangentStart.x) * sign;
		var dy = (tangentEnd.y - tangentStart.y) * sign;
		return dx * dx + dy * dy < 0.000001 ? 0 : Math.atan2(-dx, dy);
	}

	function holdAngle(cover:RenderItem, sampler:PathSampler):Null<Float> {
		var hold = cover.hold;
		var note = hold.note;
		var length = Math.abs(note.span);
		if (length < 0.001) return null;
		var step = Math.min(1 - note.trim, 4 / length);
		var t = Math.max(note.trim, Math.min(1 - step, -note.distance / note.span));
		sampler.holdPoint(hold, 0, t, tangentStart, false, true);
		sampler.holdPoint(hold, 0, t + step, tangentEnd, false, true);
		var dx = (tangentEnd.x - tangentStart.x) * hold.receptor.scrollSign;
		var dy = (tangentEnd.y - tangentStart.y) * hold.receptor.scrollSign;
		if (dx * dx + dy * dy < 0.000001) return null;
		return Math.atan2(-dx, dy);
	}

	public function destroy() {
		if (pathPixel != null) pathPixel.destroy();
		strip.destroy();
	}
}
