package options;

import objects.Character;
import objects.Bar;
import objects.KeyViewer;
import objects.CheckboxThingie;
import backend.TapOffsetCalibration;
import flixel.addons.display.shapes.FlxShapeCircle;
import states.stages.StageWeek1 as BackgroundStage;

class NoteOffsetState extends MusicBeatState
{
	var stageDirectory:String = 'week1';
	var boyfriend:Character;
	var gf:Character;

	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camOther:FlxCamera;

	var coolText:FlxText;
	var rating:FlxSprite;
	var comboSpr:FlxSprite;
	var comboNums:FlxSpriteGroup;
	var ratingSourceHeight:Float = 0;
	var comboSourceHeight:Float = 0;
	var hitMsText:FlxText;
	var dumbTexts:FlxTypedGroup<FlxText>;
	var keyViewer:KeyViewer;

	var barPercent:Float = 0;
	var delayMin:Int = -500;
	var delayMax:Int = 500;
	var timeBar:Bar;
	var timeTxt:FlxText;
	var calibrationText:FlxText;
	var tapCalibration:TapOffsetCalibration = new TapOffsetCalibration();
	var cameraZoomLines:Array<FlxText> = [];
	var cameraZoomHelp:FlxText;
	var cameraOtherPreview:FlxText;
	var cameraOtherCheckbox:CheckboxThingie;
	var cameraZoomSelection:Int = 0;

	var changeModeText:FlxText;

	var controllerPointer:FlxSprite;
	var _lastControllerMode:Bool = false;
	var previousBpm:Float;
	var previousBpmChanges:Array<backend.Conductor.BPMChangeEvent>;
	var timingSaved:Bool = false;

	override public function create()
	{
		#if DISCORD_ALLOWED
		DiscordClient.changePresence(Language.getPhrase('options.menus.offset.presence', 'Delay/Combo Offset Menu'), null);
		#end

		// Cameras
		camGame = initPsychCamera();

		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.add(camHUD, false);

		camOther = new FlxCamera();
		camOther.bgColor.alpha = 0;
		FlxG.cameras.add(camOther, false);

		FlxG.camera.scroll.set(120, 130);

		persistentUpdate = true;
		FlxG.sound.pause();

		// Stage
		Paths.setCurrentLevel(stageDirectory);
		new BackgroundStage();

		// Characters
		gf = new Character(400, 130, 'gf');
		gf.x += gf.positionArray[0];
		gf.y += gf.positionArray[1];
		gf.scrollFactor.set(0.95, 0.95);
		boyfriend = new Character(770, 100, 'bf', true);
		boyfriend.x += boyfriend.positionArray[0];
		boyfriend.y += boyfriend.positionArray[1];
		add(gf);
		add(boyfriend);

		// Combo stuff
		coolText = new FlxText(0, 0, 0, '', 32);
		coolText.screenCenter();
		coolText.x = FlxG.width * 0.35;

		var previewPixel = OptionsState.onPlayState && PlayState.isPixelStage;
		var previewUI = OptionsState.onPlayState;
		var ratingScale = previewPixel ? PlayState.daPixelZoom * 0.85 : 0.7;
		var numberScale = previewPixel ? PlayState.daPixelZoom : 0.5;
		rating = new FlxSprite().loadGraphic(Paths.image(previewUI ? Paths.getUIPath('peak') : 'peak'));
		ratingSourceHeight = rating.height;
		rating.cameras = [camHUD];
		rating.antialiasing = previewPixel ? false : ClientPrefs.data.antialiasing;
		rating.setGraphicSize(Std.int(rating.width * ratingScale));
		rating.updateHitbox();

		add(rating);
		comboSpr = new FlxSprite().loadGraphic(Paths.image(previewUI ? Paths.getUIPath('combo') : 'combo'));
		comboSourceHeight = comboSpr.height;
		comboSpr.cameras = [camHUD];
		comboSpr.antialiasing = previewPixel ? false : ClientPrefs.data.antialiasing;
		comboSpr.setGraphicSize(Std.int(comboSpr.width * ratingScale * PlayState.COMBO_LABEL_SCALE));
		comboSpr.updateHitbox();
		add(comboSpr);

		comboNums = new FlxSpriteGroup();
		comboNums.cameras = [camHUD];
		add(comboNums);

		hitMsText = new FlxText(0, 0, 96, "23ms", 18);
		hitMsText.setFormat(Paths.font("vcr.ttf"), 18, 0xFF66D9FF, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		hitMsText.borderSize = 1.25;
		hitMsText.cameras = [camHUD];
		add(hitMsText);

		var seperatedScore:Array<Int> = [];
		for (i in 0...3)
		{
			seperatedScore.push(FlxG.random.int(0, 9));
		}

		var daLoop:Int = 0;
		for (i in seperatedScore)
		{
			var numAsset = 'num' + i;
			var numScore:FlxSprite = new FlxSprite(43 * daLoop).loadGraphic(Paths.image(previewUI ? Paths.getUIPath(numAsset) : numAsset));
			numScore.y = -numScore.height * 0.5;
			numScore.cameras = [camHUD];
			numScore.antialiasing = previewPixel ? false : ClientPrefs.data.antialiasing;
			numScore.setGraphicSize(Std.int(numScore.width * numberScale));
			numScore.updateHitbox();
			comboNums.add(numScore);
			daLoop++;
		}

		dumbTexts = new FlxTypedGroup<FlxText>();
		dumbTexts.cameras = [camHUD];
		add(dumbTexts);
		createTexts();

		// KeyViewer stuff
		keyViewer = new KeyViewer(PlayState.STRUM_X_MIDDLESCROLL, FlxG.height - 150);
		keyViewer.cameras = [camHUD];
		keyViewer.visible = false;
		add(keyViewer);

		repositionCombo();

		// Note delay stuff
		timeTxt = new FlxText(0, 600, FlxG.width, "", 32);
		timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeTxt.scrollFactor.set();
		timeTxt.borderSize = 2;
		timeTxt.visible = false;
		timeTxt.cameras = [camHUD];

		barPercent = ClientPrefs.data.noteOffset;
		updateNoteDelay();

		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 3), 'healthBar', function() return barPercent, delayMin, delayMax);
		timeBar.scrollFactor.set();
		timeBar.screenCenter(X);
		timeBar.visible = false;
		timeBar.cameras = [camHUD];
		timeBar.leftBar.color = FlxColor.LIME;

		add(timeBar);
		add(timeTxt);

		calibrationText = new FlxText(20, 510, FlxG.width - 40, '', 22);
		calibrationText.setFormat(Paths.font('vcr.ttf'), 22, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		calibrationText.scrollFactor.set();
		calibrationText.cameras = [camHUD];
		add(calibrationText);
		updateCalibrationText();

		for (i in 0...4)
		{
			var line = new FlxText(420, 190 + i * 55, 700, '', 28);
			line.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			line.cameras = [camHUD];
			line.scrollFactor.set();
			line.visible = false;
			cameraZoomLines.push(line);
			add(line);
		}
		cameraOtherCheckbox = new CheckboxThingie(355, 350, ClientPrefs.data.cameraOtherBumps);
		cameraOtherCheckbox.setGraphicSize(Std.int(cameraOtherCheckbox.width * 0.55));
		cameraOtherCheckbox.updateHitbox();
		cameraOtherCheckbox.useScaledAnimationOffsets();
		cameraOtherCheckbox.cameras = [camHUD];
		cameraOtherCheckbox.visible = false;
		add(cameraOtherCheckbox);
		cameraZoomHelp = new FlxText(40, 470, FlxG.width - 80, '', 22);
		cameraZoomHelp.setFormat(Paths.font('vcr.ttf'), 22, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		cameraZoomHelp.cameras = [camHUD];
		cameraZoomHelp.visible = false;
		add(cameraZoomHelp);
		cameraOtherPreview = new FlxText(0, 535, FlxG.width, 'camOther preview', 24);
		cameraOtherPreview.setFormat(Paths.font('vcr.ttf'), 24, FlxColor.CYAN, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		cameraOtherPreview.cameras = [camOther];
		cameraOtherPreview.visible = false;
		add(cameraOtherPreview);
		refreshCameraSettings();
		applyCameraPreview();

		///////////////////////

		var blackBox:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, 40, FlxColor.BLACK);
		blackBox.scrollFactor.set();
		blackBox.alpha = 0.6;
		blackBox.cameras = [camHUD];
		add(blackBox);

		changeModeText = new FlxText(0, 4, FlxG.width, "", 32);
		changeModeText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		changeModeText.scrollFactor.set();
		changeModeText.cameras = [camHUD];
		add(changeModeText);

		controllerPointer = new FlxShapeCircle(0, 0, 20, {thickness: 0}, FlxColor.WHITE);
		controllerPointer.offset.set(20, 20);
		controllerPointer.screenCenter();
		controllerPointer.alpha = 0.6;
		controllerPointer.cameras = [camHUD];
		add(controllerPointer);

		updateMode();
		_lastControllerMode = true;

		previousBpm = Conductor.bpm;
		previousBpmChanges = Conductor.bpmChangeMap;
		timingSaved = true;
		Conductor.bpmChangeMap = [];
		Conductor.bpm = 128.0;
		Conductor.songPosition = 0;
		FlxG.sound.playMusic(Paths.music('offsetSong'), 1, true);

		super.create();
	}

	var currentMode:Int = 0; // Calibration, combo, KeyViewer, hit ms, cameras.
	var holdingObjectType:Null<Int> = null; // 0 = rating, 1 = numbers, 2 = keyViewer, 3 = hit ms, 4 = combo label
	#if mobile
	var dragTouch:flixel.input.touch.FlxTouch;
	#end

	var startMousePos:FlxPoint = new FlxPoint();
	var startComboOffset:FlxPoint = new FlxPoint();

	override public function update(elapsed:Float)
	{
		if (FlxG.sound.music != null)
			Conductor.songPosition = FlxG.sound.music.time;
		super.update(elapsed);

		var addNum:Int = 1;
		if (FlxG.keys.pressed.SHIFT || FlxG.gamepads.anyPressed(LEFT_SHOULDER))
		{
			if (currentMode == 0) // Note Delay mode
				addNum = 3;
			else // Combo/KeyViewer modes
				addNum = 10;
		}

		if (FlxG.gamepads.anyJustPressed(ANY))
			controls.controllerMode = true;
		else if (FlxG.mouse.justPressed)
			controls.controllerMode = false;

		if (controls.controllerMode != _lastControllerMode)
		{
			FlxG.mouse.visible = !controls.controllerMode;
			controllerPointer.visible = controls.controllerMode;

			// changed to controller mid state
			if (controls.controllerMode)
			{
				var mousePos = backend.PointerCompat.legacyScreenPosition(FlxG.mouse, camHUD);
				controllerPointer.x = mousePos.x;
				controllerPointer.y = mousePos.y;
			}
			updateMode();
			_lastControllerMode = controls.controllerMode;
		}

		if (currentMode == 1 || currentMode == 2 || currentMode == 3) // Combo Offset, KeyViewer Offset or Hit MS Offset
		{
			if (FlxG.keys.justPressed.ANY || FlxG.gamepads.anyJustPressed(ANY))
			{
				var controlArray:Array<Bool> = null;
				if (!controls.controllerMode)
				{
					controlArray = [
						FlxG.keys.justPressed.LEFT,
						FlxG.keys.justPressed.RIGHT,
						FlxG.keys.justPressed.UP,
						FlxG.keys.justPressed.DOWN,

						FlxG.keys.justPressed.A,
						FlxG.keys.justPressed.D,
						FlxG.keys.justPressed.W,
						FlxG.keys.justPressed.S
					];
				}
				else
				{
					controlArray = [
						FlxG.gamepads.anyJustPressed(DPAD_LEFT),
						FlxG.gamepads.anyJustPressed(DPAD_RIGHT),
						FlxG.gamepads.anyJustPressed(DPAD_UP),
						FlxG.gamepads.anyJustPressed(DPAD_DOWN),

						FlxG.gamepads.anyJustPressed(RIGHT_STICK_DIGITAL_LEFT),
						FlxG.gamepads.anyJustPressed(RIGHT_STICK_DIGITAL_RIGHT),
						FlxG.gamepads.anyJustPressed(RIGHT_STICK_DIGITAL_UP),
						FlxG.gamepads.anyJustPressed(RIGHT_STICK_DIGITAL_DOWN)
					];
				}

				if (controlArray.contains(true))
				{
					for (i in 0...controlArray.length)
					{
						if (controlArray[i])
						{
							switch (i)
							{
								case 0:
									if (currentMode == 1) // Combo mode
										ClientPrefs.data.comboOffset[0] -= addNum;
									else if (currentMode == 3)
										ClientPrefs.data.hitMsOffset[0] -= addNum;
									else // KeyViewer mode
										ClientPrefs.data.keyViewerOffset[0] -= addNum;
								case 1:
									if (currentMode == 1) // Combo mode
										ClientPrefs.data.comboOffset[0] += addNum;
									else if (currentMode == 3)
										ClientPrefs.data.hitMsOffset[0] += addNum;
									else // KeyViewer mode
										ClientPrefs.data.keyViewerOffset[0] += addNum;
								case 2:
									if (currentMode == 1) // Combo mode
										ClientPrefs.data.comboOffset[1] += addNum;
									else if (currentMode == 3)
										ClientPrefs.data.hitMsOffset[1] += addNum;
									else // KeyViewer mode
										ClientPrefs.data.keyViewerOffset[1] -= addNum;
								case 3:
									if (currentMode == 1) // Combo mode
										ClientPrefs.data.comboOffset[1] -= addNum;
									else if (currentMode == 3)
										ClientPrefs.data.hitMsOffset[1] -= addNum;
									else // KeyViewer mode
										ClientPrefs.data.keyViewerOffset[1] += addNum;
								case 4:
									if (currentMode == 1) // Combo mode
										ClientPrefs.data.comboOffset[2] -= addNum;
								case 5:
									if (currentMode == 1) // Combo mode
										ClientPrefs.data.comboOffset[2] += addNum;
								case 6:
									if (currentMode == 1) // Combo mode
										ClientPrefs.data.comboOffset[3] += addNum;
								case 7:
									if (currentMode == 1) // Combo mode
										ClientPrefs.data.comboOffset[3] -= addNum;
							}
						}
					}
					if (currentMode == 1)
						repositionCombo();
					else if (currentMode == 2)
						repositionKeyViewer();
					else if (currentMode == 3)
						repositionHitMs();
				}
			}

			// controller things
			var analogX:Float = 0;
			var analogY:Float = 0;
			var analogMoved:Bool = false;
			var gamepadPressed:Bool = false;
			var gamepadReleased:Bool = false;
			if (controls.controllerMode)
			{
				for (gamepad in FlxG.gamepads.getActiveGamepads())
				{
					analogX = gamepad.getXAxis(LEFT_ANALOG_STICK);
					analogY = gamepad.getYAxis(LEFT_ANALOG_STICK);
					analogMoved = (analogX != 0 || analogY != 0);
					if (analogMoved)
						break;
				}
				controllerPointer.x = Math.max(0, Math.min(FlxG.width, controllerPointer.x + analogX * 1000 * elapsed));
				controllerPointer.y = Math.max(0, Math.min(FlxG.height, controllerPointer.y + analogY * 1000 * elapsed));
				gamepadPressed = !FlxG.gamepads.anyJustPressed(START) && controls.ACCEPT;
				gamepadReleased = !FlxG.gamepads.anyJustReleased(START) && controls.justReleased('accept');
			}
			//

			var pointerPressed = FlxG.mouse.justPressed || gamepadPressed;
			var pointerReleased = FlxG.mouse.justReleased || gamepadReleased;
			var pointerMoved = FlxG.mouse.justMoved || analogMoved;
			#if mobile
			pointerPressed = gamepadPressed;
			pointerReleased = gamepadReleased;
			pointerMoved = analogMoved;
			if (dragTouch == null && FlxG.touches != null)
				for (touch in FlxG.touches.list)
				{
					if (touch == null || !touch.justPressed) continue;
					var overPad = false;
					if (touchPad != null)
						for (button in touchPad.members)
							if (button != null && button.visible && touch.overlaps(button, touchPadCam)) { overPad = true; break; }
					if (!overPad) { dragTouch = touch; pointerPressed = true; break; }
				}
			if (dragTouch != null)
			{
				pointerReleased = pointerReleased || dragTouch.justReleased;
				pointerMoved = pointerMoved || dragTouch.pressed;
			}
			#end
			if (pointerPressed)
			{
				holdingObjectType = null;
				#if mobile
				if (dragTouch != null)
					backend.PointerCompat.legacyScreenPosition(dragTouch, camHUD, startMousePos);
				else
				#end
				if (!controls.controllerMode)
					backend.PointerCompat.legacyScreenPosition(FlxG.mouse, camHUD, startMousePos);
				else
					controllerPointer.getScreenPosition(startMousePos, camHUD);
				var overComboNumbers = false;
				if (currentMode == 1)
					for (number in comboNums.members)
						if (number != null && startMousePos.x >= number.x && startMousePos.x <= number.x + number.width
							&& startMousePos.y >= number.y && startMousePos.y <= number.y + number.height)
						{
							overComboNumbers = true;
							break;
						}

				if (currentMode == 3
					&& startMousePos.x - hitMsText.x >= 0
					&& startMousePos.x - hitMsText.x <= hitMsText.width
					&& startMousePos.y - hitMsText.y >= 0
					&& startMousePos.y - hitMsText.y <= hitMsText.height)
				{
					holdingObjectType = 3;
					startComboOffset.x = ClientPrefs.data.hitMsOffset[0];
					startComboOffset.y = ClientPrefs.data.hitMsOffset[1];
				}
				// Check KeyViewer first (mode 2)
				else if (currentMode == 2
					&& startMousePos.x - keyViewer.x >= 0
					&& startMousePos.x - keyViewer.x <= keyViewer.width
					&& startMousePos.y - keyViewer.y >= 0
					&& startMousePos.y - keyViewer.y <= keyViewer.height)
				{
					holdingObjectType = 2;
					startComboOffset.x = ClientPrefs.data.keyViewerOffset[0];
					startComboOffset.y = ClientPrefs.data.keyViewerOffset[1];
				}
				else if (currentMode == 1
					&& startMousePos.x >= comboSpr.x && startMousePos.x <= comboSpr.x + comboSpr.width
					&& startMousePos.y >= comboSpr.y && startMousePos.y <= comboSpr.y + comboSpr.height)
				{
					holdingObjectType = 4;
					startComboOffset.x = ClientPrefs.data.comboLabelOffset[0];
					startComboOffset.y = ClientPrefs.data.comboLabelOffset[1];
				}
				// Check combo nums (mode 1)
				else if (currentMode == 1 && overComboNumbers)
				{
					holdingObjectType = 1;
					startComboOffset.x = ClientPrefs.data.comboOffset[2];
					startComboOffset.y = ClientPrefs.data.comboOffset[3];
				}
				// Check rating (mode 1)
				else if (currentMode == 1
					&& startMousePos.x - rating.x >= 0
					&& startMousePos.x - rating.x <= rating.width
					&& startMousePos.y - rating.y >= 0
					&& startMousePos.y - rating.y <= rating.height)
				{
					holdingObjectType = 0;
					startComboOffset.x = ClientPrefs.data.comboOffset[0];
					startComboOffset.y = ClientPrefs.data.comboOffset[1];
				}
			}
			if (pointerReleased)
			{
				if (holdingObjectType == 3)
					ClientPrefs.saveSettings();
				holdingObjectType = null;
				#if mobile
				dragTouch = null;
				#end
			}

			if (holdingObjectType != null)
			{
				if (pointerMoved)
				{
					var mousePos:FlxPoint = null;
					#if mobile
					if (dragTouch != null)
						mousePos = backend.PointerCompat.legacyScreenPosition(dragTouch, camHUD);
					else
					#end
					if (!controls.controllerMode)
						mousePos = backend.PointerCompat.legacyScreenPosition(FlxG.mouse, camHUD);
					else
						mousePos = controllerPointer.getScreenPosition(camHUD);

					if (holdingObjectType == 2) // KeyViewer
					{
						ClientPrefs.data.keyViewerOffset[0] = Math.round((mousePos.x - startMousePos.x) + startComboOffset.x);
						ClientPrefs.data.keyViewerOffset[1] = Math.round((mousePos.y - startMousePos.y) + startComboOffset.y);
						repositionKeyViewer();
					}
					else if (holdingObjectType == 3)
					{
						ClientPrefs.data.hitMsOffset[0] = Math.round((mousePos.x - startMousePos.x) + startComboOffset.x);
						ClientPrefs.data.hitMsOffset[1] = -Math.round((mousePos.y - startMousePos.y) - startComboOffset.y);
						repositionHitMs();
					}
					else if (holdingObjectType == 4)
					{
						ClientPrefs.data.comboLabelOffset[0] = Math.round((mousePos.x - startMousePos.x) + startComboOffset.x);
						ClientPrefs.data.comboLabelOffset[1] = -Math.round((mousePos.y - startMousePos.y) - startComboOffset.y);
						repositionCombo();
					}
					else // rating or combo numbers
					{
						var addNum:Int = holdingObjectType == 1 ? 2 : 0;
						ClientPrefs.data.comboOffset[addNum + 0] = Math.round((mousePos.x - startMousePos.x) + startComboOffset.x);
						ClientPrefs.data.comboOffset[addNum + 1] = -Math.round((mousePos.y - startMousePos.y) - startComboOffset.y);
						repositionCombo();
					}
				}
			}

			if (controls.RESET || (touchPad != null && touchPad.buttonC.justPressed))
			{
				if (currentMode == 1) // Combo mode
				{
					for (i in 0...ClientPrefs.data.comboOffset.length)
					{
						ClientPrefs.data.comboOffset[i] = 0;
					}
					ClientPrefs.data.comboLabelOffset = [0, 0];
					repositionCombo();
				}
				else if (currentMode == 2) // KeyViewer mode
				{
					ClientPrefs.data.keyViewerOffset[0] = 0;
					ClientPrefs.data.keyViewerOffset[1] = 0;
					repositionKeyViewer();
				}
				else if (currentMode == 3)
				{
					ClientPrefs.data.hitMsOffset[0] = 0;
					ClientPrefs.data.hitMsOffset[1] = 0;
					repositionHitMs();
					ClientPrefs.saveSettings();
				}
			}
		}
		else if (currentMode == 4)
		{
			updateCameraControls();
		}
		else
		{
			if (controls.RESET)
			{
				tapCalibration.reset();
				barPercent = 0;
				updateNoteDelay();
				updateCalibrationText();
			}
			else if (calibrationTapPressed())
			{
				final result = FlxG.sound.music == null ? null : tapCalibration.tap(FlxG.sound.music.time, Conductor.crochet);
				if (result != null)
				{
					barPercent = Math.max(delayMin, Math.min(result, delayMax));
					updateNoteDelay();
					ClientPrefs.saveSettings();
				}
				updateCalibrationText();
			}
		}

		if (((currentMode == 0 || currentMode == 4) ? FlxG.keys.justPressed.ENTER : (!controls.controllerMode && controls.ACCEPT))
			|| (controls.controllerMode && FlxG.gamepads.anyJustPressed(START))
			|| (touchPad != null && ((currentMode == 0 || currentMode == 4) ? touchPad.buttonC.justPressed : touchPad.buttonA.justPressed)))
		{
			currentMode = (currentMode + 1) % 5;
			updateMode();
		}

		if (controls.BACK || (touchPad != null && touchPad.buttonB.justPressed))
		{
			ClientPrefs.saveSettings();
			if (zoomTween != null)
				zoomTween.cancel();
			if (hudZoomTween != null) hudZoomTween.cancel();
			if (otherZoomTween != null) otherZoomTween.cancel();

			persistentUpdate = false;
			MusicBeatState.switchState(OptionsState.createSelected());
			if (OptionsState.onPlayState)
			{
				if (ClientPrefs.data.pauseMusic != 'None')
					FlxG.sound.playMusic(Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic)));
				else
					FlxG.sound.music.volume = 0;
			}
			else
				FlxG.sound.playMusic(Paths.music('freakyMenu'));
			FlxG.mouse.visible = false;
		}

	}

	var zoomTween:FlxTween;
	var hudZoomTween:FlxTween;
	var otherZoomTween:FlxTween;
	var lastBeatHit:Int = -1;

	override public function beatHit()
	{
		super.beatHit();
		if (lastBeatHit == curBeat)
		{
			return;
		}

		if (curBeat % 2 == 0)
		{
			boyfriend.dance();
			gf.dance();
		}

		if (curBeat % 4 == 2)
		{
			FlxG.camera.zoom = ClientPrefs.data.cameraGameZoom + 0.15;

			if (zoomTween != null)
				zoomTween.cancel();
			zoomTween = FlxTween.tween(FlxG.camera, {zoom: ClientPrefs.data.cameraGameZoom}, 1, {
				ease: FlxEase.circOut,
				onComplete: function(twn:FlxTween)
				{
					zoomTween = null;
				}
			});
			if (hudZoomTween != null) hudZoomTween.cancel();
			camHUD.zoom = ClientPrefs.data.cameraHudZoom + 0.03;
			hudZoomTween = FlxTween.tween(camHUD, {zoom: ClientPrefs.data.cameraHudZoom}, 1, {ease: FlxEase.circOut});
			if (ClientPrefs.data.cameraOtherBumps)
			{
				if (otherZoomTween != null) otherZoomTween.cancel();
				camOther.zoom = ClientPrefs.data.cameraOtherZoom + 0.03;
				otherZoomTween = FlxTween.tween(camOther, {zoom: ClientPrefs.data.cameraOtherZoom}, 1, {ease: FlxEase.circOut});
			}

		}

		lastBeatHit = curBeat;
	}

	function repositionCombo()
	{
		rating.screenCenter();
		rating.x = coolText.x - 40 + ClientPrefs.data.comboOffset[0];
		rating.y = (FlxG.height - ratingSourceHeight) * 0.5 - 60 - ClientPrefs.data.comboOffset[1];

		comboNums.screenCenter();
		comboNums.x = coolText.x - 90 + ClientPrefs.data.comboOffset[2];
		comboNums.y = FlxG.height * 0.5 + 80 - ClientPrefs.data.comboOffset[3];
		comboSpr.screenCenter();
		comboSpr.x = coolText.x - 40 + 43 * Math.max(0, comboNums.length - 1) + ClientPrefs.data.comboLabelOffset[0];
		comboSpr.y = (FlxG.height - comboSourceHeight) * 0.5 + 60 - ClientPrefs.data.comboLabelOffset[1];
		repositionHitMs();
		reloadTexts();
	}

	function createTexts()
	{
		for (i in 0...6)
		{
			var text:FlxText = new FlxText(10, 48 + (i * 30), 0, '', 24);
			text.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			text.scrollFactor.set();
			text.borderSize = 2;
			dumbTexts.add(text);
			text.cameras = [camHUD];

			if (i > 1)
			{
				text.y += 24;
			}
		}
	}

	function reloadTexts()
	{
		for (i in 0...dumbTexts.length)
		{
			dumbTexts.members[i].visible = currentMode == 1 || i < 4;
			if (currentMode == 1) // Combo mode
			{
				switch (i)
				{
					case 0:
						dumbTexts.members[i].text = offsetPhrase('combo.rating_offset', 'combo_rating_offset', 'Rating Offset:');
					case 1:
						dumbTexts.members[i].text = '[' + ClientPrefs.data.comboOffset[0] + ', ' + ClientPrefs.data.comboOffset[1] + ']';
					case 2:
						dumbTexts.members[i].text = offsetPhrase('combo.numbers_offset', 'combo_numbers_offset', 'Numbers Offset:');
					case 3:
						dumbTexts.members[i].text = '[' + ClientPrefs.data.comboOffset[2] + ', ' + ClientPrefs.data.comboOffset[3] + ']';
					case 4:
						dumbTexts.members[i].text = offsetPhrase('combo.label_offset', 'combo_label_offset', 'Combo Label Offset:');
					case 5:
						dumbTexts.members[i].text = '[' + ClientPrefs.data.comboLabelOffset[0] + ', ' + ClientPrefs.data.comboLabelOffset[1] + ']';
				}
			}
			else if (currentMode == 2) // KeyViewer mode
			{
				switch (i)
				{
					case 0:
						dumbTexts.members[i].text = offsetPhrase('keyviewer.position_offset', 'keyviewer_position_offset', 'KeyViewer Position:');
					case 1:
						dumbTexts.members[i].text = '[' + ClientPrefs.data.keyViewerOffset[0] + ', ' + ClientPrefs.data.keyViewerOffset[1] + ']';
					case 2:
						dumbTexts.members[i].text = offsetPhrase('keyviewer.color', 'keyviewer_color_setting', 'KeyViewer Color:');
					case 3:
						dumbTexts.members[i].text = ClientPrefs.data.keyViewerColor;
				}
			}
			else if (currentMode == 3)
			{
				switch (i)
				{
					case 0:
						dumbTexts.members[i].text = offsetPhrase('modes.hit_ms', 'hit_ms_offset', 'Hit MS Offset:');
					case 1:
						dumbTexts.members[i].text = '[' + ClientPrefs.data.hitMsOffset[0] + ', ' + ClientPrefs.data.hitMsOffset[1] + ']';
					case 2:
						dumbTexts.members[i].text = offsetPhrase('hit_ms.preview', 'hit_ms_preview', 'Preview:');
					case 3:
						dumbTexts.members[i].text = hitMsText != null ? hitMsText.text : '';
				}
			}
		}
	}

	function updateNoteDelay()
	{
		ClientPrefs.data.noteOffset = Math.round(barPercent);
		timeTxt.text = offsetPhrase('current_offset', 'delay_current_offset', 'Current offset: {1} ms', [Math.floor(barPercent)]);
	}

	function calibrationTapPressed():Bool
	{
		if (controls.BACK || FlxG.keys.justPressed.ENTER || FlxG.gamepads.anyJustPressed(START)
			|| (touchPad != null && (touchPad.buttonB.justPressed || touchPad.buttonC.justPressed))) return false;
		if (FlxG.keys.justPressed.ANY || FlxG.mouse.justPressed || FlxG.gamepads.anyJustPressed(ANY)
			|| (touchPad != null && touchPad.buttonA.justPressed)) return true;
		#if mobile
		if (FlxG.touches != null)
			for (touch in FlxG.touches.list)
				if (touch != null && touch.justPressed)
				{
					var overPad = false;
					if (touchPad != null)
						for (button in touchPad.members)
							if (button != null && button.visible && touch.overlaps(button, touchPadCam)) { overPad = true; break; }
					if (!overPad) return true;
				}
		#end
		return false;
	}

	function updateCalibrationText():Void
	{
		if (calibrationText == null) return;
		var message = offsetPhrase('tap.instructions', 'offset_tap_instructions',
			'Tap a key, click or touch on the beat you hear. Enter / Start / C: switch mode. R: reset.');
		if (tapCalibration.complete)
			message += '\n' + offsetPhrase('tap.complete', 'offset_tap_complete', 'Calibrated! Tap again to retry.');
		else if (tapCalibration.samples.length >= TapOffsetCalibration.MIN_TAPS)
			message += '\n' + offsetPhrase('tap.keep_going', 'offset_tap_keep_going', 'Keep tapping steadily: {1} taps', [tapCalibration.samples.length]);
		else
			message += '\n' + offsetPhrase('tap.progress', 'offset_tap_progress', 'Taps: {1} / {2}',
				[tapCalibration.samples.length, TapOffsetCalibration.MIN_TAPS]);
		calibrationText.text = message;
	}

	function refreshCameraSettings():Void
	{
		if (cameraZoomLines.length < 4 || cameraOtherCheckbox == null) return;
		final labels = [
			offsetPhrase('camera.game', 'offset_camera_game', 'Game zoom: {1}x', [ClientPrefs.data.cameraGameZoom]),
			offsetPhrase('camera.hud', 'offset_camera_hud', 'HUD zoom: {1}x', [ClientPrefs.data.cameraHudZoom]),
			offsetPhrase('camera.other', 'offset_camera_other', 'Other zoom: {1}x', [ClientPrefs.data.cameraOtherZoom]),
			offsetPhrase('camera.other_bumps', 'offset_camera_other_bumps', 'Other camera bumps')
		];
		for (i in 0...cameraZoomLines.length)
			cameraZoomLines[i].text = (i == cameraZoomSelection ? '> ' : '  ') + labels[i];
		cameraOtherCheckbox.daValue = ClientPrefs.data.cameraOtherBumps;
		positionCameraCheckbox();
		cameraZoomHelp.text = offsetPhrase('camera.instructions', 'offset_camera_instructions',
			'Up/Down: select   Left/Right: zoom   Space/A: toggle   R: reset selection');
		cameraOtherPreview.text = offsetPhrase('camera.preview', 'offset_camera_preview', 'camOther preview');
	}

	function positionCameraCheckbox():Void
	{
		// Anchor to the 111x108 unchecked atlas frame, independent of animation offsets.
		final label = cameraZoomLines[3];
		final scaleX = Math.abs(cameraOtherCheckbox.scale.x);
		final scaleY = Math.abs(cameraOtherCheckbox.scale.y);
		final left = label.x - 16 - 111 * scaleX;
		final top = label.y + (label.height - 108 * scaleY) * 0.5;
		cameraOtherCheckbox.x = left - cameraOtherCheckbox.origin.x * (1 - scaleX);
		cameraOtherCheckbox.y = top - cameraOtherCheckbox.origin.y * (1 - scaleY) + 2 * scaleY / 0.9;
	}

	function cameraCheckboxContains(pointer:flixel.input.FlxPointer):Bool
	{
		final label = cameraZoomLines[3];
		final width = 111 * Math.abs(cameraOtherCheckbox.scale.x);
		final height = 108 * Math.abs(cameraOtherCheckbox.scale.y);
		final left = label.x - 16 - width;
		final top = label.y + (label.height - height) * 0.5;
		final point = pointer.getWorldPosition(camHUD);
		final inside = point.x >= left && point.x <= left + width && point.y >= top && point.y <= top + height;
		point.put();
		return inside;
	}

	function applyCameraPreview():Void
	{
		if (zoomTween != null) zoomTween.cancel();
		if (hudZoomTween != null) hudZoomTween.cancel();
		if (otherZoomTween != null) otherZoomTween.cancel();
		camGame.zoom = ClientPrefs.data.cameraGameZoom;
		camHUD.zoom = ClientPrefs.data.cameraHudZoom;
		camOther.zoom = ClientPrefs.data.cameraOtherZoom;
	}

	function updateCameraControls():Void
	{
		if (controls.UI_UP_P || (touchPad != null && touchPad.buttonUp.justPressed))
			cameraZoomSelection = (cameraZoomSelection + 3) % 4;
		else if (controls.UI_DOWN_P || (touchPad != null && touchPad.buttonDown.justPressed))
			cameraZoomSelection = (cameraZoomSelection + 1) % 4;

		var direction = 0;
		if (controls.UI_LEFT_P || (touchPad != null && touchPad.buttonLeft.justPressed)) direction = -1;
		else if (controls.UI_RIGHT_P || (touchPad != null && touchPad.buttonRight.justPressed)) direction = 1;
		var toggle = cameraZoomSelection == 3 && (direction != 0 || FlxG.keys.justPressed.SPACE
			|| FlxG.gamepads.anyJustPressed(A) || (touchPad != null && touchPad.buttonA.justPressed));
		if (FlxG.mouse.justPressed && cameraCheckboxContains(FlxG.mouse))
		{
			cameraZoomSelection = 3;
			toggle = true;
		}
		#if mobile
		if (FlxG.touches != null)
			for (touch in FlxG.touches.list)
				if (touch != null && touch.justPressed && cameraCheckboxContains(touch))
				{
					cameraZoomSelection = 3;
					toggle = true;
					break;
				}
		#end

		if (controls.RESET)
		{
			switch (cameraZoomSelection)
			{
				case 0: ClientPrefs.data.cameraGameZoom = 1;
				case 1: ClientPrefs.data.cameraHudZoom = 1;
				case 2: ClientPrefs.data.cameraOtherZoom = 1;
				case 3: ClientPrefs.data.cameraOtherBumps = false;
			}
			applyCameraPreview();
		}
		else if (toggle)
		{
			ClientPrefs.data.cameraOtherBumps = !ClientPrefs.data.cameraOtherBumps;
			applyCameraPreview();
		}
		else if (direction != 0 && cameraZoomSelection < 3)
		{
			final step = direction * 0.01;
			switch (cameraZoomSelection)
			{
				case 0: ClientPrefs.data.cameraGameZoom = Math.round(FlxMath.bound(ClientPrefs.data.cameraGameZoom + step, 0.8, 1.2) * 100) / 100;
				case 1: ClientPrefs.data.cameraHudZoom = Math.round(FlxMath.bound(ClientPrefs.data.cameraHudZoom + step, 0.8, 1.2) * 100) / 100;
				case 2: ClientPrefs.data.cameraOtherZoom = Math.round(FlxMath.bound(ClientPrefs.data.cameraOtherZoom + step, 0.8, 1.2) * 100) / 100;
			}
			applyCameraPreview();
		}
		refreshCameraSettings();
	}

	function updateMode()
	{
		holdingObjectType = null;
		#if mobile
		dragTouch = null;
		#end
		// Note Delay mode (0)
		timeBar.visible = (currentMode == 0);
		timeTxt.visible = (currentMode == 0);
		calibrationText.visible = (currentMode == 0);
		for (line in cameraZoomLines) line.visible = currentMode == 4;
		cameraOtherCheckbox.visible = currentMode == 4;
		cameraZoomHelp.visible = currentMode == 4;
		cameraOtherPreview.visible = currentMode == 4;

		// Combo Offset mode (1)
		rating.visible = (currentMode == 1);
		comboSpr.visible = (currentMode == 1);
		comboNums.visible = (currentMode == 1);
		hitMsText.visible = (currentMode == 3);
		dumbTexts.visible = (currentMode == 1);

		// KeyViewer Offset mode (2)
		keyViewer.visible = (currentMode == 2);
		if (currentMode == 2)
			dumbTexts.visible = true; // Mostrar textos también en modo KeyViewer

		if (currentMode == 3)
			dumbTexts.visible = true;

		controllerPointer.visible = false;
		FlxG.mouse.visible = false;
		if (currentMode == 1 || currentMode == 2 || currentMode == 3) // Combo, KeyViewer or Hit MS mode
		{
			FlxG.mouse.visible = !controls.controllerMode;
			controllerPointer.visible = controls.controllerMode;
		}
		else if (currentMode == 4)
			FlxG.mouse.visible = !controls.controllerMode;

		removeTouchPad();

		var str:String = "";
		var str2:String;
		final accept:String = (currentMode == 0 || currentMode == 4) ? ((controls.mobileC) ? 'C' : (!controls.controllerMode ? 'ENTER' : 'Start'))
			: ((controls.mobileC) ? 'A' : (!controls.controllerMode ? 'ACCEPT' : 'Start'));

		switch (currentMode)
		{
			case 0: // Note Delay
				str = offsetPhrase('modes.note_delay', 'note_delay', 'Note/Beat Delay');
				addTouchPad('NONE', 'A_B_C');
				addTouchPadCamera();
			case 1: // Combo Offset
				str = offsetPhrase('modes.combo', 'combo_offset', 'Combo Offset');
				addTouchPad('NONE', 'A_B_C');
				addTouchPadCamera();
				reloadTexts();
			case 2: // KeyViewer Offset
				str = offsetPhrase('modes.keyviewer', 'keyviewer_offset', 'KeyViewer Offset');
				addTouchPad('NONE', 'A_B_C');
				addTouchPadCamera();
				reloadTexts();
			case 3:
				str = offsetPhrase('modes.hit_ms', 'hit_ms_offset', 'Hit MS Offset');
				addTouchPad('NONE', 'A_B_C');
				addTouchPadCamera();
				repositionHitMs();
				reloadTexts();
			case 4:
				str = offsetPhrase('modes.camera', 'camera_zoom_settings', 'Camera Zoom');
				addTouchPad('LEFT_FULL', 'A_B_C');
				addTouchPadCamera();
				refreshCameraSettings();
			default:
				str = offsetPhrase('modes.note_delay', 'note_delay', 'Note/Beat Delay');
				addTouchPad('LEFT_RIGHT', 'A_B_C');
				addTouchPadCamera();
		}

		str2 = offsetPhrase('switch', 'switch_on_button', '(Press {1} to Switch)', [accept]);

		changeModeText.text = '< ${str.toUpperCase()} ${str2.toUpperCase()} >';
	}

	function repositionKeyViewer()
	{
		keyViewer.centerOnScreen();
		reloadTexts();
		ClientPrefs.saveSettings();
	}

	function repositionHitMs()
	{
		if (hitMsText == null)
			return;
		hitMsText.x = coolText.x - hitMsText.fieldWidth * 0.5 + ClientPrefs.data.hitMsOffset[0];
		hitMsText.y = rating.y + rating.height + 8 - ClientPrefs.data.hitMsOffset[1];
		reloadTexts();
	}

	inline function offsetPhrase(key:String, legacyKey:String, fallback:String, ?values:Array<Dynamic>):String
	{
		return Language.getPhrase('options.offset.$key', Language.getPhrase(legacyKey, fallback, values), values);
	}

	override function destroy()
	{
		if (timingSaved)
		{
			Conductor.bpm = previousBpm;
			Conductor.bpmChangeMap = previousBpmChanges;
			if (FlxG.sound.music != null) Conductor.songPosition = FlxG.sound.music.time;
			timingSaved = false;
		}
		startMousePos.put();
		startComboOffset.put();
		super.destroy();
	}
}

