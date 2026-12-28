package backend;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.math.FlxMatrix;
import flixel.math.FlxPoint;
import openfl.Vector;

/** Optional perspective drawing for FlxSprite and nested sprite groups. */
@:access(flixel.FlxSprite)
class Sprite3DRenderer
{
	static final groups:Array<FlxSprite> = [];
	static final matrix:FlxMatrix = new FlxMatrix();

	public static function drawGroup(group:FlxSprite, draw:Void->Void):Void
	{
		if (group.rotationX == 0 && group.rotationY == 0) { draw(); return; }
		groups.push(group);
		try draw() catch (error:Dynamic) { groups.pop(); throw error; }
		groups.pop();
	}

	public static function tryDraw(sprite:FlxSprite):Bool
	{
		if ((sprite.rotationX == 0 && sprite.rotationY == 0 && groups.length == 0) || FlxG.renderBlit)
			return false;
		sprite.checkClipRect();
		sprite.checkEmptyFrame();
		if (sprite.alpha == 0 || sprite.frame == null || sprite.graphic == null) return true;
		if (sprite.dirty) sprite.calcFrame(sprite.useFramePixels);
		final frame = sprite.frame;
		final rect = frame.frame;
		if (rect == null || rect.width <= 0 || rect.height <= 0) return true;
		for (camera in sprite.getCamerasLegacy())
		{
			if (camera == null || !camera.visible || !camera.exists) continue;
			sprite.prepareComplexMatrix(matrix, frame, camera);
			var pivot = sprite.getScreenPosition(null, camera);
			pivot.x += sprite.origin.x - sprite.offset.x;
			pivot.y += sprite.origin.y - sprite.offset.y;
			var polygon:Array<{x:Float, y:Float, z:Float, u:Float, v:Float}> = [];
			final texture = frame.uv;
			var focal = Math.max(1, sprite.perspective);
			if (groups.length > 0) focal = Math.max(1, groups[0].perspective);
			for (i in [0, 1, 3, 2])
			{
				final px = (i % 2 == 0) ? 0.0 : rect.width;
				final py = (i < 2) ? 0.0 : rect.height;
				var x = matrix.a * px + matrix.c * py + matrix.tx;
				var y = matrix.b * px + matrix.d * py + matrix.ty;
				var z = 0.0;
				var point = rotate(x - pivot.x, y - pivot.y, z, sprite.rotationX, sprite.rotationY);
				x = point[0] + pivot.x; y = point[1] + pivot.y; z = point[2];
				var g = groups.length;
				while (g > 0)
				{
					final parent = groups[--g];
					final gp = parent.getScreenPosition(null, camera);
					final gx = gp.x + parent.origin.x - parent.offset.x;
					final gy = gp.y + parent.origin.y - parent.offset.y;
					gp.put();
					point = rotate(x - gx, y - gy, z, parent.rotationX, parent.rotationY);
					x = point[0] + gx; y = point[1] + gy; z = point[2];
				}
				polygon.push({x: x, y: y, z: z, u: i % 2 == 0 ? texture.left : texture.right, v: i < 2 ? texture.top : texture.bottom});
			}
			polygon = clipNearPlane(polygon, -focal + focal * 0.01);
			var vertices:Vector<Float> = new Vector<Float>();
			var uv:Vector<Float> = new Vector<Float>();
			var indices:Vector<Int> = new Vector<Int>();
			final centerX = groups.length > 0 ? camera.width * 0.5 : pivot.x;
			final centerY = groups.length > 0 ? camera.height * 0.5 : pivot.y;
			for (point in polygon)
			{
				final denominator = focal + point.z;
				final scale = focal / denominator;
				vertices.push(centerX + (point.x - centerX) * scale);
				vertices.push(centerY + (point.y - centerY) * scale);
				uv.push(point.u); uv.push(point.v); uv.push(1 / denominator);
			}
			for (i in 1...polygon.length - 1) { indices.push(0); indices.push(i); indices.push(i + 1); }
			pivot.put();
			if (indices.length > 0)
			{
				// Normal Flixel quads carry UV pairs; these triangles carry UVT
				// triples. Keep them in separate batches even for the same atlas.
				camera.getNewDrawTrianglesItem(null);
				camera.drawTriangles(sprite.graphic, vertices, indices, uv, null, FlxPoint.weak(), sprite.blend, false, sprite.antialiasing, sprite.colorTransform, sprite.shader);
				camera.getNewDrawTrianglesItem(null);
			}
		}
		return true;
	}

	static function clipNearPlane(points:Array<{x:Float, y:Float, z:Float, u:Float, v:Float}>, near:Float):Array<{x:Float, y:Float, z:Float, u:Float, v:Float}>
	{
		var output = [];
		var previous = points[points.length - 1];
		for (current in points)
		{
			var inside = current.z >= near;
			var previousInside = previous.z >= near;
			if (inside != previousInside)
			{
				var t = (near - previous.z) / (current.z - previous.z);
				output.push({x: previous.x + (current.x - previous.x) * t, y: previous.y + (current.y - previous.y) * t,
					z: near, u: previous.u + (current.u - previous.u) * t, v: previous.v + (current.v - previous.v) * t});
			}
			if (inside) output.push(current);
			previous = current;
		}
		return output;
	}

	static inline function rotate(x:Float, y:Float, z:Float, pitch:Float, yaw:Float):Array<Float>
	{
		final rx = pitch * Math.PI / 180;
		final ry = yaw * Math.PI / 180;
		final cy = Math.cos(rx), sy = Math.sin(rx), cx = Math.cos(ry), sx = Math.sin(ry);
		final y1 = y * cy - z * sy;
		final z1 = y * sy + z * cy;
		return [x * cx + z1 * sx, y1, z1 * cx - x * sx];
	}
}
