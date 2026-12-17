package states.stages;

#if EXTRA_CONTENT

import objects.Character;
import objects.Note;
import backend.StageData;

class FunkinRemix extends BaseStage
{
	var stageObjects:Array<Dynamic> = [];
	var girls:Array<Character> = [];
	var singing:Array<Bool> = [false, false, false, false, false, false];
	var pulseEnabled:Bool = false;
	var pulseColors:Array<String> = [];
	var pulseDurations:Array<Float> = [];
	var pulseIntensities:Array<Float> = [];
	var introActive:Bool = false;
	var introFinished:Bool = false;
	var introSprite:psychlua.backend.ModchartAnimateSprite;
	var introBf:psychlua.backend.ModchartAnimateSprite;
	var introGf:psychlua.backend.ModchartAnimateSprite;

	override function create()
	{
		if (PlayState.SONG.stage == 'sserafim')
			setStartCallback(function() new FlxTimer().start(0.01, function(_) startIntro()));
	}

	override function createPost()
	{
		var data = StageData.getStageFile(PlayState.SONG.stage);
		if (data.objects != null) stageObjects = data.objects;
		if (PlayState.SONG.stage != 'sserafim') return;

		boyfriendGroup.scrollFactor.set(0.99, 0.99);
		dadGroup.scrollFactor.set(0.97, 0.97);
		gfGroup.scrollFactor.set(0.95, 0.95);

		var yunjin = makeGirl('sserafim-yunjin', -621, 154);
		var chaewon = makeGirl('sserafim-chaewon', 687, 98);
		var eunchae = makeGirl('sserafim-eunchae', 770, 675);
		girls = [yunjin, dad, chaewon, eunchae, boyfriend, gf];
		setGirlsVisible([true, false, false, false, false]);
		setAlpha('backTablesCutscene', 0);
		setAlpha('burgerCutscene', 0);
		setAlpha('fucker', 1);
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (introActive && PlayState.instance.videoCutscene == null && (FlxG.keys.justPressed.ENTER || FlxG.keys.justPressed.SPACE || FlxG.keys.justPressed.ESCAPE)) finishIntro();
	}

	function startIntro():Void
	{
		if (introFinished) return;
		introActive = true;
		inCutscene = true;
		canPause = false;
		camHUD.visible = false;
		#if VIDEOS_ALLOWED
		var video = PlayState.instance.startVideo('sserafim-cutscene', false, true, false, false);
		if (video != null)
		{
			function finishVideo():Void
			{
				PlayState.instance.videoCutscene = null;
				finishIntro();
			}
			video.finishCallback = finishVideo;
			video.onSkip = finishVideo;
			video.play();
			return;
		}
		#end

		finishIntro();
	}

	function makeGetUp(path:String, x:Float, y:Float, scroll:Float):psychlua.backend.ModchartAnimateSprite
	{
		var sprite = new psychlua.backend.ModchartAnimateSprite(x, y);
		sprite.autoDeactivateOnFinish = false;
		Paths.loadAnimateAtlas(sprite, path);
		sprite.addByFrameLabel('static', 'static', 24, false);
		sprite.addByFrameLabel('getup', 'getup', 24, false);
		sprite.scrollFactor.set(scroll, scroll);
		sprite.playAnim('static', true);
		add(sprite);
		return sprite;
	}

	function finishIntro():Void
	{
		if (!introActive) return;
		introActive = false;
		introFinished = true;
		FlxTween.cancelTweensOf(camFollow);
		FlxTween.cancelTweensOf(PlayState.instance);
		if (introSprite != null) { remove(introSprite, true); introSprite.destroy(); introSprite = null; }
		for (name in ['truck', 'backTables', 'backStools', 'frontStool'])
		{
			var sprite:FlxSprite = getStageObject(name);
			if (sprite != null) sprite.visible = true;
		}
		var cover:FlxSprite = getStageObject('solidCover');
		if (cover != null) { FlxTween.cancelTweensOf(cover); cover.alpha = 0; }
		setAlpha('backTablesCutscene', 0);
		setAlpha('burgerCutscene', 0);
		setGirlsVisible([true, false, false, false, false]);
		if (introGf == null) introGf = makeGetUp('cutscene/gfGetUp', 655, -104, 0.95);
		if (introBf == null) introBf = makeGetUp('cutscene/bfGetUp', 1220, 531, 0.99);
		camFollow.setPosition(1070, 470);
		defaultCamZoom = 0.55;
		PlayState.instance.triggerEvent('Camera Follow Pos', '', '', 0);
		camHUD.visible = !ClientPrefs.data.hideHud;
		inCutscene = false;
		canPause = true;
		startCountdown();
	}

	override function startSong()
	{
		if (PlayState.SONG.stage == 'sserafim')
			for (strum in PlayState.instance.opponentStrums.members) if (strum != null) strum.visible = false;
	}

	function makeGirl(id:String, x:Float, y:Float):Character
	{
		var girl = new Character(x, y, id);
		var origin:Array<Float> = switch (id) {
			case 'sserafim-yunjin': [427.5, 785.9];
			case 'sserafim-chaewon': [534.7, 804.5];
			case 'sserafim-eunchae': [491.6, 673.1];
			default: [girl.width / 2, girl.height];
		};
		girl.x += girl.positionArray[0] - origin[0];
		girl.y += girl.positionArray[1] - origin[1];
		var scroll:Float = id == 'sserafim-eunchae' ? 0.97 : 0.95;
		girl.scrollFactor.set(scroll, scroll);
		add(girl);
		return girl;
	}

	function setGirlsVisible(visible:Array<Bool>):Void
	{
		if (visible == null) return;
		for (i in 0...Std.int(Math.min(5, visible.length)))
			if (girls[i] != null) girls[i].visible = visible[i];
	}

	function setAlpha(name:String, alpha:Float):Void
	{
		var sprite:FlxSprite = getStageObject(name);
		if (sprite != null) sprite.alpha = alpha;
	}

	override function beatHit()
	{
		for (data in stageObjects)
		{
			if (data.danceEvery == null || data.danceEvery <= 0 || curBeat % data.danceEvery != 0) continue;
			var sprite:FlxSprite = getStageObject(data.name);
			if (sprite == null || data.firstAnimation == null) continue;
			#if flxanimate
			if (Std.isOfType(sprite, psychlua.backend.ModchartAnimateSprite))
				cast(sprite, psychlua.backend.ModchartAnimateSprite).playAnim(data.firstAnimation, true);
			else
			#end
			if (sprite.animation != null)
			{
				var anim:String = data.firstAnimation;
				if (sprite.animation.exists('danceLeft') && sprite.animation.exists('danceRight'))
					anim = curBeat % 2 == 0 ? 'danceLeft' : 'danceRight';
				sprite.animation.play(anim, true);
			}
		}
		for (girl in girls) if (girl != null && girl != dad && girl != boyfriend && girl != gf) girl.dance();
		if (pulseEnabled && pulseColors.length > 0 && pulseDurations.length > 0 && pulseIntensities.length > 0)
		{
			var intensity = pulseIntensities[curBeat % pulseIntensities.length];
			var duration = pulseDurations[curBeat % pulseDurations.length];
			for (name in ['backLightColor', 'backLightWhite'])
			{
				var light:FlxSprite = getStageObject(name);
				if (light == null) continue;
				FlxTween.cancelTweensOf(light);
				light.color = name == 'backLightColor' ? CoolUtil.colorFromString(pulseColors[curBeat % pulseColors.length]) : FlxColor.WHITE;
				light.alpha = intensity * (name == 'backLightColor' ? 0.8 : 0.7);
				FlxTween.tween(light, {alpha: 0}, duration, {ease: FlxEase.cubeInOut});
			}
		}
	}

	override function goodNoteHit(note:Note)
	{
		if (girls.length == 0 || note.isSustainNote) return;
		var directions = ['LEFT', 'DOWN', 'UP', 'RIGHT'];
		for (i in 0...girls.length)
			if (singing[i] && girls[i] != null && girls[i] != boyfriend)
				girls[i].playAnim('sing' + directions[note.noteData % 4], true);
	}

	override function eventCalled(name:String, value1:String, value2:String, f1:Null<Float>, f2:Null<Float>, time:Float)
	{
		if (girls.length == 0 || (!name.startsWith('Funkin sserafim') && name != 'Funkin SetHealthIcon')) return;
		try
		{
			var data:Dynamic = haxe.Json.parse(value1);
			switch (name)
			{
				case 'Funkin sserafimShow': setGirlsVisible(cast data.visible);
				case 'Funkin sserafimSing':
					var values:Array<Bool> = cast data.singing;
					if (values != null) for (i in 0...Std.int(Math.min(singing.length, values.length))) singing[i] = values[i];
					#if flxanimate
					for (i in 0...girls.length) if (girls[i] != null) girls[i].lipSyncEnabled = singing[i];
					#end
				case 'Funkin SetHealthIcon':
					if (data.id != null)
					{
						if (data.char == 1) PlayState.instance.iconP2.changeIcon(data.id);
						else PlayState.instance.iconP1.changeIcon(data.id);
					}
				case 'Funkin sserafimBeautiful':
					if (gf != null) { gf.idleSuffix = data.beautiful == true ? '-beautiful' : ''; gf.recalculateDanceIdle(); }
				case 'Funkin sserafimEnd':
					setAlpha('solidCover', 1);
					camHUD.visible = false;
					var end1 = new FlxSprite().loadGraphic(Paths.image('end/end1'));
					var end2 = new FlxSprite().loadGraphic(Paths.image('end/end2'));
					end1.cameras = end2.cameras = [camOther];
					end1.screenCenter();
					end2.scale.set(0.67, 0.67);
					end2.updateHitbox();
					end2.setPosition(FlxG.width - 40 - end2.width, FlxG.height - 40 - end2.height);
					end2.visible = false;
					add(end1);
					add(end2);
					new FlxTimer().start(4, function(_) { end1.visible = false; end2.visible = true; });
					new FlxTimer().start(8, function(_) { end2.visible = false; });
				case 'Funkin sserafimPulseLights':
					pulseEnabled = data.enabled == true;
					if (data.colors != null) pulseColors = cast data.colors;
					if (data.durations != null) pulseDurations = cast data.durations;
					if (data.intensities != null) pulseIntensities = cast data.intensities;
				case 'Funkin sserafimCover': setAlpha('solidCover', data.visible == true ? 1 : 0);
				case 'Funkin sserafimFlash': camGame.flash(FlxColor.WHITE, data.duration != null ? data.duration : 1);
				case 'Funkin sserafimKick':
					var finalKick:Bool = Reflect.field(data, 'final') == true;
					girls[0].playAnim(finalKick ? 'kick2' : 'kick1', true);
					girls[0].specialAnim = true;
					if (finalKick)
					{
						if (introGf != null) introGf.visible = false;
						if (introBf != null) introBf.visible = false;
						if (gf != null) gf.visible = true;
					}
				case 'Funkin sserafimLights':
					for (key in ['truckLight1', 'truckLight2'])
					{
						var sprite:FlxSprite = getStageObject(key);
						if (sprite != null) { FlxTween.cancelTweensOf(sprite); sprite.alpha = data.amount; FlxTween.tween(sprite, {alpha: 0}, data.duration); }
					}
				case 'Funkin sserafimDark':
					var darkness:Float = data.amount != null ? data.amount : 0;
					var shade:Int = Std.int(255 * (1 - Math.max(0, Math.min(1, darkness))));
					for (girl in girls) if (girl != null) girl.color = FlxColor.fromRGB(shade, shade, shade);
			}
		}
		catch (e:Dynamic) trace('Invalid event $name: $e');
	}
}
#end