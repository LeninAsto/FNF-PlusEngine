package modchart.pmr.geometry;

import modchart.pmr.math.MotionVector3;
import modchart.pmr.modifiers.MotionModifier.MotionSample;
import modchart.pmr.rendering.RenderQueue.RenderItem;

class PathSampler {
	public final session:MotionSession;
	public var spawnDuration:Float = 2000;
	public var zScale:Float = 1;
	public var noteOffset:Float = 0;
	final sampleData:MotionSample = {line:'', lane:0, distance:0, receptor:false, sustain:false, x:0, y:0, z:0};
	public function new(session:MotionSession) this.session = session;

	public function prepareHold(item:RenderItem) {
		var view = item.view;
		var line = item.receptor.line, lane = item.receptor.lane;
		item.holdLength = view.parameter('longHolds',line,0,lane) - view.parameter('shortHolds',line,0,lane);
		var pitch = view.parameter('holdRotateX',line,0,lane);
		var yaw = view.parameter('holdRotateY',line,0,lane);
		var roll = view.parameter('holdRotateZ',line,0,lane);
		item.rotateHold = pitch != 0 || yaw != 0 || roll != 0;
		if (!item.rotateHold) return;
		if (item.holdRotation == null) {
			item.holdRotation = new modchart.pmr.math.MotionQuaternion();
			item.holdPivot = new MotionVector3();
		}
		item.holdRotation.setEuler(pitch,yaw,roll);
		var note = item.note;
		var head = (note.sourceTime - note.time) / Math.max(0.0001,note.stepTime);
		holdPoint(item,0,head,item.holdPivot);
	}

	static inline function rotateHold(item:RenderItem, point:MotionVector3) {
		var pivot = item.holdPivot;
		point.set(point.x - pivot.x, point.y - pivot.y, point.z - pivot.z);
		item.holdRotation.rotate(point,point);
		point.set(point.x + pivot.x, point.y + pivot.y, point.z + pivot.z);
	}

	public function holdPair(item:RenderItem, halfWidth:Float, progress:Float, left:MotionVector3, right:MotionVector3) {
		holdPoint(item, -halfWidth, progress, left);
		var graph = item.view.graph;
		var angledCap = item.note.sustainEnd && sampleData.localY != 0;
		if (!session.optimizeHolds && (item.sprite.angle != 0 || angledCap
			|| (!graph.centerline && !graph.sharesHoldEdges))) {
			holdPoint(item, halfWidth, progress, right);
			return;
		}
		right.set(sampleData.x - 2 * sampleData.localX, sampleData.y - 2 * sampleData.localY,
			(sampleData.z - 2 * sampleData.localZ) * sampleData.depthFactor);
		item.view.lane(sampleData.line, sampleData.lane).world(right);
		if (item.rotateHold) rotateHold(item,right);
	}

	public function holdPoint(item:RenderItem, across:Float, progress:Float, point:MotionVector3, center:Bool = false, local:Bool = false, probe:Float = 0):Float {
		var note = item.note;
		var receptor = item.receptor;
		var distance = note.distance + note.span * progress;
		var length = item.holdLength;
		if (length != 0) distance += (note.time + note.stepTime * progress - note.sourceTime) * receptor.pixelsPerMs * receptor.scrollSign * length;
		var angle = item.sprite.angle * Math.PI / 180;
		var x = note.x + item.sprite.width * 0.5 + across * Math.cos(angle) - note.span * progress * Math.sin(angle);
		var y = receptor.y + receptor.height * 0.5 + distance + across * Math.sin(angle);
		var opacity = sample(item, x, y, point, center, local, progress, across, probe, length);
		if (item.rotateHold && point != item.holdPivot) rotateHold(item,point);
		return opacity;
	}

	public function sample(item:RenderItem, x:Float, y:Float, point:MotionVector3, center:Bool = false, local:Bool = false,
			progress:Float = 0, across:Float = 0, probe:Float = 0, length:Float = 0):Float {
		var note = item.note;
		var receptor = item.receptor;
		sampleData.line = receptor.line;
		sampleData.lane = receptor.lane;
		sampleData.receptor = note == null && probe == 0;
		sampleData.sustain = note != null && note.sustain;
		sampleData.distance = (note == null ? 0 : note.distance) + probe;
		sampleData.sustainEnd = sampleData.sustain && note.sustainEnd && probe == 0;
		if (sampleData.sustain) sampleData.distance += note.span * progress;
		sampleData.mine = note != null && note.mine;
		sampleData.player = receptor.player;
		sampleData.field = item.view.id;
		sampleData.view = item.view;
		sampleData.center = center;
		sampleData.visual = item;
		sampleData.pathProbe = note == null && probe != 0;
		sampleData.depthFactor = -item.view.camera.focalLength * 0.001 * zScale;
		sampleData.songTime = session.songTime;
		sampleData.noteOffset = noteOffset;
		sampleData.beatDuration = session.beatDuration;
		sampleData.strumTime = note == null ? session.songTime : note.time;
		sampleData.sourceTime = note == null ? session.songTime : note.sourceTime;
		sampleData.sampleTime = sampleData.sustain ? note.time + note.stepTime * progress : sampleData.strumTime;
		if (sampleData.sustain && length != 0) {
			var extra = (sampleData.sampleTime - note.sourceTime) * length;
			sampleData.sampleTime += extra;
			sampleData.distance += extra * receptor.pixelsPerMs * receptor.scrollSign;
		}
		sampleData.laneOffset = receptor.laneOffset;
		sampleData.laneCenterX = receptor.laneCenterX;
		sampleData.laneCenterY = receptor.laneCenterY;
		sampleData.reverseTravel = receptor.reverseTravel;
		sampleData.scrollSign = receptor.scrollSign;
		sampleData.scrollAngle = receptor.scrollAngle;
		sampleData.pixelsPerMs = receptor.pixelsPerMs;
		sampleData.scrollOffset = 0;
		sampleData.receptorX = receptor.x + receptor.width * 0.5;
		sampleData.receptorY = receptor.y + receptor.height * 0.5;
		sampleData.arrowSize = receptor.width;
		sampleData.laneCount = receptor.count;
		sampleData.beat = item.view.motionBeat;
		sampleData.swapOffset = receptor.swapOffset;
		sampleData.centerOffset = item.view.camera.centerY - receptor.y - receptor.height * 0.5;
		sampleData.localX = item.attachment ? x - receptor.x - receptor.width * 0.5 : x - item.sprite.x - item.sprite.width * 0.5;
		sampleData.localY = item.attachment ? y - receptor.y - receptor.height * 0.5 : y - item.sprite.y - item.sprite.height * 0.5;
		if (sampleData.sustain) {
			sampleData.localX = across;
			sampleData.localY = 0;
		}
		if (probe != 0) {
			sampleData.localX = sampleData.localY = 0;
			var pixelSpeed = note != null && note.sustain && note.stepTime > 0 ? Math.abs(note.span) / note.stepTime : receptor.pixelsPerMs;
			sampleData.sampleTime += probe * receptor.scrollSign / Math.max(0.00001, pixelSpeed);
			if (note == null) sampleData.sourceTime = sampleData.strumTime = sampleData.sampleTime;
			y += probe;
		}
		sampleData.flipOffset = receptor.flipOffset;
		sampleData.invertOffset = receptor.invertOffset;
		sampleData.flippedPairOffset = receptor.flippedPairOffset;
		sampleData.centerX = item.view.camera.centerX;
		sampleData.centerY = item.view.camera.centerY;
		sampleData.opacity = 1;
		if (note != null && !note.sustain) {
			x += note.x - item.sprite.x;
			y += note.y - item.sprite.y;
		}
		sampleData.x = x;
		sampleData.y = y;
		sampleData.z = 0;
		sampleData.localZ = 0;
		if (!center && probe == 0 && (item.planeXX != 1 || item.planeYY != 1 || item.planeXY != 0 || item.planeYX != 0
				|| item.planeXZ != 0 || item.planeYZ != 0)) {
			var vx = sampleData.localX, vy = sampleData.localY;
			sampleData.localX = vx * item.planeXX + vy * item.planeYX;
			sampleData.localY = vx * item.planeXY + vy * item.planeYY;
			sampleData.localZ = (vx * item.planeXZ + vy * item.planeYZ) * 1000;
			sampleData.x += sampleData.localX - vx;
			sampleData.y += sampleData.localY - vy;
			sampleData.z += sampleData.localZ;
		}
		if (!center && probe == 0 && (item.angleX != 0 || item.angleY != 0 || item.angleZ != 0 || item.scaleX != 1 || item.scaleY != 1)) {
			modchart.pmr.modifiers.ChannelEffect.scaleLocal(sampleData, item.scaleX, item.scaleY);
			modchart.pmr.modifiers.ChannelEffect.rotateLocal(sampleData, item.angleZ, 'Z');
			modchart.pmr.modifiers.ChannelEffect.rotateLocal(sampleData, item.angleY, 'Y');
			modchart.pmr.modifiers.ChannelEffect.rotateLocal(sampleData, item.angleX, 'X');
		}
		if (!center && probe == 0 && (item.fieldAngleX != 0 || item.fieldAngleY != 0 || item.fieldAngleZ != 0)) {
			modchart.pmr.modifiers.ChannelEffect.rotateLocal(sampleData, item.fieldAngleZ, 'Z');
			modchart.pmr.modifiers.ChannelEffect.rotateLocal(sampleData, item.fieldAngleY, 'Y');
			modchart.pmr.modifiers.ChannelEffect.rotateLocal(sampleData, item.fieldAngleX, 'X');
		}
		if (item.view.graph.centerline && !center && !sampleData.sustain && probe == 0 && !local) {
			point.set(item.baseX + sampleData.localX, item.baseY + sampleData.localY, item.baseZ + sampleData.localZ * sampleData.depthFactor);
			return item.view.lane(sampleData.line, sampleData.lane).world(point);
		}
		var opacity = session.evaluate(item.view, sampleData, point, local) * Math.max(0, Math.min(1, sampleData.opacity));
		if (center) {
			item.glow = Math.max(0, Math.min(1, sampleData.glow));
			if (item.view.graph.centerline) {
				item.baseX = sampleData.x;
				item.baseY = sampleData.y;
				item.baseZ = sampleData.z * sampleData.depthFactor;
			}
		}
		return opacity;
	}
}
