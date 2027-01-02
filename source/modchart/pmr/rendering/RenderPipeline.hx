package modchart.pmr.rendering;

import modchart.pmr.core.EntityHandle;
import flixel.FlxBasic;
import modchart.pmr.core.NoteSnapshot;
import modchart.pmr.core.ReceptorSnapshot;
import modchart.pmr.geometry.PathSampler;
import modchart.pmr.math.MotionVector3;
import modchart.pmr.rendering.RenderQueue.RenderItem;
import objects.Note;
import objects.NoteSplash;
import objects.SustainSplash;
import objects.StrumNote;
import states.PlayState;
import states.play.HudSafeZone;

class RenderPipeline extends FlxBasic {
	final game:PlayState;
	final session:MotionSession;
	final queue = new RenderQueue();
	final batch = new BatchRenderer();
	final sampler:PathSampler;
	final center = new MotionVector3();
	final receptors:Map<StrumNote,ReceptorSnapshot> = [];
	final receptorSlots:Array<ReceptorSnapshot> = [];
	final slots:Array<Note> = [];
	final snapshots:Array<NoteSnapshot> = [];
	var notesVisible:Bool;
	var strumsVisible:Bool;
	var splashVisible:Bool;
	var coverVisible:Bool;
	var seek = false;

	public function new(game:PlayState, session:MotionSession) {
		super();
		this.game = game;
		this.session = session;
		sampler = new PathSampler(session);
		camera = game.camHUD;
		notesVisible = game.notes.visible;
		strumsVisible = game.strumLineNotes.visible;
		splashVisible = game.grpNoteSplashes.visible;
		coverVisible = game.grpHoldSplashes.visible;
		game.notes.visible = game.strumLineNotes.visible = false;
		game.grpNoteSplashes.visible = game.grpHoldSplashes.visible = false;
	}

	public function markSeek() seek = true;

	override public function draw() {
		if (session.disposed || !camera.visible || camera.height <= 0) return;
		var frameStart = haxe.Timer.stamp();
		modchart.pmr.MotionDebug.resetFrame();
		try {
			var time = game.motionSongPosition();
			session.optimizeHolds = ClientPrefs.data.optimizeHolds;
			session.beatDuration = Conductor.crochet;
			sampler.spawnDuration = game.noteSpawnWindow();
			sampler.zScale = ClientPrefs.data.zScale;
			sampler.noteOffset = ClientPrefs.data.noteOffset;
			var updateStart = haxe.Timer.stamp();
			session.update(time, Conductor.getBeat(time - ClientPrefs.data.noteOffset), seek);
			modchart.pmr.MotionDebug.updateMs = (haxe.Timer.stamp() - updateStart) * 1000;
			seek = false;
			for (view in session.registry.ordered) view.resize(camera.width, camera.height);
			var captureStart = haxe.Timer.stamp();
			capture();
			modchart.pmr.MotionDebug.captureMs = (haxe.Timer.stamp() - captureStart) * 1000;
			queue.sort();
			var renderStart = haxe.Timer.stamp();
			batch.resetDebug();
			for (item in queue.items) if (item.layer == 0) batch.drawPath(item, camera, sampler);
			for (item in queue.items) if (item.opacity > 0) batch.draw(item, camera, sampler);
			modchart.pmr.MotionDebug.renderMs = (haxe.Timer.stamp() - renderStart) * 1000;
			modchart.pmr.MotionDebug.frameMs = (haxe.Timer.stamp() - frameStart) * 1000;
			modchart.pmr.MotionDebug.queueItems = queue.items.length;
			for (item in queue.items) {
				switch (item.layer) {
					case 0: modchart.pmr.MotionDebug.pathItems++;
					case 1: modchart.pmr.MotionDebug.holdItems++;
					case 2: modchart.pmr.MotionDebug.tapItems++;
					case 3: modchart.pmr.MotionDebug.receptorItems++;
				}
			}
			modchart.pmr.MotionDebug.pathSamples = batch.pathSamples;
			modchart.pmr.MotionDebug.pathSegments = batch.pathSegments;
			modchart.pmr.MotionDebug.holdRows = batch.holdRows;
			modchart.pmr.MotionDebug.drawCalls = batch.drawCalls;
			modchart.pmr.MotionDebug.triangles = batch.triangles;
			modchart.pmr.MotionDebug.collect(session);
		} catch (error:Dynamic) {
			restore();
			visible = false;
			trace('[PMR] $error');
		}
		queue.clear();
	}

	function capture() {
		receptors.clear();
		var slot = 0;
		var travel = HudSafeZone.height() - 200;
		for (line in game.strumLines) {
			for (lane in 0...line.receptors.members.length) {
				var strum = line.receptors.members[lane];
				if (strum == null || !strum.exists) continue;
				var receptor = receptorSlots[slot++];
				if (receptor == null) {
					receptor = new ReceptorSnapshot(line.id, lane, strum.x, strum.y, strum.width, strum.height, strum.alpha);
					receptorSlots.push(receptor);
				} else receptor.capture(line.id, lane, strum.x, strum.y, strum.width, strum.height, strum.alpha);
				var count = line.receptors.members.length;
				receptor.count = count;
				receptor.pixelsPerMs = 0.45 * game.songSpeed / game.playbackRate;
				receptor.scrollSign = strum.downScroll ? -1 : 1;
				receptor.scrollAngle = (strum.direction - 90) * Math.PI / 180;
				receptor.reverseTravel = travel * receptor.scrollSign;
				receptor.player = line.index;
				if (line.index < 2 && game.strumLines.length >= 2) {
					var other = game.strumLines[1 - line.index].receptor(lane);
					if (other != null) receptor.swapOffset = other.x - strum.x;
				}
				var first = line.receptor(0);
				var last = line.receptor(count - 1);
				if (first != null && last != null) {
					receptor.laneCenterX = (first.x + first.width * 0.5 + last.x + last.width * 0.5) * 0.5;
					receptor.laneCenterY = (first.y + first.height * 0.5 + last.y + last.height * 0.5) * 0.5;
					receptor.laneOffset = strum.x + strum.width * 0.5 - receptor.laneCenterX;
				}
				var mirror = line.receptor(count - 1 - lane);
				var adjacent = line.receptor(lane % 2 == 0 ? lane + 1 : lane - 1);
				if (mirror != null) receptor.flipOffset = mirror.x - strum.x;
				if (adjacent != null) {
					receptor.invertOffset = adjacent.x - strum.x;
					var flippedPair = line.receptor(count - 1 - (lane % 2 == 0 ? lane + 1 : lane - 1));
					if (flippedPair != null && mirror != null) receptor.flippedPairOffset = flippedPair.x - mirror.x;
				}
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
			var strum = game.getStrumForNote(note);
			var receptor = receptors.get(strum);
			if (receptor == null) continue;
			if (slots[i] != note || snapshots[i] == null || snapshots[i].time != note.strumTime) {
				var generation = snapshots[i] == null ? 1 : snapshots[i].id.generation + 1;
				snapshots[i] = new NoteSnapshot(new EntityHandle(i, generation));
				slots[i] = note;
			}
			var snapshot = snapshots[i];
			var distanceShift = (Conductor.songPosition - session.songTime) * receptor.pixelsPerMs * note.multSpeed * receptor.scrollSign;
			var distance = note.distance + distanceShift;
			var x = note.x + distanceShift * strum.directionCos;
			var y = note.y + distanceShift * strum.directionSin;
			if (receptor.scrollAngle != 0) {
				if (note.copyX) x -= distance * strum.directionCos;
				if (note.copyY) y += distance * (1 - strum.directionSin);
			}
			snapshot.capture(receptor, note.strumTime, distance, x, y,
				note.isSustainNote, note.wasGoodHit, note.alpha);
			snapshot.mine = note.noteType == 'Hurt Note';
			snapshot.sourceTime = note.parent == null ? note.strumTime : note.parent.strumTime;
			if (note.isSustainNote) {
				var step = note.modchartHoldLength > 0 ? note.modchartHoldLength
					: note.sustainStepLength > 0 ? note.sustainStepLength : Conductor.stepCrochet;
				var clip = strum.sustainReduce && (note.mustPress || !note.ignoreNote)
					&& (note.wasGoodHit || (note.prevNote != null && note.prevNote.wasGoodHit && !note.canBeHit));
				var endHeight = note.isSustainEnd && note.modchartHoldLength <= 0 ? note.frameHeight * Math.abs(note.scale.y) : 0;
				snapshot.setSpan(step, game.songSpeed * note.multSpeed / game.playbackRate, clip, endHeight);
				if (snapshot.trim >= 1 || snapshot.span == 0) continue;
			}
			enqueue(note, receptor, snapshot, false, strum);
		}
		for (i in members.length...slots.length) slots[i] = null;
		captureSplashes();
	}

	function captureSplashes() {
		var count = queue.items.length;
		if (splashVisible && !NoteSplash.splashesDisabled()) {
			for (splash in game.grpNoteSplashes.members) {
				if (splash == null || !splash.exists || !splash.alive || !splash.visible || !splash.spawned) continue;
				var strum = splash.babyArrow;
				if (strum == null) {
					splash.draw();
					continue;
				}
				if (!strum.visible || !receptors.exists(strum)) continue;
				splash.refreshStrumTransform();
				enqueue(splash, receptors.get(strum), null, true);
			}
		}
		if (!coverVisible || ClientPrefs.data.hideSustainSplash || ClientPrefs.data.lowQuality) return;
		for (splash in game.grpHoldSplashes.members) {
			if (splash == null || !splash.exists || !splash.alive || !splash.visible) continue;
			var strum = splash.strumNote;
			if (strum == null || !strum.visible || !receptors.exists(strum)) continue;
			var start = queue.items.length;
			enqueue(splash, receptors.get(strum), null, true);
			for (i in start...queue.items.length) {
				var cover = queue.items[i];
				for (j in 0...count) {
					var candidate = queue.items[j];
					var note = candidate.note;
					if (note == null || !note.sustain || note.sourceTime != splash.sourceTime || candidate.view != cover.view
						|| candidate.receptor != cover.receptor || candidate.opacity <= 0) continue;
					if (cover.hold == null || Math.abs(note.distance) < Math.abs(cover.hold.note.distance)) cover.hold = candidate;
				}
			}
		}
	}

	function enqueue(sprite:FlxSprite, receptor:ReceptorSnapshot, note:NoteSnapshot, attachment:Bool = false, ?strum:StrumNote) {
		if (!sprite.visible || sprite.alpha <= 0 || sprite.frame == null || sprite.graphic == null) return;
		for (view in session.registry.ordered) {
			if (!view.visible || !view.activeAt(view.motionBeat) || !view.accepts(receptor.line)) continue;
			if (note != null) {
				var window = view.parameter('spawnTime',receptor.line,0,receptor.lane);
				if (window > 0 && note.time - session.songTime > window) {
					modchart.pmr.MotionDebug.spawnCulls++;
					continue;
				}
			}
			var item = queue.push(view, sprite, receptor, note, attachment);
			if (note != null && note.sustain) {
				item.parent = cast(sprite, Note).parent;
				item.strum = strum;
				sampler.prepareHold(item);
			}
			var x = attachment ? receptor.x + receptor.width * 0.5 : sprite.x + sprite.width * 0.5;
			var y = attachment ? receptor.y + receptor.height * 0.5 : sprite.y + sprite.height * 0.5;
			var alpha = sprite.alpha;
			if (attachment && (sprite is NoteSplash)) alpha *= receptor.alpha;
			item.opacity = alpha * (note != null && note.sustain
				? sampler.holdPoint(item, 0, (1 + note.trim) * 0.5, center, true)
				: sampler.sample(item, x, y, center, true));
			item.depth = center.z;
		}
	}

	function restore() {
		if (game.notes != null) game.notes.visible = notesVisible;
		if (game.strumLineNotes != null) game.strumLineNotes.visible = strumsVisible;
		if (game.grpNoteSplashes != null) game.grpNoteSplashes.visible = splashVisible;
		if (game.grpHoldSplashes != null) game.grpHoldSplashes.visible = coverVisible;
	}

	override public function destroy() {
		restore();
		queue.clear();
		batch.destroy();
		super.destroy();
	}
}
