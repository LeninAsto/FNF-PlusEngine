package modchart.pmr.geometry;

import modchart.pmr.math.MotionVector3;
import modchart.pmr.modifiers.MotionModifier.MotionSample;
import modchart.pmr.rendering.RenderQueue.RenderItem;

class PathSampler {
	public final session:MotionSession;
	final sampleData:MotionSample = {line:'', lane:0, distance:0, receptor:false, sustain:false, x:0, y:0, z:0};
	public function new(session:MotionSession) this.session = session;

	public function sample(item:RenderItem, x:Float, y:Float, point:MotionVector3, center:Bool = false):Float {
		var note = item.note;
		var receptor = item.receptor;
		sampleData.line = receptor.line;
		sampleData.lane = receptor.lane;
		sampleData.receptor = note == null;
		sampleData.sustain = note != null && note.sustain;
		sampleData.distance = note == null ? 0 : note.distance;
		if (sampleData.sustain) sampleData.distance += y - note.y;
		sampleData.player = receptor.player;
		sampleData.field = item.view.id;
		sampleData.view = item.view;
		sampleData.center = center;
		sampleData.strumTime = note == null ? session.songTime : note.time;
		sampleData.sourceTime = note == null ? session.songTime : note.sourceTime;
		sampleData.sampleTime = sampleData.strumTime;
		sampleData.laneCount = receptor.count;
		sampleData.beat = item.view.motionBeat;
		sampleData.swapOffset = receptor.swapOffset;
		sampleData.centerOffset = item.view.camera.centerY - receptor.y - receptor.height * 0.5;
		sampleData.localX = x - item.sprite.x - item.sprite.width * 0.5;
		sampleData.localY = y - item.sprite.y - item.sprite.height * 0.5;
		sampleData.flipOffset = receptor.flipOffset;
		sampleData.invertOffset = receptor.invertOffset;
		sampleData.centerX = item.view.camera.centerX;
		sampleData.centerY = item.view.camera.centerY;
		sampleData.opacity = 1;
		sampleData.x = x;
		sampleData.y = y;
		sampleData.z = 0;
		return session.evaluate(item.view, sampleData, point) * Math.max(0, Math.min(1, sampleData.opacity));
	}
}
