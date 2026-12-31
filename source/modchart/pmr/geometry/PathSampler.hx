package modchart.pmr.geometry;

import modchart.pmr.math.MotionVector3;
import modchart.pmr.modifiers.MotionModifier.MotionSample;
import modchart.pmr.rendering.RenderQueue.RenderItem;

class PathSampler {
	public final session:MotionSession;
	final sampleData:MotionSample = {line:'', lane:0, distance:0, receptor:false, sustain:false, x:0, y:0, z:0};
	public function new(session:MotionSession) this.session = session;

	public function holdPoint(item:RenderItem, across:Float, progress:Float, point:MotionVector3, center:Bool = false, local:Bool = false):Float {
		var note = item.note;
		var receptor = item.receptor;
		var distance = note.distance + note.span * progress;
		var angle = item.sprite.angle * Math.PI / 180;
		var x = note.x + item.sprite.width * 0.5 + across * Math.cos(angle) - note.span * progress * Math.sin(angle);
		var y = receptor.y + receptor.height * 0.5 + distance + across * Math.sin(angle);
		return sample(item, x, y, point, center, local, progress, across);
	}

	public function sample(item:RenderItem, x:Float, y:Float, point:MotionVector3, center:Bool = false, local:Bool = false,
			progress:Float = 0, across:Float = 0, probe:Float = 0):Float {
		var note = item.note;
		var receptor = item.receptor;
		sampleData.line = receptor.line;
		sampleData.lane = receptor.lane;
		sampleData.receptor = note == null && probe == 0;
		sampleData.sustain = note != null && note.sustain;
		sampleData.distance = (note == null ? 0 : note.distance) + probe;
		sampleData.sustainEnd = sampleData.sustain && note.sustainEnd;
		if (sampleData.sustain && !sampleData.sustainEnd) sampleData.distance += note.span * progress;
		sampleData.mine = note != null && note.mine;
		sampleData.player = receptor.player;
		sampleData.field = item.view.id;
		sampleData.view = item.view;
		sampleData.center = center;
		sampleData.songTime = session.songTime;
		sampleData.beatDuration = session.beatDuration;
		sampleData.strumTime = note == null ? session.songTime : note.time;
		sampleData.sourceTime = note == null ? session.songTime : note.sourceTime;
		sampleData.sampleTime = sampleData.sustain && !sampleData.sustainEnd ? note.time + note.stepTime * progress : sampleData.strumTime;
		sampleData.laneOffset = receptor.laneOffset;
		sampleData.laneCenterX = receptor.laneCenterX;
		sampleData.laneCenterY = receptor.laneCenterY;
		sampleData.reverseTravel = receptor.reverseTravel;
		sampleData.scrollSign = receptor.scrollSign;
		sampleData.scrollOffset = 0;
		sampleData.travelX = sampleData.travelY = sampleData.travelZ = 0;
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
			sampleData.localY = sampleData.sustainEnd ? note.span * progress : 0;
		}
		if (probe != 0) {
			sampleData.localX = sampleData.localY = 0;
			sampleData.sampleTime += Math.abs(probe) / 0.45;
			y += probe;
		}
		sampleData.flipOffset = receptor.flipOffset;
		sampleData.invertOffset = receptor.invertOffset;
		sampleData.centerX = item.view.camera.centerX;
		sampleData.centerY = item.view.camera.centerY;
		sampleData.opacity = 1;
		sampleData.x = x;
		sampleData.y = y;
		sampleData.z = 0;
		sampleData.localZ = 0;
		return session.evaluate(item.view, sampleData, point, local) * Math.max(0, Math.min(1, sampleData.opacity));
	}
}
