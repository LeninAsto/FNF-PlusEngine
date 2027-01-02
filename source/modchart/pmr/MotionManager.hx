package modchart.pmr;

import modchart.pmr.scripting.MotionAPI;
import modchart.pmr.scripting.MotionCommands;
import modchart.pmr.rendering.RenderPipeline;
import states.PlayState;

class MotionManager {
	public final game:PlayState;
	public final session:MotionSession;
	public final api:MotionAPI;
	public final commands:MotionCommands;
	public var renderer(default,null):RenderPipeline;
	var seek:Bool = false;

	public function new(game:PlayState, initialMiddleScroll:Bool, initialDownScroll:Bool) {
		this.game = game;
		session = new MotionSession(initialMiddleScroll, initialDownScroll);
		api = new MotionAPI(game, session);
		commands = new MotionCommands(game);
	}

	public function request():Bool return session.requested;

	public function activate():Bool {
		if (ClientPrefs.data.modchartRenderer.toLowerCase() == 'zoro') return false;
		if (!session.requested || renderer != null || game.playfieldRenderer != null) return false;
		if (game.notes == null || game.strumLineNotes == null || game.noteGroup == null) return false;
		renderer = new RenderPipeline(game, session);
		game.noteGroup.insert(game.noteGroup.members.indexOf(game.strumLineNotes) + 1, renderer);
		return true;
	}

	public function markSeek():Void {
		seek = true;
		if (renderer != null) renderer.markSeek();
	}

	public function tick():Void {
		commands.tick(seek);
		seek = false;
		activate();
	}

	public function dispose():Void {
		if (renderer != null) {
			game.noteGroup.remove(renderer, true);
			renderer.destroy();
			renderer = null;
		}
		session.dispose();
	}
}
