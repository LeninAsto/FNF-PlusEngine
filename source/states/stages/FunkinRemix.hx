package states.stages;

#if EXTRA_CONTENT

import objects.Character;
import objects.Note;
import backend.StageData;
import flixel.addons.display.FlxBackdrop;
import shaders.WiggleEffect;
import shaders.AdjustColorShader;

class FunkinRemix extends BaseStage
{
	var stageObjects:Array<Dynamic> = [];
	var girls:Array<Character> = [];
	var singing:Array<Bool> = [false, false, false, false, false, false];
	var lightningBeat:Int = 0;
	var pulseEnabled:Bool = false;
	var pulseColors:Array<String> = [];
	var pulseDurations:Array<Float> = [];
	var pulseIntensities:Array<Float> = [];
	var trainCooldown:Int = 0;
	var trainMoving:Bool = false;
	var carReady:Bool = true;
	var henchmenPole:FlxSprite;
	var henchmenLight:FlxSprite;
	var henchmenBusy:Bool = false;
	var lightBoyfriend:Character;
	var lightGirlfriend:Character;
	var lightOpponent:Character;
	var waves:Array<WiggleEffect> = [];
	var introActive:Bool = false;
	var introFinished:Bool = false;
	var introTimers:Array<FlxTimer> = [];
	var introSprite:psychlua.backend.ModchartAnimateSprite;
	var introBf:psychlua.backend.ModchartAnimateSprite;
	var introGf:psychlua.backend.ModchartAnimateSprite;
	var introSound:flixel.sound.FlxSound;
	var eggnogActive:Bool = false;
	var eggnogTimers:Array<FlxTimer> = [];
	var eggnogSounds:Array<flixel.sound.FlxSound> = [];

	override function create()
	{
		if (PlayState.SONG.stage == 'sserafim')
			setStartCallback(function() new FlxTimer().start(0.01, function(_) startIntro()));
		else if (PlayState.SONG.stage == 'mallXmasErect' && songName == 'eggnog')
			setEndCallback(startEggnogEnding);
	}

	function startEggnogEnding():Void
	{
		eggnogActive = true;
		inCutscene = true;
		canPause = false;
		var santa:FlxSprite = getStageObject('santa');
		if (santa != null) santa.visible = false;
		if (dad != null) dad.visible = false;
		var santaScene = new psychlua.backend.ModchartAnimateSprite(-1300, 100);
		var parentsScene = new psychlua.backend.ModchartAnimateSprite(-602, -3.5);
		for (entry in [{sprite: santaScene, path: 'christmas/santa_speaks_assets'}, {sprite: parentsScene, path: 'christmas/parents_shoot_assets'}])
		{
			entry.sprite.autoDeactivateOnFinish = false;
			Paths.loadAnimateAtlas(entry.sprite, entry.path);
			entry.sprite.anim.addBySymbol('scene', entry.sprite.anim.stageInstance.symbol.name, 24, false);
			entry.sprite.playAnim('scene', true);
			add(entry.sprite);
		}
		eggnogSounds.push(FlxG.sound.play(Paths.sound('santa_emotion')));
		FlxTween.tween(camFollow, {x: -100, y: 400}, 2.8, {ease: FlxEase.expoOut});
		FlxTween.tween(PlayState.instance, {defaultCamZoom: 0.73}, 2, {ease: FlxEase.quadInOut});
		eggnogTimers.push(new FlxTimer().start(11.375, function(_) { eggnogSounds.push(FlxG.sound.play(Paths.sound('santa_shot_n_falls'))); }));
		eggnogTimers.push(new FlxTimer().start(12.83, function(_) camGame.shake(0.005, 0.2)));
		eggnogTimers.push(new FlxTimer().start(16, function(_) finishEggnogEnding()));
	}

	function finishEggnogEnding():Void
	{
		if (!eggnogActive) return;
		eggnogActive = false;
		for (timer in eggnogTimers) timer.cancel();
		for (sound in eggnogSounds) if (sound != null) sound.stop();
		inCutscene = false;
		canPause = true;
		endSong();
	}

	override function createPost()
	{
		var data = StageData.getStageFile(PlayState.SONG.stage);
		if (data.objects != null) stageObjects = data.objects;
		if (ClientPrefs.data.shaders)
		{
			switch (PlayState.SONG.stage)
			{
				case 'mainStageErect':
					adjustCharacter(boyfriend, -23, 12, 0, 7);
					adjustCharacter(gf, -30, -9, 0, -4);
					adjustCharacter(dad, -33, -32, 0, -23);
				case 'phillyTrainErect':
					for (character in [boyfriend, dad, gf]) adjustCharacter(character, -5, -26, -16, 0);
				case 'limoRideErect':
					for (character in [boyfriend, dad, gf]) adjustCharacter(character, -30, -30, -20, 0);
				case 'mallXmasErect':
					for (character in [boyfriend, dad, gf]) adjustCharacter(character, 0, 5, 20, 0);
			}
		}
		if (PlayState.SONG.stage == 'schoolEvilErect' && ClientPrefs.data.shaders)
		{
			addWave('school', 2, 4, 0.017);
			addWave('evilstreet', 2, 4, 0.007);
			addWave('backspikes', 1.6, 1.6, 0.011);
			addWave('backspike', 2, 4, 0.01);
		}
		if (PlayState.SONG.stage == 'spookyMansionErect')
		{
			setAlpha('bgLight', 0);
			setAlpha('stairsLight', 0);
			lightBoyfriend = new Character(0, 0, 'bf', true);
			lightGirlfriend = new Character(0, 0, 'gf');
			lightOpponent = new Character(0, 0, 'spooky');
			lightBoyfriend.alpha = lightGirlfriend.alpha = lightOpponent.alpha = 0;
			boyfriendGroup.add(lightBoyfriend);
			gfGroup.add(lightGirlfriend);
			dadGroup.add(lightOpponent);
		}
		if (PlayState.SONG.stage == 'limoRideErect')
		{
			var car:FlxSprite = getStageObject('fastCar');
			if (car != null) { car.x = -12600; car.active = true; }
			if (!ClientPrefs.data.lowQuality)
			{
				henchmenPole = new FlxSprite(-500, 220).loadGraphic(Paths.image('gore/metalPole'));
				henchmenLight = new FlxSprite(-680, 140).loadGraphic(Paths.image('gore/coldHeartKiller'));
				henchmenPole.scrollFactor.set(0.4, 0.4);
				henchmenLight.scrollFactor.set(0.4, 0.4);
				henchmenPole.visible = henchmenLight.visible = false;
				addBehindGF(henchmenPole);
				addBehindGF(henchmenLight);
			}
			addMist('limo/erect/mistMid', -100, 1.1, 1700, 0xFFC6BFDE, 0.4, false);
			addMist('limo/erect/mistBack', -100, 1.2, 2100, 0xFF6A4DA1, 0.8, false);
			addMist('limo/erect/mistMid', -400, 0.2, 100, 0xFFE7A480, 0.7, true);
		}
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

	function adjustCharacter(character:Character, brightness:Float, hue:Float, saturation:Float, contrast:Float):Void
	{
		if (character == null) return;
		var effect = new AdjustColorShader();
		effect.brightness = brightness;
		effect.hue = hue;
		effect.saturation = saturation;
		effect.contrast = contrast;
		character.shader = effect;
	}

	function addWave(name:String, speed:Float, frequency:Float, amplitude:Float):Void
	{
		var sprite:FlxSprite = getStageObject(name);
		if (sprite == null) return;
		var wave = new WiggleEffect();
		wave.shader.pixelDreamy.value = [true];
		wave.waveSpeed = speed;
		wave.waveFrequency = frequency;
		wave.waveAmplitude = amplitude;
		sprite.shader = wave.shader;
		waves.push(wave);
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		for (wave in waves) wave.update(elapsed);
		if (introActive && PlayState.instance.videoCutscene == null && (FlxG.keys.justPressed.ENTER || FlxG.keys.justPressed.SPACE || FlxG.keys.justPressed.ESCAPE)) finishIntro();
		if (eggnogActive && (FlxG.keys.justPressed.ENTER || FlxG.keys.justPressed.SPACE || FlxG.keys.justPressed.ESCAPE)) finishEggnogEnding();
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
		setGirlsVisible([false, false, false, false, false]);
		if (gf != null) gf.visible = false;
		for (name in ['truck', 'truckDoor', 'backTables', 'backStools', 'frontStool'])
		{
			var sprite:FlxSprite = getStageObject(name);
			if (sprite != null) sprite.visible = false;
		}
		setAlpha('backTablesCutscene', 1);
		setAlpha('burgerCutscene', 1);
		introSprite = new psychlua.backend.ModchartAnimateSprite(-395, 10);
		introSprite.autoDeactivateOnFinish = false;
		Paths.loadAnimateAtlas(introSprite, 'cutscene/cutsceneMain');
		introSprite.scrollFactor.set(0.94, 0.94);
		var symbol = introSprite.anim.stageInstance.symbol.name;
		introSprite.anim.addBySymbol('intro', symbol, 24, false);
		introSprite.playAnim('intro', true);
		add(introSprite);
		PlayState.instance.triggerEvent('Camera Follow Pos', '660', '-200', 0);
		camFollow.setPosition(660, -200);
		defaultCamZoom = 0.5;
		FlxTween.tween(camFollow, {y: 300}, 3, {ease: FlxEase.circOut});
		FlxTween.tween(PlayState.instance, {defaultCamZoom: 0.7}, 3, {ease: FlxEase.circOut});
		introTimers.push(new FlxTimer().start(20 / 24, function(_) {
			introSound = FlxG.sound.play(Paths.sound('cutscene/startCutscene'));
		}));
		introTimers.push(new FlxTimer().start(563 / 24, function(_) {
			camGame.flash(FlxColor.WHITE, 1.25);
			setAlpha('solidCover', 1);
			introSprite.visible = false;
			setAlpha('backTablesCutscene', 0);
			setAlpha('burgerCutscene', 0);
		}));
		introTimers.push(new FlxTimer().start(650 / 24, function(_) {
			for (name in ['truck', 'backTables', 'backStools', 'frontStool'])
			{
				var sprite:FlxSprite = getStageObject(name);
				if (sprite != null) sprite.visible = true;
			}
			setGirlsVisible([true, false, false, false, false]);
			introGf = makeGetUp('cutscene/gfGetUp', 655, -104, 0.95);
			introBf = makeGetUp('cutscene/bfGetUp', 1220, 531, 0.99);
			var cover:FlxSprite = getStageObject('solidCover');
			if (cover != null) FlxTween.tween(cover, {alpha: 0}, 3);
			camFollow.setPosition(1070, 470);
			defaultCamZoom = 0.55;
		}));
		introTimers.push(new FlxTimer().start(710 / 24, function(_) {
			if (introGf != null) introGf.playAnim('getup', true);
			if (introBf != null) introBf.playAnim('getup', true);
		}));
		introTimers.push(new FlxTimer().start(730 / 24, function(_) finishIntro()));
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
		for (timer in introTimers) timer.cancel();
		introTimers = [];
		if (introSound != null) introSound.stop();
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

	function addMist(image:String, y:Float, scroll:Float, speed:Float, color:FlxColor, alpha:Float, behind:Bool):Void
	{
		var mist = new FlxBackdrop(Paths.image(image), X);
		mist.setPosition(-650, y);
		mist.scrollFactor.set(scroll, scroll);
		mist.velocity.x = speed;
		mist.color = color;
		mist.alpha = alpha;
		if (behind) addBehindGF(mist); else add(mist);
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
		if (lightBoyfriend != null)
		{
			for (pair in [{source: boyfriend, ghost: lightBoyfriend}, {source: dad, ghost: lightOpponent}, {source: gf, ghost: lightGirlfriend}])
				if (pair.source != null && pair.ghost != null && curBeat % pair.source.danceEveryNumBeats == 0
					&& !pair.source.stunned && !pair.source.getAnimationName().startsWith('sing')) pair.ghost.dance();
		}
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
		if (PlayState.SONG.stage == 'spookyMansionErect' && ((songName == 'spookeez' && curBeat == 4) || (curBeat > lightningBeat && FlxG.random.bool(10))))
		{
			lightningBeat = curBeat + FlxG.random.int(8, 24);
			if (boyfriend != null && boyfriend.hasAnimation('scared')) { boyfriend.playAnim('scared', true); boyfriend.specialAnim = true; }
			if (gf != null && gf.hasAnimation('scared')) { gf.playAnim('scared', true); gf.specialAnim = true; }
			if (dad != null && lightOpponent != null && lightOpponent.hasAnimation(dad.getAnimationName()))
				lightOpponent.playAnim(dad.getAnimationName(), true);
			for (light in [lightBoyfriend, lightGirlfriend, lightOpponent])
				if (light != null)
				{
					FlxTween.cancelTweensOf(light);
					light.alpha = 1;
					if (light.hasAnimation('scared')) light.playAnim('scared', true);
					FlxTween.tween(light, {alpha: 0}, 1.5);
				}
			for (name in ['bgLight', 'stairsLight'])
			{
				var sprite:FlxSprite = getStageObject(name);
				if (sprite != null) { sprite.alpha = 1; FlxTween.tween(sprite, {alpha: 0}, 1.5); }
			}
		}
		if (PlayState.SONG.stage == 'limoRideErect' && carReady && FlxG.random.bool(10))
		{
			var car:FlxSprite = getStageObject('fastCar');
			if (car != null)
			{
				carReady = false;
				car.y = FlxG.random.int(350, 380);
				car.velocity.x = FlxG.random.int(10000, 14000);
				new FlxTimer().start(2, function(_) { car.x = -12600; car.velocity.x = 0; carReady = true; });
			}
		}
		if (PlayState.SONG.stage == 'phillyTrainErect')
		{
			if (!trainMoving) trainCooldown++;
			if (curBeat % 4 == 0)
			{
				var lights:FlxSprite = getStageObject('lights');
				if (lights != null)
				{
					FlxTween.cancelTweensOf(lights);
					lights.color = FlxG.random.getObject([0xFFB66F43, 0xFF329A6D, 0xFF932C28, 0xFF2663AC, 0xFF502D64]);
					lights.alpha = 1;
					FlxTween.tween(lights, {alpha: 0}, Conductor.crochet * 4 / 1000);
				}
			}
			if (curBeat % 8 == 4 && trainCooldown > 8 && !trainMoving && FlxG.random.bool(30))
			{
				var train:FlxSprite = getStageObject('train');
				if (train != null)
				{
					trainMoving = true;
					train.active = true;
					var startX:Float = train.x;
					new FlxTimer().start(4.7, function(_) {
						if (gf != null && gf.hasAnimation('hairBlow')) { gf.playAnim('hairBlow', true); gf.specialAnim = true; }
						train.velocity.x = -9600;
						new FlxTimer().start(2, function(_) {
							train.velocity.x = 0; train.x = startX; trainMoving = false; trainCooldown = FlxG.random.int(-4, 0);
							if (gf != null && gf.hasAnimation('hairFall')) { gf.playAnim('hairFall', true); gf.specialAnim = true; }
						});
					});
				}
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
		if (lightBoyfriend != null && !note.noAnimation)
			lightBoyfriend.playAnim('sing' + ['LEFT', 'DOWN', 'UP', 'RIGHT'][note.noteData % 4], true);
		if (girls.length == 0 || note.isSustainNote) return;
		var directions = ['LEFT', 'DOWN', 'UP', 'RIGHT'];
		for (i in 0...girls.length)
			if (singing[i] && girls[i] != null && girls[i] != boyfriend)
				girls[i].playAnim('sing' + directions[note.noteData % 4], true);
	}

	override function opponentNoteHit(note:Note)
	{
		if (lightOpponent != null && !note.noAnimation)
			lightOpponent.playAnim('sing' + ['LEFT', 'DOWN', 'UP', 'RIGHT'][note.noteData % 4], true);
		if (note.noteType == 'ugh' && dad != null && dad.hasAnimation('ugh')) dad.playAnim('ugh', true);
	}

	override function noteMiss(note:Note)
	{
		if (lightBoyfriend != null && !note.noAnimation)
			lightBoyfriend.playAnim('sing' + ['LEFT', 'DOWN', 'UP', 'RIGHT'][note.noteData % 4] + 'miss', true);
	}

	override function eventCalled(name:String, value1:String, value2:String, f1:Null<Float>, f2:Null<Float>, time:Float)
	{
		if (name == 'Kill Henchmen' && PlayState.SONG.stage == 'limoRideErect')
		{
			killHenchmen();
			return;
		}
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

	function killHenchmen():Void
	{
		if (henchmenBusy || henchmenPole == null || henchmenLight == null) return;
		henchmenBusy = true;
		henchmenPole.setPosition(-400, 220);
		henchmenLight.setPosition(-580, 140);
		henchmenPole.visible = henchmenLight.visible = true;
		FlxTween.tween(henchmenPole, {x: 2200}, 0.52);
		FlxTween.tween(henchmenLight, {x: 2020}, 0.52);
		for (i in 0...5)
		{
			var dancer:FlxSprite = getStageObject('limoDancer' + (i + 1));
			if (dancer == null) continue;
			var delay:Float = Math.max(0, (dancer.x + 400) / 5000);
			new FlxTimer().start(delay, function(_) {
				dancer.visible = false;
				if (i == 0) FlxG.sound.play(Paths.sound('dancerdeath'), 0.5);
			});
		}
		new FlxTimer().start(1.6, function(_) {
			henchmenPole.visible = henchmenLight.visible = false;
			for (i in 0...5) { var dancer:FlxSprite = getStageObject('limoDancer' + (i + 1)); if (dancer != null) dancer.visible = true; }
			henchmenBusy = false;
		});
	}
}
#end
