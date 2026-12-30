package modchart.pmr.rendering;

import modchart.pmr.core.EntityHandle;
import flixel.FlxBasic;
import modchart.pmr.core.NoteSnapshot;
import modchart.pmr.core.ReceptorSnapshot;
import modchart.pmr.geometry.PathSampler;
import modchart.pmr.math.MotionVector3;
import modchart.pmr.rendering.RenderQueue.RenderItem;
import objects.Note;
import objects.StrumNote;
import states.PlayState;

class RenderPipeline extends FlxBasic {
	final game:PlayState;
	final session:MotionSession;
	final queue = new RenderQueue();
	final batch = new BatchRenderer();
	final sampler:PathSampler;
	final center = new MotionVector3();
	final receptors:Map<StrumNote,ReceptorSnapshot> = [];
	final slots:Array<Note> = [];
	final snapshots:Array<NoteSnapshot> = [];
	var notesVisible:Bool;
	var strumsVisible:Bool;
	var seek = false;

	public function new(game:PlayState, session:MotionSession) {
		super();
		this.game = game;
		this.session = session;
		sampler = new PathSampler(session);
		camera = game.camHUD;
		notesVisible = game.notes.visible;
		strumsVisible = game.strumLineNotes.visible;
		game.notes.visible = game.strumLineNotes.visible = false;
	}

	public function markSeek() seek = true;

	override public function draw() {
		if (session.disposed || !camera.visible || camera.height <= 0) return;
		try {
			var time = Conductor.songPosition;
			session.update(time, Conductor.getBeat(time - ClientPrefs.data.noteOffset), seek);
			seek = false;
			for (view in session.registry.ordered) view.camera.resize(camera.width, camera.height);
			capture();
			queue.sort();
			for (item in queue.items) if (item.opacity > 0) batch.draw(item, camera, sampler);
		} catch (error:Dynamic) {
			restore();
			visible = false;
			trace('[PMR] $error');
		}
		queue.clear();
	}

	function capture() {
		receptors.clear();
		for (line in game.strumLines) {
			for (lane in 0...line.receptors.members.length) {
				var strum = line.receptors.members[lane];
				if (strum == null || !strum.exists) continue;
				var receptor = new ReceptorSnapshot(line.id, lane, strum.x, strum.y, strum.width, strum.height, strum.alpha);
				var count = line.receptors.members.length;
				receptor.count = count;
				receptor.player = line.index;
				if (line.index < 2 && game.strumLines.length >= 2) {
					var other = game.strumLines[1 - line.index].receptor(lane);
					if (other != null) receptor.swapOffset = other.x - strum.x;
				}
				var mirror = line.receptor(count - 1 - lane);
				var adjacent = line.receptor(lane % 2 == 0 ? lane + 1 : lane - 1);
				if (mirror != null) receptor.flipOffset = mirror.x - strum.x;
				if (adjacent != null) receptor.invertOffset = adjacent.x - strum.x;
				receptors.set(strum, receptor);
				enqueue(strum, receptor, null);
			}
		}
		var members = game.notes.members;
		for (i in 0...members.length) {
			var note = members[i];
			if (note == null || !note.exists || !note.alive) {
				if (i < slots.length) slots[i] = null;
				continue;
			}
			var receptor = receptors.get(game.getStrumForNote(note));
			if (receptor == null) continue;
			if (slots[i] != note || snapshots[i] == null || snapshots[i].time != note.strumTime) {
				var generation = snapshots[i] == null ? 1 : snapshots[i].id.generation + 1;
				snapshots[i] = new NoteSnapshot(new EntityHandle(i, generation));
				slots[i] = note;
			}
			var snapshot = snapshots[i];
			snapshot.capture(receptor, note.strumTime, note.distance, note.x, note.y, note.isSustainNote, note.wasGoodHit, note.alpha);
			snapshot.sourceTime = note.parent == null ? note.strumTime : note.parent.strumTime;
			enqueue(note, receptor, snapshot);
		}
		for (i in members.length...slots.length) slots[i] = null;
	}

	function enqueue(sprite:FlxSprite, receptor:ReceptorSnapshot, note:NoteSnapshot) {
		if (!sprite.visible || sprite.alpha <= 0 || sprite.frame == null || sprite.graphic == null) return;
		for (view in session.registry.ordered) {
			if (!view.visible || !view.activeAt(view.motionBeat) || !view.accepts(receptor.line)) continue;
			var item = queue.push(view, sprite, receptor, note);
			item.opacity = sprite.alpha * sampler.sample(item, sprite.x + sprite.width * 0.5, sprite.y + sprite.height * 0.5, center, true);
			item.depth = center.z;
		}
	}

	function restore() {
		if (game.notes != null) game.notes.visible = notesVisible;
		if (game.strumLineNotes != null) game.strumLineNotes.visible = strumsVisible;
	}

	override public function destroy() {
		restore();
		queue.clear();
		batch.destroy();
		super.destroy();
	}
}
