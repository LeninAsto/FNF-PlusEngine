package states.editors;

import backend.ui.EditorText;

import backend.AssetLoader;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.math.FlxRect;
import flixel.util.FlxDestroyUtil;
import openfl.net.FileReference;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import openfl.events.MouseEvent;
import openfl.geom.Point;
import objects.Character;
import objects.HealthIcon;
import objects.Bar;
import states.stages.StageWeek1 as BackgroundStage;
import states.editors.content.Prompt;
import states.editors.content.ChartEditorToast;
import states.editors.content.PsychJsonPrinter;

class CharacterEditorState extends MusicBeatState implements PsychUIEventHandler.PsychUIEvent
{
	var character:Character;
	var ghost:FlxSprite;
	var animateGhost:FlxAnimate;
	var animateGhostImage:String;
	var cameraFollowPointer:FlxSprite;
	var isAnimateSprite:Bool = false;

	var silhouettes:FlxSpriteGroup;
	var dadPosition = FlxPoint.weak();
	var bfPosition = FlxPoint.weak();

	var helpBg:FlxSprite;
	var helpTexts:FlxSpriteGroup;
	var cameraZoomText:FlxText;
	var frameAdvanceText:FlxText;

	var healthBar:Bar;
	var healthIcon:HealthIcon;
	var iconToast:ChartEditorToast;

	var copiedOffset:Array<Float> = [0, 0];
	var _char:String = null;
	var _goToPlayState:Bool = true;
	#if MODS_ALLOWED
	var _editorModDirectory:String = '';
	#end

	var anims = null;
	var animsTxt:FlxText;
	var curAnim = 0;

	private var camEditor:FlxCamera;
	private var camHUD:FlxCamera;

	var UI_box:PsychUIBox;
	var UI_characterbox:PsychUIBox;

	var unsavedProgress:Bool = false;

	var selectedFormat:FlxTextFormat = new FlxTextFormat(FlxColor.LIME);

	var cameraPosition:Point = new Point();
	var isDragging:Bool = false;
	var draggingCharacter:Bool = false;

	var dragAnim:AnimArray = null;
	var dragStartOffset:Array<Float> = null;
	var dragStartMouse:Point = null;

	public function new(char:String = null, goToPlayState:Bool = true)
	{
		this._char = char;
		this._goToPlayState = goToPlayState;
		#if MODS_ALLOWED
		// Capture the directory selected in MasterEditorMenu before LoadingState's
		// launched-mod context has a chance to replace it during the transition.
		this._editorModDirectory = Mods.currentModDirectory;
		#end
		if (this._char == null)
			this._char = Character.DEFAULT_CHARACTER;

		super();
	}

	override function create()
	{
		#if MODS_ALLOWED
		Mods.currentModDirectory = _editorModDirectory != null ? _editorModDirectory : '';
		#end
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();

		FlxG.sound.music.stop();
		camEditor = initPsychCamera();

		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		FlxG.cameras.add(camHUD, false);

		loadBG();

		silhouettes = new FlxSpriteGroup();
		add(silhouettes);

		var dad:FlxSprite = new FlxSprite(dadPosition.x, dadPosition.y).loadGraphic(Paths.image('editors/silhouetteDad'));
		dad.antialiasing = ClientPrefs.data.antialiasing;
		dad.active = false;
		dad.offset.set(-4, 1);
		silhouettes.add(dad);

		var boyfriend:FlxSprite = new FlxSprite(bfPosition.x, bfPosition.y + 350).loadGraphic(Paths.image('editors/silhouetteBF'));
		boyfriend.antialiasing = ClientPrefs.data.antialiasing;
		boyfriend.active = false;
		boyfriend.offset.set(-6, 2);
		silhouettes.add(boyfriend);

		silhouettes.alpha = 0.25;

		ghost = new FlxSprite();
		ghost.visible = false;
		ghost.alpha = ghostAlpha;
		add(ghost);

		animsTxt = new EditorText(10, 32, 400, '');
		animsTxt.setFormat(null, 16, FlxColor.WHITE, LEFT, OUTLINE_FAST, FlxColor.BLACK);
		animsTxt.scrollFactor.set();
		animsTxt.borderSize = 1;
		animsTxt.cameras = [camHUD];

		addCharacter();

		cameraFollowPointer = new FlxSprite().makeGraphic(6, 6, FlxColor.LIME);
		cameraFollowPointer.alpha = controls.mobileC ? 0.25 : 0.45;

		healthBar = new Bar(30, FlxG.height - 75);
		healthBar.scrollFactor.set();
		healthBar.cameras = [camHUD];

		healthIcon = new HealthIcon(character.healthIcon, false, false, character.iconFps);
		if (character.animatedIcon)
			healthIcon.changeIcon(character.healthIcon, false, true, character.iconFps);
		healthIcon.y = FlxG.height - 150;
		healthIcon.cameras = [camHUD];

		add(cameraFollowPointer);
		add(healthBar);
		add(healthIcon);
		add(animsTxt);

		var tipText:FlxText = new EditorText(FlxG.width - 300, FlxG.height - 24, 300,
			Language.getPhrase('editors.character.help.open', 'Press {1} for Help', [(controls.mobileC) ? 'F' : 'F1']), 20);
		tipText.cameras = [camHUD];
		tipText.setFormat(null, 16, FlxColor.WHITE, RIGHT, OUTLINE_FAST, FlxColor.BLACK);
		tipText.borderColor = FlxColor.BLACK;
		tipText.scrollFactor.set();
		tipText.borderSize = 1;
		tipText.active = false;
		add(tipText);

		cameraZoomText = new EditorText(0, 50, 200, Language.getPhrase('editors.character.ui.zoom_1x', 'Zoom: 1x'));
		cameraZoomText.setFormat(null, 16, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
		cameraZoomText.scrollFactor.set();
		cameraZoomText.borderSize = 1;
		cameraZoomText.screenCenter(X);
		cameraZoomText.cameras = [camHUD];
		add(cameraZoomText);

		frameAdvanceText = new EditorText(0, 75, 350, '');
		frameAdvanceText.setFormat(null, 16, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
		frameAdvanceText.scrollFactor.set();
		frameAdvanceText.borderSize = 1;
		frameAdvanceText.screenCenter(X);
		frameAdvanceText.cameras = [camHUD];
		add(frameAdvanceText);

		addHelpScreen();
		FlxG.mouse.visible = true;
		FlxG.camera.zoom = 1;

		makeUIMenu();
		iconToast = new ChartEditorToast(camHUD);
		add(iconToast);

		updatePointerPos();
		updateHealthBar();
		character.finishAnimation();

		addTouchPad('LEFT_FULL', 'CHARACTER_EDITOR');
		addTouchPadCamera();

		if (controls.mobileC)
		{
			FlxG.stage.addEventListener(MouseEvent.MOUSE_DOWN, onMouseEvent);
			FlxG.stage.addEventListener(MouseEvent.MOUSE_MOVE, onMouseEvent);
			FlxG.stage.addEventListener(MouseEvent.MOUSE_UP, onMouseEvent);
		}

		if (ClientPrefs.data.cacheOnGPU)
			Paths.clearUnusedMemory();

		super.create();
	}

	function addHelpScreen()
	{
		var str:Array<String> = Language.getPhrase((controls.mobileC) ? 'editors.character.help.mobile' : 'editors.character.help.desktop',
			(controls.mobileC) ? "CAMERA\nX/Y - Camera Zoom In/Out\nG + Arrow Buttons - Move Camera\nZ - Reset Camera Zoom\n\nCHARACTER\nA - Reset Current Offset\nV/D - Previous/Next Animation\nArrow Buttons - Move Offset\n\nOTHER\nS - Toggle Silhouettes\nHold C - Move Offsets 10x faster and Camera 4x faster"
				: "CAMERA\nE/Q - Camera Zoom In/Out\nJ/K/L/I - Move Camera\nR - Reset Camera Zoom\n\nCHARACTER\nCtrl + R - Reset Current Offset\nCtrl + C - Copy Current Offset\nCtrl + V - Paste Copied Offset on Current Animation\nCtrl + Z - Undo Last Paste or Reset\nW/S - Previous/Next Animation\nSpace - Replay Animation\nArrow Keys - Move Offset\nA/D - Frame Advance (Back/Forward)\n\nOTHER\nF12 - Toggle Silhouettes\nHold Shift - Move Offsets 10x faster and Camera 4x faster\nHold Control - Move camera 4x slower").split('\n');

		helpBg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		helpBg.scale.set(FlxG.width, FlxG.height);
		helpBg.updateHitbox();
		helpBg.alpha = 0.6;
		helpBg.cameras = [camHUD];
		helpBg.active = helpBg.visible = false;
		add(helpBg);

		helpTexts = new FlxSpriteGroup();
		helpTexts.cameras = [camHUD];
		for (i => txt in str)
		{
			if (txt.length < 1)
				continue;

			var helpText:FlxText = new EditorText(0, 0, 600, txt, 16);
			helpText.setFormat(null, 16, FlxColor.WHITE, CENTER, OUTLINE_FAST, FlxColor.BLACK);
			helpText.borderColor = FlxColor.BLACK;
			helpText.scrollFactor.set();
			helpText.borderSize = 1;
			helpText.screenCenter();
			add(helpText);
			helpText.y += ((i - str.length / 2) * 32) + 16;
			helpText.active = false;
			helpTexts.add(helpText);
		}
		helpTexts.active = helpTexts.visible = false;
		add(helpTexts);
	}

	function addCharacter(reload:Bool = false)
	{
		var pos:Int = -1;
		var keepAnimatedIcon:Null<Bool> = null;
		if (character != null)
		{
			pos = members.indexOf(character);
			if (reload && animatedIconCheckBox != null)
				keepAnimatedIcon = animatedIconCheckBox.checked;
			remove(character);
			character.destroy();
		}

		var isPlayer = (reload ? character.isPlayer : !predictCharacterIsNotPlayer(_char));
		character = new Character(0, 0, _char, isPlayer);

		if (keepAnimatedIcon != null)
			character.animatedIcon = keepAnimatedIcon;

		if (!reload && character.editorIsPlayer != null && isPlayer != character.editorIsPlayer)
		{
			character.isPlayer = !character.isPlayer;
			character.flipX = (character.originalFlipX != character.isPlayer);
		}
		if (check_player != null)
			check_player.checked = character.isPlayer;

		character.debugMode = true;
		character.missingCharacter = false;

		if (pos > -1)
			insert(pos, character);
		else
			add(character);
		updateCharacterPositions();
		reloadAnimList();
		if (healthBar != null && healthIcon != null)
			updateHealthBar();
		if (!reload)
            applyVSliceAutoIconColor();
	}

	function makeUIMenu()
	{
		UI_box = new PsychUIBox(FlxG.width - 275, 25, 250, 120, ['Ghost', 'Settings']);
		for (tab in UI_box.tabs)
			tab.text.text = Language.getPhrase('editors.character.tabs.${options.Option.normalizeTranslationKey(tab.name)}', tab.name);
		UI_box.scrollFactor.set();
		UI_box.cameras = [camHUD];

		UI_characterbox = new PsychUIBox(UI_box.x - 100, UI_box.y + UI_box.height + 10, 350, 280, ['Animations', 'Character']);
		for (tab in UI_characterbox.tabs)
			tab.text.text = Language.getPhrase('editors.character.tabs.${options.Option.normalizeTranslationKey(tab.name)}', tab.name);
		UI_characterbox.scrollFactor.set();
		UI_characterbox.cameras = [camHUD];
		add(UI_characterbox);
		add(UI_box);

		addGhostUI();
		addSettingsUI();
		addAnimationsUI();
		addCharacterUI();

		UI_box.selectedName = 'Settings';
		UI_characterbox.selectedName = 'Character';
	}

	var ghostAlpha:Float = 0.6;

	function addGhostUI()
	{
		var tab_group = UI_box.getTab('Ghost').menu;

		var makeGhostButton:PsychUIButton = new PsychUIButton(25, 15, Language.getPhrase('editors.character.ui.make_ghost', "Make Ghost"), function()
		{
			var anim = anims[curAnim];
			if (!character.isAnimationNull())
			{
				var myAnim = anims[curAnim];
				if (!character.isAnimateAtlas)
				{
					ghost.loadGraphic(character.graphic);
					ghost.frames.frames = character.frames.frames;
					ghost.animation.copyFrom(character.animation);
					ghost.animation.play(character.animation.curAnim.name, true, false, character.animation.curAnim.curFrame);
					ghost.animation.pause();
				}
				else
					if (myAnim != null)
				{
					if (animateGhost == null)
					{
						animateGhost = new FlxAnimate(ghost.x, ghost.y);
						animateGhost.showPivot = false;
						insert(members.indexOf(ghost), animateGhost);
						animateGhost.active = false;
					}

					if (animateGhostImage != character.imageFile)
					{
						Paths.loadAnimateAtlas(animateGhost, character.imageFile);
						animateGhostImage = character.imageFile;
					}

					if (myAnim.indices != null && myAnim.indices.length > 0)
						animateGhost.anim.addBySymbolIndices('anim', myAnim.name, myAnim.indices, 0, false);
					else
						animateGhost.anim.addBySymbol('anim', myAnim.name, 0, false);

					animateGhost.anim.play('anim', true, false, character.atlas.anim.curFrame);
					animateGhost.anim.pause();
				}

				var spr:FlxSprite = !character.isAnimateAtlas ? ghost : animateGhost;
				if (spr != null)
				{
					spr.setPosition(character.x, character.y);
					spr.antialiasing = character.antialiasing;
					spr.flipX = character.flipX;
					spr.alpha = ghostAlpha;

					spr.scale.set(character.scale.x, character.scale.y);
					spr.updateHitbox();

					spr.offset.set(character.offset.x, character.offset.y);
					spr.visible = true;

					var otherSpr:FlxSprite = (spr == animateGhost) ? ghost : animateGhost;
					if (otherSpr != null)
						otherSpr.visible = false;
				}
				trace('created ghost image');
			}
		});

		var highlightGhost:PsychUICheckBox = new PsychUICheckBox(20 + makeGhostButton.x + makeGhostButton.width, makeGhostButton.y, Language.getPhrase('editors.character.ui.highlight_ghost', "Highlight Ghost"), 100);
		highlightGhost.onClick = function()
		{
			var value = highlightGhost.checked ? 125 : 0;
			ghost.colorTransform.redOffset = value;
			ghost.colorTransform.greenOffset = value;
			ghost.colorTransform.blueOffset = value;
			if (animateGhost != null)
			{
				animateGhost.colorTransform.redOffset = value;
				animateGhost.colorTransform.greenOffset = value;
				animateGhost.colorTransform.blueOffset = value;
			}
		};

		var ghostAlphaSlider:PsychUISlider = new PsychUISlider(15, makeGhostButton.y + 25, function(v:Float)
		{
			ghostAlpha = v;
			ghost.alpha = ghostAlpha;
			if (animateGhost != null)
				animateGhost.alpha = ghostAlpha;
		}, ghostAlpha, 0, 1);
		ghostAlphaSlider.label = 'Opacity:';

		tab_group.add(makeGhostButton);
		tab_group.add(highlightGhost);
		tab_group.add(ghostAlphaSlider);
	}

	var check_player:PsychUICheckBox;
	var charDropDown:PsychUIDropDownMenu;

	function addSettingsUI()
	{
		var tab_group = UI_box.getTab('Settings').menu;

		check_player = new PsychUICheckBox(10, 60, Language.getPhrase('editors.character.ui.playable_character', "Playable Character"), 100);
		check_player.checked = character.isPlayer;
		check_player.onClick = function()
		{
			character.isPlayer = !character.isPlayer;
			character.flipX = !character.flipX;
			updateCharacterPositions();
			updatePointerPos(false);
		};

		var reloadCharacter:PsychUIButton = new PsychUIButton(140, 20, Language.getPhrase('editors.character.ui.reload_char', "Reload Char"), function()
		{
			addCharacter(true);
			updatePointerPos();
			reloadCharacterOptions();
			reloadCharacterDropDown();
		});

		var templateCharacter:PsychUIButton = new PsychUIButton(140, 50, Language.getPhrase('editors.character.ui.load_template', "Load Template"), function()
		{
			final _template:CharacterFile = {
				animations: [
					newAnim('idle', 'BF idle dance'),
					newAnim('singLEFT', 'BF NOTE LEFT0'),
					newAnim('singDOWN', 'BF NOTE DOWN0'),
					newAnim('singUP', 'BF NOTE UP0'),
					newAnim('singRIGHT', 'BF NOTE RIGHT0')
				],
				no_antialiasing: false,
				flip_x: false,
				healthicon: 'face',
				image: 'characters/BOYFRIEND',
				sing_duration: 4,
				scale: 1,
				healthbar_colors: [161, 161, 161],
				camera_position: [0, 0],
				position: [0, 0],
				vocals_file: null
			};

			character.loadCharacterFile(_template);
			character.missingCharacter = false;
			character.color = FlxColor.WHITE;
			character.alpha = 1;
			reloadAnimList();
			reloadCharacterOptions();
			updateCharacterPositions();
			updatePointerPos();
			reloadCharacterDropDown();
			updateHealthBar();
		});
		templateCharacter.normalStyle.bgColor = FlxColor.RED;
		templateCharacter.normalStyle.textColor = FlxColor.WHITE;

		charDropDown = new PsychUIDropDownMenu(10, 30, [''], function(index:Int, intended:String)
		{
			if (intended == null || intended.length < 1)
				return;

			var characterPath:String = 'characters/$intended.json';
			var path:String = Paths.getPath(characterPath, TEXT, null, true);
			if (AssetLoader.exists(path, TEXT))
			{
				_char = intended;
				check_player.checked = character.isPlayer;
				addCharacter();
				reloadCharacterOptions();
				// The picker already selected this row. Rebuilding it from the row's click
				// callback destroys the active item before its update finishes.
				charDropDown.selectedLabel = _char;
				updatePointerPos();
			}
		else
		{
			reloadCharacterDropDown();
			FlxG.sound.play(Paths.sound('cancelMenu'));
		}
		});
		reloadCharacterDropDown();
		charDropDown.selectedLabel = _char;

		tab_group.add(new EditorText(charDropDown.x, charDropDown.y - 18, 80, Language.getPhrase('editors.character.ui.character', 'Character:')));
		tab_group.add(check_player);
		tab_group.add(reloadCharacter);
		tab_group.add(templateCharacter);
		tab_group.add(charDropDown);
	}

	var animationDropDown:PsychUIDropDownMenu;
	var animationInputText:PsychUIInputText;
	var animationNameInputText:PsychUIInputText;
	var animationIndicesInputText:PsychUIInputText;
	var animationFramerate:PsychUINumericStepper;
	var animationLoopCheckBox:PsychUICheckBox;

	function addAnimationsUI()
	{
		var tab_group = UI_characterbox.getTab('Animations').menu;

		animationInputText = new PsychUIInputText(15, 85, 80, '', 8);
		animationNameInputText = new PsychUIInputText(animationInputText.x, animationInputText.y + 35, 150, '', 8);
		animationIndicesInputText = new PsychUIInputText(animationNameInputText.x, animationNameInputText.y + 40, 250, '', 8);
		animationFramerate = new PsychUINumericStepper(animationInputText.x + 170, animationInputText.y, 1, 24, 0, 240, 0);
		animationLoopCheckBox = new PsychUICheckBox(animationNameInputText.x + 170, animationNameInputText.y - 1, Language.getPhrase('editors.character.ui.should_it_loop', "Should it Loop?"), 100);

		animationDropDown = new PsychUIDropDownMenu(15, animationInputText.y - 55, [''], function(selectedAnimation:Int, pressed:String)
		{
			var anim:AnimArray = character.animationsArray[selectedAnimation];
			animationInputText.text = anim.anim;
			animationNameInputText.text = anim.name;
			animationLoopCheckBox.checked = anim.loop;
			animationFramerate.value = anim.fps;

			var indicesStr:String = anim.indices.toString();
			animationIndicesInputText.text = indicesStr.substr(1, indicesStr.length - 2);
		});

		var addUpdateButton:PsychUIButton = new PsychUIButton(70, animationIndicesInputText.y + 60, Language.getPhrase('editors.character.ui.add_update', "Add/Update"), function()
		{
			var indicesText:String = animationIndicesInputText.text.trim();
			var indices:Array<Int> = [];
			if (indicesText.length > 0)
			{
				var indicesStr:Array<String> = animationIndicesInputText.text.trim().split(',');
				if (indicesStr.length > 0)
				{
					for (ind in indicesStr)
					{
						if (ind.contains('-'))
						{
							var splitIndices:Array<String> = ind.split('-');
							var indexStart:Int = Std.parseInt(splitIndices[0]);
							if (Math.isNaN(indexStart) || indexStart < 0)
								indexStart = 0;

							var indexEnd:Int = Std.parseInt(splitIndices[1]);
							if (Math.isNaN(indexEnd) || indexEnd < indexStart)
								indexEnd = indexStart;

							for (index in indexStart...indexEnd + 1)
								indices.push(index);
						}
						else
						{
							var index:Int = Std.parseInt(ind);
							if (!Math.isNaN(index) && index > -1)
								indices.push(index);
						}
					}
				}
			}

			var addedAnim = newAnim(animationInputText.text, animationNameInputText.text);
			addedAnim.fps     = Math.round(animationFramerate.value);
			addedAnim.loop    = animationLoopCheckBox.checked;
			addedAnim.indices = indices;

			upsertAnimation(addedAnim);

			reloadAnimList();
			@:arrayAccess curAnim = Std.int(Math.max(0, character.animationsArray.indexOf(addedAnim)));
			character.playAnim(addedAnim.anim, true);
			trace('Added/Updated animation: ' + animationInputText.text);
		});

		var removeButton:PsychUIButton = new PsychUIButton(180, animationIndicesInputText.y + 60, Language.getPhrase('editors.character.ui.remove', "Remove"), function()
		{
			var key = animationInputText.text;
			var wasPlaying = (character.getAnimationName() == key);

			removeAnimation(key);
			for (anim in character.animationsArray)
				if (anim.anim == key) { character.animationsArray.remove(anim); break; }

			if (wasPlaying && character.animationsArray.length > 0)
			{
				curAnim = FlxMath.wrap(curAnim, 0, anims.length - 1);
				character.playAnim(anims[curAnim].anim, true);
			}
			reloadAnimList();
			trace('Removed animation: ' + key);
		});
		reloadAnimList();
		animationDropDown.selectedLabel = anims[0] != null ? anims[0].anim : '';

		tab_group.add(new EditorText(animationDropDown.x, animationDropDown.y - 18, 100, Language.getPhrase('editors.character.ui.animations', 'Animations:')));
		tab_group.add(new EditorText(animationInputText.x, animationInputText.y - 18, 100, Language.getPhrase('editors.character.ui.animation_name', 'Animation name:')));
		tab_group.add(new EditorText(animationFramerate.x, animationFramerate.y - 18, 100, Language.getPhrase('editors.character.ui.framerate', 'Framerate:')));
		tab_group.add(new EditorText(animationNameInputText.x, animationNameInputText.y - 18, 150, Language.getPhrase('editors.character.ui.animation_symbol_name_tag', 'Animation Symbol Name/Tag:')));
		tab_group.add(new EditorText(animationIndicesInputText.x, animationIndicesInputText.y - 18, 170, Language.getPhrase('editors.character.ui.advanced_animation_indices', 'ADVANCED - Animation Indices:')));

		tab_group.add(animationInputText);
		tab_group.add(animationNameInputText);
		tab_group.add(animationIndicesInputText);
		tab_group.add(animationFramerate);
		tab_group.add(animationLoopCheckBox);
		tab_group.add(addUpdateButton);
		tab_group.add(removeButton);
		tab_group.add(animationDropDown);
	}

	var imageInputText:PsychUIInputText;
	var healthIconInputText:PsychUIInputText;
	var vocalsInputText:PsychUIInputText;

	var singDurationStepper:PsychUINumericStepper;
	var scaleStepper:PsychUINumericStepper;
	var positionXStepper:PsychUINumericStepper;
	var positionYStepper:PsychUINumericStepper;
	var positionCameraXStepper:PsychUINumericStepper;
	var positionCameraYStepper:PsychUINumericStepper;

	var flipXCheckBox:PsychUICheckBox;
	var noAntialiasingCheckBox:PsychUICheckBox;
	var animatedIconCheckBox:PsychUICheckBox;
	var iconFpsStepper:PsychUINumericStepper;

	var healthColorStepperR:PsychUINumericStepper;
	var healthColorStepperG:PsychUINumericStepper;
	var healthColorStepperB:PsychUINumericStepper;

	function addCharacterUI()
	{
		var tab_group = UI_characterbox.getTab('Character').menu;

		imageInputText = new PsychUIInputText(15, 30, 200, character.imageFile, 8);
		var reloadImage:PsychUIButton = new PsychUIButton(imageInputText.x + 210, imageInputText.y - 3, Language.getPhrase('editors.character.ui.reload_image', "Reload Image"), function()
		{
			var lastAnim = character.getAnimationName();
			character.imageFile = imageInputText.text;
			reloadCharacterImage();
			if (!character.isAnimationNull())
			{
				character.playAnim(lastAnim, true);
			}
		});

		var decideIconColor:PsychUIButton = new PsychUIButton(reloadImage.x, reloadImage.y + 30, Language.getPhrase('editors.character.ui.get_icon_color', "Get Icon Color"), function()
		{
			var coolColor:FlxColor = FlxColor.fromInt(CoolUtil.dominantColor(healthIcon));
			character.healthColorArray[0] = coolColor.red;
			character.healthColorArray[1] = coolColor.green;
			character.healthColorArray[2] = coolColor.blue;
			updateHealthBar();
		});

		healthIconInputText = new PsychUIInputText(15, imageInputText.y + 35, 75, healthIcon.getCharacter(), 8);

		animatedIconCheckBox = new PsychUICheckBox(healthIconInputText.x + 85, healthIconInputText.y + 2, Language.getPhrase('editors.character.ui.animated_icon', "Animated Icon"), 120);
		animatedIconCheckBox.checked = character.animatedIcon == true;
		animatedIconCheckBox.onClick = function()
		{
			character.animatedIcon = animatedIconCheckBox.checked;
			healthIcon.changeIcon(character.healthIcon, false, character.animatedIcon, character.iconFps);
			if (character.animatedIcon && !healthIcon.isAnimated)
			{
				character.animatedIcon = false;
				animatedIconCheckBox.checked = false;
				healthIcon.changeIcon(character.healthIcon, false, false, character.iconFps);
				iconToast.show('Could not load the animated icon for ${character.healthIcon}. Check its PNG and XML in images/icons.', true);
			}
			unsavedProgress = true;
		};

		iconFpsStepper = new PsychUINumericStepper(animatedIconCheckBox.x, animatedIconCheckBox.y + 30, 1, character.iconFps, 1, 120, 0);
		iconFpsStepper.onValueChange = function() {
			character.iconFps = Math.round(iconFpsStepper.value);
			healthIcon.changeIcon(character.healthIcon, false, character.animatedIcon == true, character.iconFps);
			unsavedProgress = true;
		};

		vocalsInputText = new PsychUIInputText(15, healthIconInputText.y + 35, 75, character.vocalsFile != null ? character.vocalsFile : '', 8);

		singDurationStepper = new PsychUINumericStepper(15, vocalsInputText.y + 45, 0.1, 4, 0, 999, 1);

		scaleStepper = new PsychUINumericStepper(15, singDurationStepper.y + 40, 0.1, 1, 0.05, 10, 2);

		flipXCheckBox = new PsychUICheckBox(singDurationStepper.x + 80, singDurationStepper.y, Language.getPhrase('editors.character.ui.flip_x', "Flip X"), 50);
		flipXCheckBox.checked = character.flipX;
		if (character.isPlayer)
			flipXCheckBox.checked = !flipXCheckBox.checked;
		flipXCheckBox.onClick = function()
		{
			character.originalFlipX = !character.originalFlipX;
			character.flipX = (character.originalFlipX != character.isPlayer);
		};

		noAntialiasingCheckBox = new PsychUICheckBox(flipXCheckBox.x, flipXCheckBox.y + 40, Language.getPhrase('editors.character.ui.no_antialiasing', "No Antialiasing"), 80);
		noAntialiasingCheckBox.checked = character.noAntialiasing;
		noAntialiasingCheckBox.onClick = function()
		{
			character.antialiasing = false;
			if (!noAntialiasingCheckBox.checked && ClientPrefs.data.antialiasing)
			{
				character.antialiasing = true;
			}
			character.noAntialiasing = noAntialiasingCheckBox.checked;
		};

		positionXStepper = new PsychUINumericStepper(flipXCheckBox.x + 110, flipXCheckBox.y, 10, character.positionArray[0], -9000, 9000, 0);
		positionYStepper = new PsychUINumericStepper(positionXStepper.x + 70, positionXStepper.y, 10, character.positionArray[1], -9000, 9000, 0);

		positionCameraXStepper = new PsychUINumericStepper(positionXStepper.x, positionXStepper.y + 40, 10, character.cameraPosition[0], -9000, 9000, 0);
		positionCameraYStepper = new PsychUINumericStepper(positionYStepper.x, positionYStepper.y + 40, 10, character.cameraPosition[1], -9000, 9000, 0);

		var saveCharacterButton:PsychUIButton = new PsychUIButton(reloadImage.x, noAntialiasingCheckBox.y + 40, Language.getPhrase('editors.character.ui.save_character', "Save Character"), function()
		{
			saveCharacter();
		});

		healthColorStepperR = new PsychUINumericStepper(singDurationStepper.x, saveCharacterButton.y, 20, character.healthColorArray[0], 0, 255, 0);
		healthColorStepperG = new PsychUINumericStepper(singDurationStepper.x + 65, saveCharacterButton.y, 20, character.healthColorArray[1], 0, 255, 0);
		healthColorStepperB = new PsychUINumericStepper(singDurationStepper.x + 130, saveCharacterButton.y, 20, character.healthColorArray[2], 0, 255, 0);

		tab_group.add(new EditorText(15, imageInputText.y - 18, 100, Language.getPhrase('editors.character.ui.image_file_name', 'Image file name:')));
		tab_group.add(new EditorText(15, healthIconInputText.y - 18, 100, Language.getPhrase('editors.character.ui.health_icon_name', 'Health icon name:')));
		tab_group.add(new EditorText(15, vocalsInputText.y - 18, 100, Language.getPhrase('editors.character.ui.vocals_file_postfix', 'Vocals File Postfix:')));
		tab_group.add(new EditorText(15, singDurationStepper.y - 18, 120, Language.getPhrase('editors.character.ui.sing_animation_length', 'Sing Animation length:')));
		tab_group.add(new EditorText(15, scaleStepper.y - 18, 100, Language.getPhrase('editors.character.ui.scale', 'Scale:')));
		tab_group.add(new EditorText(positionXStepper.x, positionXStepper.y - 18, 100, Language.getPhrase('editors.character.ui.character_x_y', 'Character X/Y:')));
		tab_group.add(new EditorText(positionCameraXStepper.x, positionCameraXStepper.y - 18, 100, Language.getPhrase('editors.character.ui.camera_x_y', 'Camera X/Y:')));
		tab_group.add(new EditorText(healthColorStepperR.x, healthColorStepperR.y - 18, 100, Language.getPhrase('editors.character.ui.health_bar_r_g_b', 'Health Bar R/G/B:')));
		tab_group.add(imageInputText);
		tab_group.add(reloadImage);
		tab_group.add(decideIconColor);
		tab_group.add(healthIconInputText);
		tab_group.add(animatedIconCheckBox);
		tab_group.add(iconFpsStepper);
		tab_group.add(vocalsInputText);
		tab_group.add(singDurationStepper);
		tab_group.add(scaleStepper);
		tab_group.add(flipXCheckBox);
		tab_group.add(noAntialiasingCheckBox);
		tab_group.add(positionXStepper);
		tab_group.add(positionYStepper);
		tab_group.add(positionCameraXStepper);
		tab_group.add(positionCameraYStepper);
		tab_group.add(healthColorStepperR);
		tab_group.add(healthColorStepperG);
		tab_group.add(healthColorStepperB);
		tab_group.add(saveCharacterButton);
	}

	function applyVSliceAutoIconColor():Void
	{
		if (character == null || !character.wasVSliceLoaded)
			return;
		if (healthIcon == null)
			return;

		var coolColor:FlxColor = FlxColor.fromInt(CoolUtil.dominantColor(healthIcon));
		character.healthColorArray[0] = coolColor.red;
		character.healthColorArray[1] = coolColor.green;
		character.healthColorArray[2] = coolColor.blue;
		updateHealthBar();
	}

	public function UIEvent(id:String, sender:Dynamic)
	{
		if (id == PsychUICheckBox.CLICK_EVENT)
			unsavedProgress = true;

		if (id == PsychUIInputText.CHANGE_EVENT)
		{
			if (sender == healthIconInputText)
			{
				var lastIcon = healthIcon.getCharacter();
				healthIcon.changeIcon(healthIconInputText.text, false, character.animatedIcon == true, character.iconFps);
				character.healthIcon = healthIconInputText.text;
				if (lastIcon != healthIcon.getCharacter())
					updatePresence();
				unsavedProgress = true;
			}
			else if (sender == vocalsInputText)
			{
				character.vocalsFile = vocalsInputText.text;
				unsavedProgress = true;
			}
			else if (sender == imageInputText)
			{
				character.imageFile = imageInputText.text;
				unsavedProgress = true;
			}
		}
		else if (id == PsychUINumericStepper.CHANGE_EVENT)
		{
			if (sender == scaleStepper)
			{
				character.jsonScale = sender.value;
				character.scale.set(character.jsonScale, character.jsonScale);
				character.updateHitbox();
				updatePointerPos(false);
				unsavedProgress = true;
			}
			else if (sender == positionXStepper)
			{
				character.positionArray[0] = positionXStepper.value;
				updateCharacterPositions();
				unsavedProgress = true;
			}
			else if (sender == positionYStepper)
			{
				character.positionArray[1] = positionYStepper.value;
				updateCharacterPositions();
				unsavedProgress = true;
			}
			else if (sender == singDurationStepper)
			{
				character.singDuration = singDurationStepper.value;
				unsavedProgress = true;
			}
			else if (sender == positionCameraXStepper)
			{
				character.cameraPosition[0] = positionCameraXStepper.value;
				updatePointerPos();
				unsavedProgress = true;
			}
			else if (sender == positionCameraYStepper)
			{
				character.cameraPosition[1] = positionCameraYStepper.value;
				updatePointerPos();
				unsavedProgress = true;
			}
			else if (sender == healthColorStepperR)
			{
				character.healthColorArray[0] = Math.round(healthColorStepperR.value);
				updateHealthBar();
				unsavedProgress = true;
			}
			else if (sender == healthColorStepperG)
			{
				character.healthColorArray[1] = Math.round(healthColorStepperG.value);
				updateHealthBar();
				unsavedProgress = true;
			}
			else if (sender == healthColorStepperB)
			{
				character.healthColorArray[2] = Math.round(healthColorStepperB.value);
				updateHealthBar();
				unsavedProgress = true;
			}
		}
	}

	function reloadCharacterImage()
	{
		var lastAnim:String = character.getAnimationName();
		var anims:Array<AnimArray> = character.animationsArray.copy();

		character.atlas = FlxDestroyUtil.destroy(character.atlas);
		character.isAnimateAtlas = false;
		character.color = FlxColor.WHITE;
		character.alpha = 1;

		var useAnimateAtlas:Bool = Character.usesAnimateAtlas(character.renderType) || (character.renderType == 'sparrow' && Paths.hasAnimateAtlas(character.imageFile));
		if (useAnimateAtlas)
		{
			character.atlas = new FlxAnimate();
			character.atlas.showPivot = false;
			try
			{
				Paths.loadAnimateAtlas(character.atlas, getEditorAnimateAtlasKeys(anims));
			}
			catch (e:Dynamic)
			{
				FlxG.log.warn('Could not load atlas ${character.imageFile}: $e');
			}
			character.isAnimateAtlas = true;
			character.frames = getEditorClassicFrames(anims, false);
		}
		else
		{
			character.frames = getEditorClassicFrames(anims, true);
		}

		for (anim in anims)
			addAnimation('${anim.anim}', '${anim.name}', anim.fps, !!anim.loop, anim.indices, anim.animType, anim.renderType);

		if (anims.length > 0)
		{
			if (lastAnim != '')
				character.playAnim(lastAnim, true);
			else
				character.dance();
		}
	}

	function reloadCharacterOptions()
	{
		if (UI_characterbox == null)
			return;

		check_player.checked = character.isPlayer;
		imageInputText.text = character.imageFile;
		healthIconInputText.text = character.healthIcon;
		vocalsInputText.text = character.vocalsFile != null ? character.vocalsFile : '';
		singDurationStepper.value = character.singDuration;
		scaleStepper.value = character.jsonScale;
		flipXCheckBox.checked = character.originalFlipX;
		noAntialiasingCheckBox.checked = character.noAntialiasing;
		positionXStepper.value = character.positionArray[0];
		positionYStepper.value = character.positionArray[1];
		positionCameraXStepper.value = character.cameraPosition[0];
		positionCameraYStepper.value = character.cameraPosition[1];

		animatedIconCheckBox.checked = character.animatedIcon == true;
		iconFpsStepper.value = character.iconFps;
		reloadAnimationDropDown();
		updateHealthBar();
	}

	var holdingArrowsTime:Float = 0;
	var holdingArrowsElapsed:Float = 0;
	var holdingFrameTime:Float = 0;
	var holdingFrameElapsed:Float = 0;
	var undoOffsets:Array<Float> = null;

	function commitOffset(?anim:AnimArray = null):Bool
	{
		if (anim == null)
			anim = (curAnim >= 0 && curAnim < anims.length) ? anims[curAnim] : null;
		if (anim == null || anim.offsets == null)
			return false;

		anim.offsets[0] = Std.int(character.offset.x);
		anim.offsets[1] = Std.int(character.offset.y);
		character.addOffset(anim.anim, anim.offsets[0], anim.offsets[1]);
		updateText();
		return true;
	}

	function setOffset(x:Float, y:Float, ?saveUndo:Bool = false):Void
	{
		if (saveUndo)
			undoOffsets = [character.offset.x, character.offset.y];
		character.offset.set(x, y);
		commitOffset();
	}

	function handleMouseDrag():Void
	{
		if (character == null || character.scale.x == 0 || character.scale.y == 0)
			return;

		if (!draggingCharacter)
		{
			if (FlxG.mouse.justPressed && isPointerOverCharacter())
			{
				dragAnim = (curAnim >= 0 && curAnim < anims.length) ? anims[curAnim] : null;
				if (dragAnim == null || dragAnim.offsets == null)
					return;

				undoOffsets = [character.offset.x, character.offset.y];
				dragStartOffset = [character.offset.x, character.offset.y];
				dragStartMouse = new Point(FlxG.mouse.viewX, FlxG.mouse.viewY);
				draggingCharacter = true;
			}
			return;
		}

		if (dragAnim == null || dragAnim.offsets == null || dragStartOffset == null || dragStartMouse == null)
		{
			draggingCharacter = false;
			dragAnim = null;
			dragStartOffset = null;
			dragStartMouse = null;
			return;
		}

		if (!FlxG.mouse.pressed || FlxG.mouse.justReleased)
		{
			commitOffset(dragAnim);
			character.offset.set(dragAnim.offsets[0], dragAnim.offsets[1]);
			character.updateHitbox();
			updatePointerPos(false);
			draggingCharacter = false;
			dragAnim = null;
			dragStartOffset = null;
			dragStartMouse = null;
			return;
		}

		var zoom:Float = FlxG.camera.zoom <= 0 ? 1 : FlxG.camera.zoom;
		var dx:Float = (FlxG.mouse.viewX - dragStartMouse.x) / zoom;
		var dy:Float = (FlxG.mouse.viewY - dragStartMouse.y) / zoom;

		dx /= character.scale.x;
		dy /= character.scale.y;
		if (character.flipX)
			dx *= -1;

		character.offset.x = dragStartOffset[0] - dx;
		character.offset.y = dragStartOffset[1] - dy;
		character.updateHitbox();
		updateText();
	}

	function abortCharacterDrag():Void
	{
		if (!draggingCharacter)
			return;

		if (dragAnim != null && dragAnim.offsets != null)
		{
			commitOffset(dragAnim);
			character.offset.set(dragAnim.offsets[0], dragAnim.offsets[1]);
			character.updateHitbox();
		}

		draggingCharacter = false;
		dragAnim = null;
		dragStartOffset = null;
		dragStartMouse = null;
	}

	inline function readAxesPressed():Array<Bool>
	{
		return controls.mobileC
			? [touchPad.buttonLeft.pressed,  touchPad.buttonRight.pressed,
			touchPad.buttonUp.pressed,    touchPad.buttonDown.pressed]
			: [FlxG.keys.pressed.LEFT,      FlxG.keys.pressed.RIGHT,
			FlxG.keys.pressed.UP,        FlxG.keys.pressed.DOWN];
	}

	inline function readAxesJustPressed():Array<Bool>
	{
		return controls.mobileC
			? [touchPad.buttonLeft.justPressed,  touchPad.buttonRight.justPressed,
			touchPad.buttonUp.justPressed,    touchPad.buttonDown.justPressed]
			: [FlxG.keys.justPressed.LEFT,       FlxG.keys.justPressed.RIGHT,
			FlxG.keys.justPressed.UP,         FlxG.keys.justPressed.DOWN];
	}

	inline function applyAxisDelta(axes:Array<Bool>, amount:Float):Bool
	{
		var dx:Float = ((axes[0] ? 1 : 0) - (axes[1] ? 1 : 0)) * amount;
		var dy:Float = ((axes[2] ? 1 : 0) - (axes[3] ? 1 : 0)) * amount;
		if (dx == 0 && dy == 0) return false;
		character.offset.x += dx;
		character.offset.y += dy;
		return true;
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (PsychUIInputText.focusOn != null)
		{
			ClientPrefs.toggleVolumeKeys(false);
			return;
		}
		ClientPrefs.toggleVolumeKeys(true);

		var shiftMult:Float = 1;
		var ctrlMult:Float = 1;
		var shiftMultBig:Float = 1;
		if (FlxG.keys.pressed.SHIFT || touchPad.buttonC.pressed)
		{
			shiftMult = 4;
			shiftMultBig = 10;
		}
		if (FlxG.keys.pressed.CONTROL)
			ctrlMult = 0.25;

		if (FlxG.keys.pressed.J)
			FlxG.camera.scroll.x -= elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.K)
			FlxG.camera.scroll.y += elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.L)
			FlxG.camera.scroll.x += elapsed * 500 * shiftMult * ctrlMult;
		if (FlxG.keys.pressed.I)
			FlxG.camera.scroll.y -= elapsed * 500 * shiftMult * ctrlMult;

		var lastZoom = FlxG.camera.zoom;
		if (FlxG.keys.justPressed.R && !FlxG.keys.pressed.CONTROL || touchPad.buttonZ.justPressed)
			FlxG.camera.zoom = 1;
		else if ((FlxG.keys.pressed.E || touchPad.buttonX.pressed) && FlxG.camera.zoom < 3)
		{
			FlxG.camera.zoom += elapsed * FlxG.camera.zoom * shiftMult * ctrlMult;
			if (FlxG.camera.zoom > 3)
				FlxG.camera.zoom = 3;
		}
		else if ((FlxG.keys.pressed.Q || touchPad.buttonY.pressed) && FlxG.camera.zoom > 0.1)
		{
			FlxG.camera.zoom -= elapsed * FlxG.camera.zoom * shiftMult * ctrlMult;
			if (FlxG.camera.zoom < 0.1)
				FlxG.camera.zoom = 0.1;
		}

		if (lastZoom != FlxG.camera.zoom)
			cameraZoomText.text = 'Zoom: ' + FlxMath.roundDecimal(FlxG.camera.zoom, 2) + 'x';

		var changedAnim:Bool = false;
		if (anims.length > 1)
		{
			if ((FlxG.keys.justPressed.W || touchPad.buttonV.justPressed) && (changedAnim = true))
				curAnim--;
			else if ((FlxG.keys.justPressed.S || touchPad.buttonD.justPressed) && (changedAnim = true))
				curAnim++;

			if (changedAnim)
			{
				abortCharacterDrag();
				undoOffsets = null;
				curAnim = FlxMath.wrap(curAnim, 0, anims.length - 1);
				character.playAnim(anims[curAnim].anim, true);
				updateText();
			}
		}

		var changedOffset = false;
		var moveKeysP = readAxesJustPressed();
		var moveKeys  = readAxesPressed();

		if (moveKeysP.contains(true))
			changedOffset = applyAxisDelta(moveKeysP, shiftMultBig) || changedOffset;

		if (moveKeys.contains(true))
		{
			holdingArrowsTime += elapsed;
			if (holdingArrowsTime > 0.6)
			{
				holdingArrowsElapsed += elapsed;
				var steps:Int = Std.int(holdingArrowsElapsed / (1 / 60));
				if (steps > 0)
				{
					changedOffset = applyAxisDelta(moveKeys, shiftMultBig * steps) || changedOffset;
					holdingArrowsElapsed -= steps * (1 / 60);
				}
			}
		}
		else
			holdingArrowsTime = 0;

		if (FlxG.keys.pressed.CONTROL)
		{
			if (FlxG.keys.justPressed.C)
			{
				copiedOffset[0] = character.offset.x;
				copiedOffset[1] = character.offset.y;
			}
			else if (FlxG.keys.justPressed.V)
				setOffset(copiedOffset[0], copiedOffset[1], true);
			else if (FlxG.keys.justPressed.R)
				setOffset(0, 0, true);
			else if (FlxG.keys.justPressed.Z && undoOffsets != null)
				setOffset(undoOffsets[0], undoOffsets[1], false);
		}
		if (touchPad.buttonA.justPressed)
			setOffset(copiedOffset[0], copiedOffset[1], true);

		if (ClientPrefs.data.cneStyleDragCharacter)
			handleMouseDrag();
		else if (draggingCharacter)
			abortCharacterDrag();

		// The arrow's movement is the only path that sets the value of changedOffset
		if (changedOffset)
			commitOffset();

		var txt = Language.getPhrase('editors.character.messages.no_animation', 'ERROR: No Animation Found');
		var clr = FlxColor.RED;
		if (!character.isAnimationNull())
		{
			if (FlxG.keys.pressed.A || FlxG.keys.pressed.D)
			{
				holdingFrameTime += elapsed;
				if (holdingFrameTime > 0.5)
					holdingFrameElapsed += elapsed;
			}
			else
				holdingFrameTime = 0;

			if (FlxG.keys.justPressed.SPACE)
				character.playAnim(character.getAnimationName(), true);

			var frames:Int = -1;
			var length:Int = -1;
			if (!character.isAnimateAtlas && character.animation.curAnim != null)
			{
				frames = character.animation.curAnim.curFrame;
				length = character.animation.curAnim.numFrames;
			}
			else if (character.isAnimateAtlas && character.isCurrentAnimationAnimateAtlas() && character.atlas.anim != null)
			{
				frames = character.atlas.anim.curFrame;
				length = character.atlas.anim.length;
			}

			if (length >= 0)
			{
				if (FlxG.keys.justPressed.A || FlxG.keys.justPressed.D || holdingFrameTime > 0.5)
				{
					var isLeft = false;
					if ((holdingFrameTime > 0.5 && FlxG.keys.pressed.A) || FlxG.keys.justPressed.A)
						isLeft = true;
					character.animPaused = true;

					if (holdingFrameTime <= 0.5 || holdingFrameElapsed > 0.1)
					{
						frames = FlxMath.wrap(frames + Std.int(isLeft ? -shiftMult : shiftMult), 0, length - 1);
						if (character.isAnimateAtlas && character.isCurrentAnimationAnimateAtlas())
							character.atlas.anim.curFrame = frames;
						else
							character.animation.curAnim.curFrame = frames;
						holdingFrameElapsed -= 0.1;
					}
				}

				txt = 'Frames: ( $frames / ${length - 1} )';
				clr = FlxColor.WHITE;
			}
		}
		if (txt != frameAdvanceText.text)
			frameAdvanceText.text = txt;
		frameAdvanceText.color = clr;

		if (FlxG.keys.justPressed.F12 || touchPad.buttonS.justPressed)
			silhouettes.visible = !silhouettes.visible;

		if ((FlxG.keys.justPressed.F1 || touchPad.buttonF.justPressed) || (helpBg.visible && FlxG.keys.justPressed.ESCAPE))
		{
			if (controls.mobileC)
			{
				touchPad.forEachAlive(function(button:TouchButton)
				{
					if (button.tag != 'F')
						button.visible = !button.visible;
				});
			}
			helpBg.visible = !helpBg.visible;
			helpTexts.visible = helpBg.visible;
		}
		else if (FlxG.keys.justPressed.ESCAPE || touchPad.buttonB.justPressed)
		{
			if (!_goToPlayState)
			{
				if (!unsavedProgress)
				{
					MusicBeatState.switchStateFactory(() -> new states.editors.MasterEditorMenu(), states.editors.MasterEditorMenu);
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
				}
				else
					openSubState(new ExitConfirmationPrompt());
			}
			else
			{
				FlxG.mouse.visible = false;
				MusicBeatState.switchStateFactory(() -> new PlayState(), PlayState);
			}
			return;
		}
	}

	final assetFolder = 'week1';

	inline function loadBG()
	{
		var lastLoaded = Paths.currentLevel;
		Paths.setCurrentLevel(assetFolder);

		camEditor.bgColor = FlxColor.TRANSPARENT;
		new BackgroundStage();

		dadPosition.set(100, 100);
		bfPosition.set(770, 100);

		Paths.currentLevel = lastLoaded;
	}

	inline function updatePointerPos(?snap:Bool = true)
	{
		if (character == null || cameraFollowPointer == null)
			return;

		var offX:Float = 0;
		var offY:Float = 0;
		if (!character.isPlayer)
		{
			offX = character.getMidpoint().x + 150 + character.cameraPosition[0];
			offY = character.getMidpoint().y - 100 + character.cameraPosition[1];
		}
		else
		{
			offX = character.getMidpoint().x - 100 - character.cameraPosition[0];
			offY = character.getMidpoint().y - 100 + character.cameraPosition[1];
		}
		cameraFollowPointer.setPosition(offX, offY);

		if (snap)
		{
			FlxG.camera.scroll.x = cameraFollowPointer.getMidpoint().x - FlxG.width / 2;
			FlxG.camera.scroll.y = cameraFollowPointer.getMidpoint().y - FlxG.height / 2;
		}
	}

	inline function updateHealthBar()
	{
		healthColorStepperR.value = character.healthColorArray[0];
		healthColorStepperG.value = character.healthColorArray[1];
		healthColorStepperB.value = character.healthColorArray[2];
		healthBar.leftBar.color = healthBar.rightBar.color = FlxColor.fromRGB(character.healthColorArray[0], character.healthColorArray[1],
			character.healthColorArray[2]);
		healthIcon.changeIcon(character.healthIcon, false, character.animatedIcon == true, character.iconFps);
		updatePresence();
	}

	function isMouseOverUI():Bool
	{
		var mouseX = FlxG.mouse.viewX;
		var mouseY = FlxG.mouse.viewY;

		if (UI_box != null && UI_box.visible && UI_box.bg != null)
		{
			if (mouseX >= UI_box.x
				&& mouseX <= UI_box.x + UI_box.bg.width
				&& mouseY >= UI_box.y
				&& mouseY <= UI_box.y + UI_box.bg.height)
				return true;
		}

		if (UI_characterbox != null && UI_characterbox.visible && UI_characterbox.bg != null)
		{
			if (mouseX >= UI_characterbox.x
				&& mouseX <= UI_characterbox.x + UI_characterbox.bg.width
				&& mouseY >= UI_characterbox.y
				&& mouseY <= UI_characterbox.y + UI_characterbox.bg.height)
				return true;
		}

		if (helpBg != null && helpBg.visible)
		{
			return true;
		}

		if (controls.mobileC && touchPad != null)
		{
			var isOverButton = false;
			touchPad.forEachAlive(function(button:TouchButton)
			{
				if (button.visible && !isOverButton)
				{
					if (mouseX >= button.x && mouseX <= button.x + button.width && mouseY >= button.y && mouseY <= button.y + button.height)
						isOverButton = true;
				}
			});
			return isOverButton;
		}

		return false;
	}

	function isPointerOverCharacter():Bool
	{
		if (character == null || !ClientPrefs.data.cneStyleDragCharacter)
			return false;
		if (isMouseOverUI())
			return false;

		var viewX:Float = FlxG.mouse.viewX;
		var viewY:Float = FlxG.mouse.viewY;

		#if flxanimate
		if (character.isAnimateAtlas && character.atlas != null)
		{
			var r:FlxRect = character.atlas.getScreenBounds(FlxG.camera);
			if (r.width > 4 && r.height > 4)
				return r.containsXY(viewX, viewY);

			var mid:FlxPoint = character.getMidpoint();
			var wx:Float = viewX + FlxG.camera.scroll.x;
			var wy:Float = viewY + FlxG.camera.scroll.y;
			var radius:Float = 120 * Math.abs(character.scale.x);
			return Math.abs(wx - mid.x) <= radius && Math.abs(wy - mid.y) <= radius * 1.5;
		}
		#end

		var cb:FlxRect = character.getScreenBounds(FlxG.camera);
		if (cb.width <= 0 || cb.height <= 0)
			return false;
		return cb.containsXY(viewX, viewY);
	}

	inline function updatePresence()
	{
		#if DISCORD_ALLOWED
		DiscordClient.changePresence(Language.getPhrase('editors.character.presence.title', 'Character Editor'),
			Language.getPhrase('editors.character.presence.character', 'Character: {1}', [_char]), healthIcon.getCharacter());
		#end
	}

	inline function reloadAnimList()
	{
		anims = character.animationsArray;
		if (anims.length > 0)
			character.playAnim(anims[0].anim, true);
		curAnim = 0;

		updateText();
		if (animationDropDown != null)
			reloadAnimationDropDown();
	}

	inline function updateText()
	{
		animsTxt.removeFormat(selectedFormat);

		var intendText:String = '';
		for (num => anim in anims)
		{
			if (num > 0)
				intendText += '\n';

			if (num == curAnim)
			{
				var n:Int = intendText.length;
				intendText += anim.anim + ": " + anim.offsets;
				animsTxt.addFormat(selectedFormat, n, intendText.length);
			}
			else
				intendText += anim.anim + ": " + anim.offsets;
		}
		animsTxt.text = intendText;
	}

	inline function updateCharacterPositions()
	{
		if (character == null)
			return;

		if (!character.isPlayer)
			character.setPosition(dadPosition.x, dadPosition.y);
		else
			character.setPosition(bfPosition.x, bfPosition.y);

		character.x += character.positionArray[0];
		character.y += character.positionArray[1];
		updatePointerPos(false);
	}

	inline function predictCharacterIsNotPlayer(name:String)
	{
		return (name != 'bf' && !name.startsWith('bf-') && !name.endsWith('-player') && !name.endsWith('-playable') && !name.endsWith('-dead'))
			|| name.endsWith('-opponent')
			|| name.startsWith('gf-')
			|| name.endsWith('-gf')
			|| name == 'gf';
	}

	function getEditorAnimateAtlasKeys(anims:Array<AnimArray>):Array<String>
	{
		var keys:Array<String> = [];
		addEditorAtlasKeys(keys, character.imageFile);

		for (anim in anims)
		{
			if (anim.assetPath == null)
				continue;

			var renderType:String = anim.renderType != null ? anim.renderType : character.renderType;
			if (Character.usesAnimateAtlas(renderType))
				addEditorAtlasKeys(keys, anim.assetPath);
		}

		return keys;
	}

	function getEditorClassicFrames(anims:Array<AnimArray>, includeBase:Bool):FlxAtlasFrames
	{
		var keys:Array<String> = [];
		if (includeBase)
			addEditorAtlasKeys(keys, character.imageFile);

		for (anim in anims)
		{
			if (anim.assetPath == null)
				continue;

			var renderType:String = anim.renderType != null ? anim.renderType : character.renderType;
			if (Character.usesClassicAtlas(renderType))
				addEditorAtlasKeys(keys, anim.assetPath);
		}

		return keys.length > 0 ? Paths.getMultiAtlas(keys) : null;
	}

	function addEditorAtlasKeys(keys:Array<String>, value:String):Void
	{
		if (value == null)
			return;

		for (key in value.split(','))
		{
			key = Character.normalizeAssetPath(key);
			if (key != null)
			{
				key = key.trim();
				if (key.length > 0 && !keys.contains(key))
					keys.push(key);
			}
		}
	}

	function addAnimation(anim:String, name:String, fps:Float, loop:Bool, indices:Array<Int>, ?animType:String, ?animRenderType:String)
	{
		var useAnimate:Bool = character.isAnimateAtlas && Character.usesAnimateAtlas(animRenderType != null ? animRenderType : character.renderType);
		character.setAnimationUsesAnimateAtlas(anim, useAnimate);
		if (!useAnimate)
		{
			if (indices != null && indices.length > 0)
				character.animation.addByIndices(anim, name, indices, "", fps, loop);
			else
				character.animation.addByPrefix(anim, name, fps, loop);
		}
		else
		{
			animType = animType != null ? animType.trim().toLowerCase() : 'framelabel';
			if (animType == 'symbol')
			{
				if (indices != null && indices.length > 0)
					character.atlas.anim.addBySymbolIndices(anim, name, indices, fps, loop);
				else
					character.atlas.anim.addBySymbol(anim, name, fps, loop);
			}
			else
			{
				if (indices != null && indices.length > 0)
					character.atlas.addByFrameLabelIndices(anim, name, indices, fps, loop);
				else
					character.atlas.addByFrameLabel(anim, name, fps, loop);
			}
		}

		if (!character.hasAnimation(anim))
			character.addOffset(anim, 0, 0);
	}

	function removeAnimation(animKey:String):Void
	{
		if (!character.hasAnimation(animKey)) return;

		if (!character.isAnimateAtlas)
			character.animation.remove(animKey);
		else
			@:privateAccess character.atlas.anim.animsMap.remove(animKey);

		character.animOffsets.remove(animKey);
	}

	function getAnimationOffsets(animKey:String):Array<Int>
	{
		for (anim in character.animationsArray)
			if (anim.anim == animKey)
				return anim.offsets;
		return [0, 0];
	}

	function upsertAnimation(def:AnimArray):AnimArray
	{
		var previousOffsets = getAnimationOffsets(def.anim);

		removeAnimation(def.anim);
		for (anim in character.animationsArray)
			if (anim.anim == def.anim)
			{
				character.animationsArray.remove(anim);
				break;
			}

		def.offsets = previousOffsets.copy();
		addAnimation(def.anim, def.name, def.fps, def.loop, def.indices, def.animType, def.renderType);
		character.animationsArray.push(def);
		undoOffsets = null;
		return def;
	}

	inline function newAnim(anim:String, name:String):AnimArray
	{
		return {
			offsets: [0, 0],
			loop: false,
			fps: 24,
			anim: anim,
			indices: [],
			name: name
		};
	}

	var characterList:Array<String> = [];

	function reloadCharacterDropDown()
	{
		characterList = Mods.mergeAllTextsNamed('data/characterList.txt');
		for (charToCheck in Mods.listPackContentIds('characters'))
			if (!characterList.contains(charToCheck))
				characterList.push(charToCheck);

		if (characterList.length < 1)
			characterList.push('');
		charDropDown.list = characterList.copy();
		charDropDown.selectedLabel = _char;
	}

	function reloadAnimationDropDown()
	{
		var animList:Array<String> = [];
		for (anim in anims)
			animList.push(anim.anim);
		if (animList.length < 1)
			animList.push('NO ANIMATIONS');

		animationDropDown.list = animList;
	}

	// save
	var _file:FileReference;

	function onSaveComplete(_):Void
	{
		if (_file == null)
			return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		unsavedProgress = false;
		FlxG.log.notice("Successfully saved file.");
	}

	function onSaveCancel(_):Void
	{
		if (_file == null)
			return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
	}

	function onSaveError(_):Void
	{
		if (_file == null)
			return;
		_file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
		_file.removeEventListener(Event.CANCEL, onSaveCancel);
		_file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
		_file = null;
		FlxG.log.error("Problem saving file");
	}

	function saveCharacter()
	{
		if (_file != null)
			return;

		var cleanAnims:Array<Dynamic> = [];
		for (anim in character.animationsArray)
		{
			var cleanAnim:Dynamic = {
				"anim": anim.anim,
				"name": anim.name,
				"fps": anim.fps,
				"loop": anim.loop,
				"indices": anim.indices,
				"offsets": anim.offsets
			};

			if (anim.renderType != null) cleanAnim.renderType = anim.renderType;
			if (anim.assetPath != null)  cleanAnim.assetPath = anim.assetPath;
			if (anim.animType != null)   cleanAnim.animType = anim.animType;

			cleanAnims.push(cleanAnim);
		}

		var json:Dynamic = {
			"animations": cleanAnims,
			"image": character.imageFile,
			"scale": character.jsonScale,
			"sing_duration": character.singDuration,
			"healthicon": character.healthIcon,
			"fpsicon": character.iconFps,
			"animatedIcon": character.animatedIcon,

			"position": character.positionArray,
			"camera_position": character.cameraPosition,

			"flip_x": character.originalFlipX,
			"no_antialiasing": character.noAntialiasing,
			"healthbar_colors": character.healthColorArray,
			"vocals_file": character.vocalsFile,
			"_editor_isPlayer": character.isPlayer
		};

		var data:String = PsychJsonPrinter.print(json, ['offsets', 'position', 'healthbar_colors', 'camera_position', 'indices']);

		if (data.length > 0)
		{
			#if mobile
			unsavedProgress = false;
			StorageUtil.saveContent('$_char.json', data);
			#else
			_file = new FileReference();
			_file.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
			_file.addEventListener(Event.CANCEL, onSaveCancel);
			_file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
			_file.save(data, '$_char.json');
			#end
		}
	}

	function onMouseEvent(e:MouseEvent):Void
	{
		if (!controls.mobileC || FlxG.stage == null || UI_box == null || UI_characterbox == null)
			return;

		if (!ClientPrefs.data.canDragCameraStage)
		{
			isDragging = false;
			return;
		}

		switch (e.type)
		{
			case MouseEvent.MOUSE_DOWN:
				if (!isMouseOverUI() && !draggingCharacter && !isPointerOverCharacter())
				{
					var mouse = new Point(e.stageX, e.stageY);
					cameraPosition.x = FlxG.camera.scroll.x + mouse.x;
					cameraPosition.y = FlxG.camera.scroll.y + mouse.y;
					isDragging = true;
				}

			case MouseEvent.MOUSE_MOVE if (isDragging && !draggingCharacter):
				var mouse = new Point(e.stageX, e.stageY);
				FlxG.camera.scroll.x = cameraPosition.x - mouse.x;
				FlxG.camera.scroll.y = cameraPosition.y - mouse.y;

			case MouseEvent.MOUSE_UP:
				isDragging = false;
		}
	}

	override function destroy()
	{
		if (controls.mobileC && FlxG.stage != null)
		{
			FlxG.stage.removeEventListener(MouseEvent.MOUSE_DOWN, onMouseEvent);
			FlxG.stage.removeEventListener(MouseEvent.MOUSE_MOVE, onMouseEvent);
			FlxG.stage.removeEventListener(MouseEvent.MOUSE_UP, onMouseEvent);
		}

		isDragging = false;
		draggingCharacter = false;
		dragAnim = null;
		dragStartOffset = null;
		dragStartMouse = null;
		super.destroy();
	}
}
