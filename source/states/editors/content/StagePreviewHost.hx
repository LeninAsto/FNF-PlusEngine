package states.editors.content;

import flixel.FlxBasic;
import flixel.group.FlxGroup.FlxTypedGroup;
import objects.Bar;
import objects.HealthIcon;
import objects.StrumNote;
import states.editors.ScriptStageEditorState;
import states.play.HealthIconHud;
import states.play.HudSafeZone;

class StagePreviewHost {
	public var game(default, null):PlayState;
	public var song(default, null):backend.Song.SwagSong;
	var baseline:Array<{object:FlxSprite, x:Float, y:Float, alpha:Float, visible:Bool, angle:Float, scaleX:Float, scaleY:Float}> = [];

	public function new(editor:ScriptStageEditorState, stageName:String) {
		game = new StagePreviewPlayState();
		game.camGame = editor.camGame;
		game.camHUD = editor.camHUD;
		game.camOther = editor.camOther;
		game.defaultCamZoom = editor.defaultCamZoom;
		game.BF_X = editor.boyfriendGroup.x; game.BF_Y = editor.boyfriendGroup.y;
		game.DAD_X = editor.dadGroup.x; game.DAD_Y = editor.dadGroup.y;
		game.GF_X = editor.gfGroup.x; game.GF_Y = editor.gfGroup.y;
		game.gfGroup = editor.gfGroup;
		game.dadGroup = editor.dadGroup;
		game.boyfriendGroup = editor.boyfriendGroup;
		game.gf = editor.gf;
		game.dad = editor.dad;
		game.boyfriend = editor.boyfriend;
		game.notes = new FlxTypedGroup();
		game.uiGroup = new FlxSpriteGroup();
		game.uiGroup.cameras = [editor.camHUD];
		// Preserve the stage's actual display order, including JSON and native objects.
		for (object in editor.members) if (object != null) game.add(object);
		game.add(game.uiGroup);
		game.add(game.strumLineNotes);
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		@:privateAccess game.luaDebugGroup = new FlxTypedGroup<psychlua.backend.DebugLuaText>();
		@:privateAccess game.luaDebugGroup.cameras = [editor.camOther];
		@:privateAccess editor.add(game.luaDebugGroup);
		#end
		song = {
			song: editor.songName, notes: [{sectionNotes: [], sectionBeats: 4, mustHitSection: true}], events: [],
			bpm: 100, needsVoices: false, speed: 1, offset: 0,
			player1: editor.boyfriend != null ? editor.boyfriend.curCharacter : 'bf',
			player2: editor.dad != null ? editor.dad.curCharacter : 'dad', gfVersion: editor.gf != null ? editor.gf.curCharacter : 'gf',
			stage: stageName, format: 'psych_v1'
		};
		createHud(editor);
		createStrums(editor);
		for (object in [game.gfGroup, game.dadGroup, game.boyfriendGroup, game.gf, game.dad, game.boyfriend, game.healthBar, game.iconP1, game.iconP2, game.scoreTxt, game.comboGroup]) remember(object);
		@:privateAccess remember(game.timeBar);
		@:privateAccess remember(game.timeTxt);
		for (strum in game.strumLineNotes.members) remember(strum);
	}

	function remember(object:FlxSprite):Void {
		if (object == null) return;
		baseline.push({object: object, x: object.x, y: object.y, alpha: object.alpha, visible: object.visible,
			angle: object.angle, scaleX: object.scale.x, scaleY: object.scale.y});
	}

	public function resetPreview():Void {
		for (entry in baseline) if (entry.object != null && entry.object.exists) {
			entry.object.setPosition(entry.x, entry.y);
			entry.object.alpha = entry.alpha;
			entry.object.visible = entry.visible;
			entry.object.angle = entry.angle;
			entry.object.scale.set(entry.scaleX, entry.scaleY);
		}
		game.camGame.alpha = game.camHUD.alpha = game.camOther.alpha = 1;
		game.defaultCamZoom = game.camGame.zoom;
	}

	function createStrums(editor:ScriptStageEditorState):Void {
		var oldSong = PlayState.SONG;
		PlayState.SONG = song;
		try {
			var x = ClientPrefs.data.middleScroll ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X;
			var y = HudSafeZone.y() + (ClientPrefs.data.downScroll ? HudSafeZone.height() - 150 : 50);
			for (player in 0...2) for (index in 0...4) {
				var strum = new StrumNote(x, y, index, player);
				strum.downScroll = ClientPrefs.data.downScroll;
				if (player == 0) {
					strum.alpha = !ClientPrefs.data.opponentStrums ? 0 : (ClientPrefs.data.middleScroll ? 0.35 : 1);
					if (ClientPrefs.data.middleScroll) {
						strum.x += 310;
						if (index > 1) strum.x += HudSafeZone.width() / 2 + 25;
					}
					game.opponentStrums.add(strum);
				} else game.playerStrums.add(strum);
				game.strumLineNotes.add(strum);
				strum.playerPosition();
			}
		} catch (e:Dynamic) trace('[ScriptStageEditor] preview receptors: $e');
		PlayState.SONG = oldSong;
		game.strumLineNotes.cameras = [editor.camHUD];
		editor.add(game.strumLineNotes);
		game.comboGroup = new FlxSpriteGroup();
		game.comboGroup.cameras = [ClientPrefs.data.comboInGame ? editor.camGame : editor.camHUD];
		game.add(game.comboGroup);
		editor.add(game.comboGroup);
	}

	function createHud(editor:ScriptStageEditorState):Void {
		var hud = game.uiGroup;
		var showTime = ClientPrefs.data.timeBarType != 'Disabled';
		@:privateAccess game.timeTxt = new FlxText(PlayState.STRUM_X + FlxG.width / 2 - 248, ClientPrefs.data.downScroll ? HudSafeZone.y() + HudSafeZone.height() - 44 : 19, 400, '0:00', 32);
		@:privateAccess game.timeTxt.setFormat(Paths.font('vcr.ttf'), 32, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		@:privateAccess game.timeTxt.visible = showTime;
		@:privateAccess game.timeBar = new Bar(0, game.timeTxt.y + game.timeTxt.height / 4, 'timeBar', function() return 0, 0, 1);
		game.timeBar.x = HudSafeZone.x() + (HudSafeZone.width() - game.timeBar.width) / 2;
		game.timeBar.visible = showTime;
		hud.add(game.timeBar);
		@:privateAccess hud.add(game.timeTxt);
		game.healthBar = new Bar(0, HudSafeZone.y() + HudSafeZone.height() * (ClientPrefs.data.downScroll ? 0.11 : 0.89), 'healthBar', function() return game.health, 0, 2);
		game.healthBar.x = HudSafeZone.x() + (HudSafeZone.width() - game.healthBar.width) / 2;
		game.healthBar.leftToRight = false;
		game.healthBar.visible = !ClientPrefs.data.hideHud;
		game.healthBar.alpha = ClientPrefs.data.healthBarAlpha;
		hud.add(game.healthBar);
		game.iconP1 = new HealthIcon(editor.boyfriend != null ? editor.boyfriend.healthIcon : 'bf', true, true, editor.boyfriend != null ? editor.boyfriend.iconFps : 24);
		game.iconP2 = new HealthIcon(editor.dad != null ? editor.dad.healthIcon : 'dad', false, true, editor.dad != null ? editor.dad.iconFps : 24);
		game.iconP1.y = game.iconP2.y = game.healthBar.y - 75;
		game.iconP1.visible = game.iconP2.visible = !ClientPrefs.data.hideHud;
		game.iconP1.alpha = game.iconP2.alpha = ClientPrefs.data.healthBarAlpha;
		hud.add(game.iconP1);
		hud.add(game.iconP2);
		if (editor.dad != null && editor.boyfriend != null) game.reloadHealthBarColors();
		game.healthBar.update(0);
		HealthIconHud.position(game.healthBar, false, '', false, game.iconP1, game.iconP2, null);
		game.scoreTxt = new FlxText(0, game.healthBar.y + 40, FlxG.width, 'Score: 0 | Misses: 0 | Rating: ?', 20);
		game.scoreTxt.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE, CENTER, OUTLINE, FlxColor.BLACK);
		game.scoreTxt.visible = !ClientPrefs.data.hideHud;
		hud.add(game.scoreTxt);
		editor.add(hud);
	}

	public function syncCharacters(editor:ScriptStageEditorState):Void {
		game.gf = editor.gf;
		game.dad = editor.dad;
		game.boyfriend = editor.boyfriend;
		song.gfVersion = editor.gf != null ? editor.gf.curCharacter : 'none';
		song.player2 = editor.dad != null ? editor.dad.curCharacter : 'none';
		song.player1 = editor.boyfriend != null ? editor.boyfriend.curCharacter : 'none';
		baseline = baseline.filter(function(entry) return !Std.isOfType(entry.object, objects.Character));
		remember(editor.gf); remember(editor.dad); remember(editor.boyfriend);
		game.iconP1.changeIcon(editor.boyfriend != null ? editor.boyfriend.healthIcon : 'bf');
		game.iconP2.changeIcon(editor.dad != null ? editor.dad.healthIcon : 'dad');
		if (editor.dad != null && editor.boyfriend != null) game.reloadHealthBarColors();
		HealthIconHud.position(game.healthBar, false, '', false, game.iconP1, game.iconP2, null);
	}

	public function destroy(editor:ScriptStageEditorState):Void {
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		@:privateAccess editor.remove(game.luaDebugGroup, true);
		@:privateAccess game.luaDebugGroup.destroy();
		#end
		editor.remove(game.strumLineNotes, true);
		editor.remove(game.comboGroup, true);
		game.opponentStrums.clear();
		game.playerStrums.clear();
		game.strumLineNotes.destroy();
		game.comboGroup.destroy();
		editor.remove(game.uiGroup, true);
		game.uiGroup.destroy();
		game.clear();
		game = null;
	}
}

// The editor owns and draws these objects. The preview PlayState keeps only
// non-owning references so FlxContainer does not remove them from the editor.
private class StagePreviewPlayState extends PlayState {
	override function onMemberAdd(member:FlxBasic):Void {}
	override function onMemberRemove(member:FlxBasic):Void {}
}
