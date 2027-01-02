package modchart.pmr.rendering;

import flixel.graphics.frames.FlxFrame;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import modchart.pmr.geometry.PathSampler;
import modchart.pmr.geometry.HoldGeometry;
import modchart.pmr.core.ReceptorSnapshot;
import modchart.pmr.rendering.Projection;
import flixel.math.FlxMatrix;
import modchart.pmr.math.MotionVector3;
import modchart.pmr.rendering.Clipping.Vertex;
import modchart.pmr.rendering.RenderQueue.RenderItem;

class BatchRenderer {
	public var pathSamples:Int = 0;
	public var pathSegments:Int = 0;
	public var holdRows:Int = 0;
	public var drawCalls:Int = 0;
	public var triangles:Int = 0;
	final strip = new MotionStrip();
	final clipping = new Clipping();
	final quad = [for (_ in 0...4) new Vertex()];
	final projected = new MotionVector3();
	final matrix = new FlxMatrix();
	final tangentStart = new MotionVector3();
	final tangentEnd = new MotionVector3();
	final capStart = new MotionVector3();
	final capTip = new MotionVector3();
	final pathPoints = [for (_ in 0...96) new MotionVector3()];
	final screenPoints = [for (_ in 0...96) new MotionVector3()];
	final tint = new openfl.geom.ColorTransform();
	final glowTint = new openfl.geom.ColorTransform(0, 0, 0, 1, 255, 255, 255);
	var pathPixel:FlxSprite;
	final pathTint = new openfl.geom.ColorTransform();
	final copyOffset = flixel.math.FlxPoint.get();

	public function new() {}

	public function resetDebug():Void {
		pathSamples = pathSegments = holdRows = drawCalls = triangles = 0;
	}

	public function drawPath(item:RenderItem, camera:FlxCamera, sampler:PathSampler) {
		var view = item.view;
		var receptor = item.receptor;
		var alpha = view.pathAlpha(receptor.line, receptor.lane);
		if (alpha <= 0) return;
		var halfWidth = view.parameter('arrowPathThickness', receptor.line, 2, receptor.lane) * 0.5;
		if (halfWidth <= 0) return;
		var x = receptor.x + receptor.width * 0.5;
		var y = receptor.y + receptor.height * 0.5;
		var previous = tangentStart;
		var next = tangentEnd;
		strip.clearMesh();
		var first = true;
		var length = view.parameter('arrowPathBoundary', receptor.line, 0, receptor.lane);
		var speed = Math.abs(view.parameter('xmod', receptor.line, 1, receptor.lane));
		var cmod = view.parameter('cmod', receptor.line, -1, receptor.lane);
		var pixelSpeed = cmod >= 0 ? cmod : receptor.pixelsPerMs;
		var mmod = view.parameter('mmod', receptor.line, -1, receptor.lane);
		if (mmod >= 0) pixelSpeed = Math.min(pixelSpeed, mmod);
		var rate = speed * pixelSpeed;
		if (receptor.pixelsPerMs <= 0) return;
		var route:modchart.pmr.modifiers.PathEffect = cast view.layer('path').modifier;
		if (rate <= 0) {
			if (!route.hasRoute(receptor.lane) || view.parameter('path',receptor.line,0,receptor.lane) == 0) return;
			rate = receptor.pixelsPerMs;
		}
		var duration = view.parameter('spawnTime',receptor.line,0,receptor.lane);
		if (duration <= 0) duration = sampler.spawnDuration;
		else duration = Math.min(duration,sampler.spawnDuration);
		var bound = view.origin('pathBound',receptor.line,0,receptor.lane);
		if (bound > 0) duration = Math.min(duration,bound);
		if (length > 0) duration = Math.min(duration, length / rate);
		var tail = Math.max(0, view.parameter('arrowPathTail', receptor.line, 64, receptor.lane));
		var tailTime = Math.min(250, tail / rate);
		var straight = view.graph.straightPath && view.parameter('scrollSlowLength',receptor.line,0,receptor.lane) <= 0
			&& view.parameter('scrollStopLength',receptor.line,0,receptor.lane) <= 0;
		var segments = adaptiveSegments(straight, duration, receptor, item, x, y, sampler);
		var tailSegments = tailTime > 0 ? (straight ? 1 : 4) : 0;
		for (i in -tailSegments...0) {
			var time = i * tailTime / tailSegments;
			var distance = time * receptor.pixelsPerMs * receptor.scrollSign;
			sampler.sample(item, x, y, next, false, false, 0, 0, distance);
			pathSamples++;
			if (!first) pathSegment(previous, next, view.camera, halfWidth);
			if (!first) pathSegments++;
			first = false;
			var swap = previous;
			previous = next;
			next = swap;
		}
		sampler.sample(item, x, y, pathPoints[0], false, false, 0, 0, 0);
		pathSamples++;
		if (!first) pathSegment(previous, pathPoints[0], view.camera, halfWidth);
		if (!first) pathSegments++;
		first = false;
		previous = pathPoints[0];
		for (i in 1...segments + 1) {
			if (segments == 1) {
				var time = duration;
				var distance = time * receptor.pixelsPerMs * receptor.scrollSign;
				sampler.sample(item, x, y, pathPoints[i], false, false, 0, 0, distance);
				pathSamples++;
			}
			pathSegment(previous, pathPoints[i], view.camera, halfWidth);
			pathSegments++;
			previous = pathPoints[i];
		}
		if (strip.indices.length == 0) return;
		if (pathPixel == null) pathPixel = new FlxSprite().makeGraphic(1, 1, 0xffffffff);
		pathTint.alphaMultiplier = Math.min(1, alpha) * receptor.alpha;
		var offset = copyOffset.set(-camera.scroll.x * item.sprite.scrollFactor.x, -camera.scroll.y * item.sprite.scrollFactor.y);
		camera.drawTriangles(pathPixel.graphic, strip.vertices, strip.indices, strip.uvtData, null, offset, null, false, true, pathTint);
		drawCalls++;
		triangles += Std.int(strip.indices.length / 3);
	}

	function adaptiveSegments(straight:Bool, duration:Float, receptor:ReceptorSnapshot,
			item:RenderItem, x:Float, y:Float, sampler:PathSampler):Int {
		if (straight) return 1;
		samplePoints(16, duration, receptor, item, x, y, sampler);
		var error = curveError(16, item.view.camera);
		if (error <= 0.75) {
			samplePoints(1, duration, receptor, item, x, y, sampler);
			return 1;
		}
		var chosen = error > 8 ? 96 : error > 3 ? 64 : 32;
		samplePoints(chosen, duration, receptor, item, x, y, sampler);
		if (chosen == 32) return 32;
		error = curveError(chosen, item.view.camera);
		if (error <= 0.75) return chosen;
		if (chosen == 64) {
			samplePoints(96, duration, receptor, item, x, y, sampler);
			return 96;
		}
		return 96;
	}

	function samplePoints(segments:Int, duration:Float, receptor:ReceptorSnapshot, item:RenderItem,
			x:Float, y:Float, sampler:PathSampler):Void {
		for (i in 0...segments + 1) {
			var time = i * duration / segments;
			var distance = time * receptor.pixelsPerMs * receptor.scrollSign;
			sampler.sample(item, x, y, pathPoints[i], false, false, 0, 0, distance);
			pathSamples++;
		}
	}

	function curveError(segments:Int, camera:Projection):Float {
		var maxError = 0.0;
		for (i in 0...segments + 1) {
			if (!camera.project(pathPoints[i], screenPoints[i])) screenPoints[i].z = -1;
		}
		for (i in 1...segments) {
			if (screenPoints[i - 1].z < 0 || screenPoints[i].z < 0 || screenPoints[i + 1].z < 0) continue;
			var dx = screenPoints[i].x - (screenPoints[i - 1].x + screenPoints[i + 1].x) * 0.5;
			var dy = screenPoints[i].y - (screenPoints[i - 1].y + screenPoints[i + 1].y) * 0.5;
			maxError = Math.max(maxError, Math.sqrt(dx * dx + dy * dy));
		}
		return maxError;
	}

	function pathSegment(start:MotionVector3, end:MotionVector3, camera:Projection, halfWidth:Float) {
		var limit = camera.near - camera.focalLength;
		if (start.z < limit && end.z < limit) return;
		var a = start, b = end;
		if (start.z < limit || end.z < limit) {
			var t = (limit - start.z) / (end.z - start.z);
			capTip.set(start.x + (end.x - start.x) * t, start.y + (end.y - start.y) * t, limit);
			if (start.z < limit) a = capTip;
			else b = capTip;
		}
		if (!camera.project(a, projected) || !camera.project(b, capStart)) return;
		var dx = capStart.x - projected.x;
		var dy = capStart.y - projected.y;
		var length = Math.sqrt(dx * dx + dy * dy);
		if (length <= 0.001) return;
		var nx = -dy * halfWidth / length;
		var ny = dx * halfWidth / length;
		quad[0].set(projected.x + nx, projected.y + ny, 0);
		quad[1].set(projected.x - nx, projected.y - ny, 0);
		quad[2].set(capStart.x - nx, capStart.y - ny, 0);
		quad[3].set(capStart.x + nx, capStart.y + ny, 0);
		strip.addQuad(quad[0], quad[1], quad[2], quad[3], 0, 0, 1, 1);
	}

	public function draw(item:RenderItem, camera:FlxCamera, sampler:PathSampler) {
		var sprite = item.sprite;
		var hold = item.note != null && item.note.sustain;
		var frame = @:privateAccess sprite._frame;
		if (hold && sprite.clipRect != null && sprite.frames != null && sprite.animation.frameIndex >= 0)
			frame = sprite.frames.frames[sprite.animation.frameIndex];
		if (frame == null || frame.parent == null || frame.frame.width <= 0 || frame.frame.height <= 0) return;
		var view = item.view;
		var rows = hold ? sampler.session.holdSubdivisions : 1;
		var pathProgress = hold ? item.note.trim : 0.0;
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
			holdRows++;
			if (hold) {
				if (row == 0) holdEdge(item, sampler, frame, item.note.trim, quad[0], quad[1]);
				else {
					copyVertex(quad[3], quad[0]);
					copyVertex(quad[2], quad[1]);
				}
				var step = (1 - item.note.trim) / rows;
				var textureProgress = item.note.trim + (row + 1) * step;
				holdEdge(item, sampler, frame, item.note.sustainEnd ? pathProgress + step : textureProgress, quad[3], quad[2]);
				if (item.note.sustainEnd) {
					midpoint(quad[0], quad[1], capStart);
					midpoint(quad[3], quad[2], capTip);
					var fraction = HoldGeometry.capFraction(capStart, capTip, view.camera, Math.abs(item.note.span) * step);
					if (fraction < 1) {
						limitEdge(quad[0], quad[3], fraction);
						limitEdge(quad[1], quad[2], fraction);
						step *= fraction;
					}
					quad[3].v = quad[2].v = frame.uv.top + textureProgress * (frame.uv.bottom - frame.uv.top);
					pathProgress += step;
				}
			} else {
				for (i in 0...4) {
					var u = i == 1 || i == 2 ? 1.0 : 0.0;
					var v = i >= 2 ? 1.0 : 0.0;
					var vertex = quad[i];
					vertex.u = frame.uv.left + u * (frame.uv.right - frame.uv.left);
					vertex.v = frame.uv.top + v * (frame.uv.bottom - frame.uv.top);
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
		drawMesh(item, camera, frame, null);
		if (view.copiesX.length > 0) {
			var left = strip.vertices[0], right = left;
			var i = 2;
			while (i < strip.vertices.length) {
				left = Math.min(left, strip.vertices[i]);
				right = Math.max(right, strip.vertices[i]);
				i += 2;
			}
			for (offset in view.copiesX) {
				if (right + offset < camera.viewMarginLeft || left + offset > camera.viewMarginRight) continue;
				copyOffset.set(offset, 0);
				drawMesh(item, camera, frame, copyOffset);
			}
		}
	}

	function drawMesh(item:RenderItem, camera:FlxCamera, frame:FlxFrame, offset:flixel.math.FlxPoint) {
		drawCalls++;
		triangles += Std.int(strip.indices.length / 3);
		var sprite = item.sprite;
		camera.drawTriangles(frame.parent, strip.vertices, strip.indices, strip.uvtData, null, offset, sprite.blend, false, sprite.antialiasing, tint, sprite.shader);
		if (item.glow > 0) {
			glowTint.alphaMultiplier = item.glow * item.opacity;
			camera.drawTriangles(frame.parent, strip.vertices, strip.indices, strip.uvtData, null, offset, openfl.display.BlendMode.ADD, false, sprite.antialiasing, glowTint);
			drawCalls++;
			triangles += Std.int(strip.indices.length / 3);
		}
	}

	function holdEdge(item:RenderItem, sampler:PathSampler, frame:FlxFrame, progress:Float, left:Vertex, right:Vertex) {
		var halfWidth = (item.holdWidth > 0 ? item.holdWidth : frame.frame.width * item.sprite.scale.x) * 0.5;
		if (@:privateAccess item.sprite.checkFlipX()) halfWidth = -halfWidth;
		left.u = frame.uv.left;
		right.u = frame.uv.right;
		left.v = right.v = frame.uv.top + progress * (frame.uv.bottom - frame.uv.top);
		sampler.holdPair(item, halfWidth, progress, left, right);
		var sign = item.receptor.scrollSign;
		if (item.holdDirection == 1) return;
		if (item.holdDirection != 0) {
			var angle = item.holdDirection == 2 ? 0 : item.holdAngle * Math.PI / 180;
			var x = (left.x + right.x) * 0.5;
			var y = (left.y + right.y) * 0.5;
			var z = (left.z + right.z) * 0.5;
			var dx = right.x - left.x, dy = right.y - left.y, dz = right.z - left.z;
			var width = Math.sqrt(dx * dx + dy * dy + dz * dz) * (halfWidth < 0 ? -0.5 : 0.5);
			left.set(x - Math.sin(angle) * width, y + Math.cos(angle) * width, z);
			right.set(x + Math.sin(angle) * width, y - Math.cos(angle) * width, z);
		} else if (!sampler.session.optimizeHolds) {
			sampler.holdPoint(item, 0, progress, tangentEnd, false, false, sign);
			HoldGeometry.align(left, right, tangentEnd, item.view.camera, halfWidth < 0 ? -sign : sign);
		}
	}

	static inline function midpoint(left:Vertex, right:Vertex, out:MotionVector3) {
		out.set((left.x + right.x) * 0.5, (left.y + right.y) * 0.5, (left.z + right.z) * 0.5);
	}

	static inline function limitEdge(start:Vertex, end:Vertex, fraction:Float) {
		end.set(start.x + (end.x - start.x) * fraction, start.y + (end.y - start.y) * fraction,
			start.z + (end.z - start.z) * fraction);
	}

	static inline function copyVertex(from:Vertex, to:Vertex) {
		to.set(from.x, from.y, from.z);
		to.u = from.u;
		to.v = from.v;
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
		sampler.holdPoint(hold, 0, t, tangentEnd, false, true, hold.receptor.scrollSign);
		var dx = (tangentEnd.x - tangentStart.x) * hold.receptor.scrollSign;
		var dy = (tangentEnd.y - tangentStart.y) * hold.receptor.scrollSign;
		if (dx * dx + dy * dy < 0.000001) return null;
		return Math.atan2(-dx, dy);
	}

	public function destroy() {
		copyOffset.put();
		if (pathPixel != null) pathPixel.destroy();
		strip.destroy();
	}
}
