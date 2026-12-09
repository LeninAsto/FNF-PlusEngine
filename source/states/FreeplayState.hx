package states;

import backend.WeekData;
import backend.Highscore;
import backend.Song;
import backend.SongChecker;
import backend.SongChecker.SongCheckReport;
import backend.SongChecker.SongCheckSeverity;
import backend.SongLoadMetrics;
import haxe.Timer;
import backend.AccuracyTools;
import objects.HealthIcon;
import objects.MusicPlayerPsych;
import options.GameplayChangersSubstate;
import substates.ResetScoreSubState;
import mobile.input.TouchScrollHandler;
import flixel.math.FlxMath;
import flixel.util.FlxDestroyUtil;
import openfl.utils.Assets;
#if (MODS_ALLOWED && sys)
import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;
#end
#if (MODS_ALLOWED && sys && !mobile)
import objects.ModImportOverlay;
#end
import haxe.Json;

class FreeplayState extends MusicBeatState
{
	var songs:Array<SongMetadataPsych> = [];

	var selector:FlxText;

	private static var curSelected:Int = 0;

	var lerpSelected:Float = 0;
	var curDifficulty:Int = -1;

	private static var lastDifficultyName:String = Difficulty.getDefault();

	var scoreBG:FlxSprite;
	var scoreText:FlxText;
	var diffText:FlxText;
	var lerpScore:Int = 0;
	var lerpRating:Float = 0;
	var intendedScore:Int = 0;
	var intendedRating:Float = 0;

	private var grpSongs:FlxTypedGroup<Alphabet>;
	private var curPlaying:Bool = false;

	private var iconArray:Array<HealthIcon> = [];

	var bg:FlxSprite;
	var intendedColor:Int;

	var missingTextBG:FlxSprite;
	var missingText:FlxText;

	var bottomString:String;
	var bottomText:FlxText;
	var bottomBG:FlxSprite;

	var player:MusicPlayerPsych;
	var freeplayTouchInputBlockTime:Float = 0;
	var touchHandler:TouchScrollHandler = new TouchScrollHandler();
	#if (MODS_ALLOWED && sys && !mobile)
	var modImportOverlay:ModImportOverlay = null;
	#end

	override function create()
	{
		persistentUpdate = true;
		PlayState.isStoryMode = false;
		WeekData.reloadWeekFiles(false);

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence
		DiscordClient.changePresence(Language.getPhrase('freeplay.presence', 'In the Menus'), null);
		#end

		final accept:String = (controls.mobileC) ? "A" : "ACCEPT";
		final reject:String = (controls.mobileC) ? "B" : "BACK";

		if (WeekData.weeksList.length < 1)
		{
			FlxTransitionableState.skipNextTransIn = true;
			persistentUpdate = false;
			MusicBeatState.switchStateFactory(() -> new states.ErrorState(Language.getPhrase('freeplay.errors.no_weeks',
				'NO WEEKS ADDED FOR FREEPLAY\n\nPress {1} to go to the Week Editor Menu.\nPress {2} to return to Main Menu.', [accept, reject]),
				function() MusicBeatState.switchStateFactory(() -> new states.editors.WeekEditorState(), states.editors.WeekEditorState),
				function() MusicBeatState.switchState(MainMenuStateSelector.create())), states.ErrorState);
			return;
		}

		for (i in 0...WeekData.weeksList.length)
		{
			if (weekIsLocked(WeekData.weeksList[i]))
				continue;

			var leWeek:WeekData = WeekData.weeksLoaded.get(WeekData.weeksList[i]);
			var leSongs:Array<String> = [];
			var leChars:Array<String> = [];

			for (j in 0...leWeek.songs.length)
			{
				leSongs.push(leWeek.songs[j][0]);
				leChars.push(leWeek.songs[j][1]);
			}

			WeekData.setDirectoryFromWeek(leWeek);
			for (song in leWeek.songs)
			{
				var colors:Array<Int> = song[2];
				if (colors == null || colors.length < 3)
				{
					colors = [146, 113, 253];
				}
				addSong(song[0], i, song[1], FlxColor.fromRGB(colors[0], colors[1], colors[2]));
			}
		}
		Mods.loadTopMod();

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);
		bg.screenCenter();

		grpSongs = new FlxTypedGroup<Alphabet>();
		add(grpSongs);

		for (i in 0...songs.length)
		{
			var songText:Alphabet = new Alphabet(90, 320, songs[i].songName, true);
			songText.targetY = i;
			grpSongs.add(songText);

			songText.scaleX = Math.min(1, 980 / songText.width);
			songText.snapToPosition();

			Mods.currentModDirectory = songs[i].folder;
			var icon:HealthIcon = new HealthIcon(songs[i].songCharacter);
			icon.sprTracker = songText;

			songText.visible = songText.active = songText.isMenuItem = false;
			icon.visible = icon.active = false;

			iconArray.push(icon);
			add(icon);
		}

		WeekData.setDirectoryFromWeek();

		scoreText = new FlxText(FlxG.width * 0.7, 5, 0, "", 32);
		scoreText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, RIGHT);

		scoreBG = new FlxSprite(scoreText.x - 6, 0).makeGraphic(1, 66, 0xFF000000);
		scoreBG.alpha = 0.6;
		add(scoreBG);

		diffText = new FlxText(scoreText.x, scoreText.y + 36, 0, "", 24);
		diffText.font = scoreText.font;
		add(diffText);

		add(scoreText);

		missingTextBG = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		missingTextBG.alpha = 0.6;
		missingTextBG.visible = false;
		add(missingTextBG);

		missingText = new FlxText(50, 0, FlxG.width - 100, '', 24);
		missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		missingText.scrollFactor.set();
		missingText.visible = false;
		add(missingText);

		if (curSelected >= songs.length)
			curSelected = 0;
		bg.color = songs[curSelected].color;
		intendedColor = bg.color;
		lerpSelected = curSelected;

		curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(lastDifficultyName)));

		final space:String = (controls.mobileC) ? "X" : "SPACE";
		final control:String = (controls.mobileC) ? "C" : "CTRL";
		final reset:String = (controls.mobileC) ? "Y" : "RESET";

		var leText:String = Language.getPhrase('freeplay.psych.tip', Language.getPhrase('freeplay_tip',
			'Press {1} to listen to the Song / Press {2} to open the Gameplay Changers Menu / Press {3} to Reset your Score and Accuracy.'),
			[space, control, reset]);
		#if (MODS_ALLOWED && sys && !mobile)
		leText += Language.getPhrase('freeplay.psych.desktop_mod_tip', ' / F5 reloads mods / drop a mod folder to import it.');
		#end
		bottomString = leText;

		var size:Int = 16;
		bottomText = new FlxText(5, 0, FlxG.width - 10, leText, size);
		bottomText.setFormat(Paths.font("vcr.ttf"), size, FlxColor.WHITE, CENTER);
		bottomText.wordWrap = true;
		bottomText.alignment = CENTER;
		bottomText.scrollFactor.set();

		var padding:Int = 8;
		bottomBG = new FlxSprite(0, 0).makeGraphic(FlxG.width, Std.int(bottomText.height + padding), 0xFF000000);
		bottomBG.alpha = 0.6;
		bottomBG.y = FlxG.height - bottomBG.height;
		bottomText.y = bottomBG.y + (bottomBG.height - bottomText.height) / 2;
		add(bottomBG);
		add(bottomText);

		player = new MusicPlayerPsych(this);
		add(player);

		changeSelection();
		updateTexts();

		addTouchPad('LEFT_FULL', 'A_B_C_X_Y_Z');
		addTouchPadCamera();
		if (touchPad != null)
			touchPad.updateTrackedButtons();
		freeplayTouchInputBlockTime = 0.12;
		super.create();

		#if (MODS_ALLOWED && sys && !mobile)
		FlxG.stage.window.onDropFile.add(onDropFile);
		#end
	}

	override function closeSubState()
	{
		changeSelection(0, false);
		persistentUpdate = true;
		super.closeSubState();
		removeTouchPad();
		addTouchPad('LEFT_FULL', 'A_B_C_X_Y_Z');
		addTouchPadCamera();
		if (touchPad != null)
			touchPad.updateTrackedButtons();
		freeplayTouchInputBlockTime = 0.12;
	}

	inline function touchActionReleased(button:Dynamic):Bool
	{
		return freeplayTouchInputBlockTime <= 0 && button != null && button.justReleased;
	}

	public function addSong(songName:String, weekNum:Int, songCharacter:String, color:Int)
	{
		songs.push(new SongMetadataPsych(songName, weekNum, songCharacter, color));
	}

	function weekIsLocked(name:String):Bool
	{
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		return (!leWeek.startUnlocked
			&& leWeek.weekBefore.length > 0
			&& (!StoryMenuState.weekCompleted.exists(leWeek.weekBefore) || !StoryMenuState.weekCompleted.get(leWeek.weekBefore)));
	}

	var instPlaying:Int = -1;

	public static var vocals:FlxSound = null;
	public static var opponentVocals:FlxSound = null;

	var holdTime:Float = 0;

	var stopMusicPlay:Bool = false;

	override function update(elapsed:Float)
	{
		#if (MODS_ALLOWED && sys && !mobile)
		if (modImportOverlay != null)
		{
			super.update(elapsed);
			updateModImport();
			return;
		}
		#end
		if (freeplayTouchInputBlockTime > 0)
			freeplayTouchInputBlockTime -= elapsed;

		if (songs.length < 1)
			return;

		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * elapsed;

		lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 24)));
		lerpRating = FlxMath.lerp(intendedRating, lerpRating, Math.exp(-elapsed * 12));

		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;
		if (Math.abs(lerpRating - intendedRating) <= 0.01)
			lerpRating = intendedRating;


		var shiftMult:Int = 1;
		if ((FlxG.keys.pressed.SHIFT || touchPad.buttonZ.justPressed) && !player.playingMusic)
			shiftMult = 3;

		if (!player.playingMusic)
		{
			#if (MODS_ALLOWED && sys && !mobile)
			if (FlxG.keys.justPressed.F5)
			{
				reloadModsFromFreeplay();
				return;
			}
			#end

			scoreText.text = Language.getPhrase('freeplay.score.personal_best', 'PERSONAL BEST: {1} ({2})',
				[lerpScore, AccuracyTools.format(lerpRating)]);
			positionHighscore();

			if (songs.length > 1)
			{
				if (FlxG.keys.justPressed.HOME)
				{
					curSelected = 0;
					changeSelection();
					holdTime = 0;
				}
				else if (FlxG.keys.justPressed.END)
				{
					curSelected = songs.length - 1;
					changeSelection();
					holdTime = 0;
				}
				if (controls.UI_UP_P || touchPad.buttonUp.justPressed)
				{
					changeSelection(-shiftMult);
					holdTime = 0;
				}
				if (controls.UI_DOWN_P || touchPad.buttonDown.justPressed)
				{
					changeSelection(shiftMult);
					holdTime = 0;
				}

				if (controls.UI_DOWN || controls.UI_UP || touchPad.buttonUp.pressed || touchPad.buttonDown.pressed)
				{
					var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
					holdTime += elapsed;
					var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);

					if (holdTime > 0.5 && checkNewHold - checkLastHold > 0)
						changeSelection((checkNewHold - checkLastHold) * ((controls.UI_UP || touchPad.buttonUp.pressed) ? -shiftMult : shiftMult));
				}

				if (FlxG.mouse.wheel != 0)
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.2);
					changeSelection(-shiftMult * FlxG.mouse.wheel, false);
				}
			}

			if (controls.UI_LEFT_P || touchPad.buttonLeft.justPressed)
			{
				changeDiff(-1);
				_updateSongLastDifficulty();
			}
			else if (controls.UI_RIGHT_P || touchPad.buttonRight.justPressed)
			{
				changeDiff(1);
				_updateSongLastDifficulty();
			}
		}

		if (controls.BACK || touchPad.buttonB.justPressed #if android || FlxG.android.justReleased.BACK #end)
		{
			if (player.playingMusic)
			{
				FlxG.sound.music.stop();
				destroyFreeplayVocals();
				FlxG.sound.music.volume = 0;
				instPlaying = -1;

				player.playingMusic = false;
				player.switchPlayMusic();

				FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
				FlxTween.tween(FlxG.sound.music, {volume: 1}, 1);
			}
			else
			{
				persistentUpdate = false;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				MusicBeatState.switchState(MainMenuStateSelector.create());
			}
		}

		if ((FlxG.keys.justPressed.CONTROL || touchPad.buttonC.justPressed) && !player.playingMusic)
		{
			persistentUpdate = false;
			openSubState(backend.ScriptableSubstate.tryCreate('options.GameplayChangersSubstate', new GameplayChangersSubstate()));
			removeTouchPad();
		}
		else if (FlxG.keys.justPressed.SPACE || touchPad.buttonX.justPressed)
		{
			if (instPlaying != curSelected && !player.playingMusic)
			{
				destroyFreeplayVocals();
				FlxG.sound.music.volume = 0;

				Mods.currentModDirectory = songs[curSelected].folder;
				var poop:String = Highscore.formatSong(songs[curSelected].songName.toLowerCase(), curDifficulty);
				if (!loadChartWithChecker(poop, songs[curSelected].songName.toLowerCase()))
				{
					updateTexts(elapsed);
					super.update(elapsed);
					return;
				}
				if (PlayState.SONG.needsVoices)
				{
					vocals = new FlxSound();
					try
					{
						var playerVocals:String = getVocalFromCharacter(PlayState.SONG.player1);
						var loadedVocals = Paths.chartVoices(PlayState.SONG, true, (playerVocals != null && playerVocals.length > 0) ? playerVocals : 'Player');
						if (loadedVocals == null && PlayState.SONG.playerVocalsSuffix == null)
							loadedVocals = Paths.voices(PlayState.SONG.song);

						if (loadedVocals != null && loadedVocals.length > 0)
						{
							vocals.load(loadedVocals);
							FlxG.sound.list.add(vocals);
							vocals.persist = vocals.looped = true;
							vocals.volume = 0.8;
							vocals.play();
							vocals.pause();
						}
						else
							vocals = FlxDestroyUtil.destroy(vocals);
					}
					catch (e:Dynamic)
					{
						vocals = FlxDestroyUtil.destroy(vocals);
					}

					opponentVocals = new FlxSound();
					try
					{
						var oppVocals:String = getVocalFromCharacter(PlayState.SONG.player2);
						var loadedVocals = Paths.chartVoices(PlayState.SONG, false, (oppVocals != null && oppVocals.length > 0) ? oppVocals : 'Opponent');

						if (loadedVocals != null && loadedVocals.length > 0)
						{
							opponentVocals.load(loadedVocals);
							FlxG.sound.list.add(opponentVocals);
							opponentVocals.persist = opponentVocals.looped = true;
							opponentVocals.volume = 0.8;
							opponentVocals.play();
							opponentVocals.pause();
						}
						else
							opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
					}
					catch (e:Dynamic)
					{
						opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
					}
				}

				FlxG.sound.playMusic(Paths.chartInst(PlayState.SONG), 0.8);
				FlxG.sound.music.pause();
				instPlaying = curSelected;

				player.playingMusic = true;
				player.curTime = 0;
				player.switchPlayMusic();
				player.pauseOrResume(true);
			}
			else if (instPlaying == curSelected && player.playingMusic)
			{
				player.pauseOrResume(!player.playing);
			}
		}
		else if ((controls.ACCEPT || touchPad.buttonA.justPressed) && !player.playingMusic)
		{
			persistentUpdate = false;

			var songLowercase:String = Paths.formatToSongPath(songs[curSelected].songName);
			var poop:String = Highscore.formatSong(songLowercase, curDifficulty);

			if (!loadChartWithChecker(poop, songLowercase))
			{
				persistentUpdate = true;
				updateTexts(elapsed);
				super.update(elapsed);
				return;
			}
			PlayState.isStoryMode = false;
			PlayState.storyDifficulty = curDifficulty;
			trace('CURRENT WEEK: ' + WeekData.getWeekFileName());
			@:privateAccess
			if (PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
			{
				trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
				Paths.freeGraphicsFromMemory();
			}
			LoadingState.returnState = FreeplayStateSelector.create();
			LoadingState.prepareToSong();
			LoadingState.loadAndSwitchState(new PlayState());
			#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
			stopMusicPlay = true;

			destroyFreeplayVocals();
			#if (MODS_ALLOWED && DISCORD_ALLOWED)
			DiscordClient.loadModRPC();
			#end
		}
		else if ((controls.RESET || touchPad.buttonY.justPressed) && !player.playingMusic)
		{
			persistentUpdate = false;
			openSubState(new ResetScoreSubState(songs[curSelected].songName, curDifficulty, songs[curSelected].songCharacter));
			removeTouchPad();
			FlxG.sound.play(Paths.sound('scrollMenu'));
		}

		updateTexts(elapsed);
		super.update(elapsed);
	}

	function loadChartWithChecker(chartName:String, songFolder:String):Bool
	{
		var checkerStarted:Float = Timer.stamp();
		var report:SongCheckReport = SongChecker.inspectRequest(chartName, songFolder);
		if (!report.hasErrors)
		{
			try
			{
				var song = Song.loadFromJson(chartName, songFolder);
				SongChecker.inspectSong(report, song);
			}
			catch (e:Dynamic)
			{
				report.add(SongCheckSeverity.ERROR, 'chart-load-exception',
					Language.getPhrase('freeplay.errors.chart_load_exception', 'Unexpected error while loading the chart: {1}', [Std.string(e)]), report.chartPath);
			}
		}
		SongLoadMetrics.recordChecker((Timer.stamp() - checkerStarted) * 1000 - SongLoadMetrics.chartMs);

		if (report.hasErrors)
		{
			PlayState.SONG = null; // Never leak the previously selected chart into PlayState.
			missingText.text = report.displayText();
			missingText.screenCenter(Y);
			missingText.visible = true;
			missingTextBG.visible = true;
			FlxG.sound.play(Paths.sound('cancelMenu'));
			trace(report.displayText(100));
			return false;
		}

		if (report.issues.length > 0)
			trace(report.displayText(100));
		return true;
	}

	function getVocalFromCharacter(char:String)
	{
		try
		{
			var path:String = Paths.getPath('characters/$char.json', TEXT);
			#if MODS_ALLOWED
			var character:Dynamic = Json.parse(File.getContent(path));
			#else
			var character:Dynamic = Json.parse(Assets.getText(path));
			#end
			return character.vocals_file;
		}
		catch (e:Dynamic)
		{
		}
		return null;
	}

	public static function destroyFreeplayVocals()
	{
		if (vocals != null)
			vocals.stop();
		vocals = FlxDestroyUtil.destroy(vocals);

		if (opponentVocals != null)
			opponentVocals.stop();
		opponentVocals = FlxDestroyUtil.destroy(opponentVocals);
	}

	function changeDiff(change:Int = 0)
	{
		if (player.playingMusic)
			return;

		curDifficulty = FlxMath.wrap(curDifficulty + change, 0, Difficulty.list.length - 1);
		#if !switch
		intendedScore = Highscore.getScore(songs[curSelected].songName, curDifficulty);
		intendedRating = Highscore.getRating(songs[curSelected].songName, curDifficulty);
		#end

		lastDifficultyName = Difficulty.getString(curDifficulty, false);
		var displayDiff:String = Difficulty.getString(curDifficulty);
		if (Difficulty.list.length > 1)
			diffText.text = '< ' + displayDiff.toUpperCase() + ' >';
		else
			diffText.text = displayDiff.toUpperCase();

		positionHighscore();
		missingText.visible = false;
		missingTextBG.visible = false;
	}

	function getTouchSongAt(x:Float, y:Float):Int
	{
		for (index => item in grpSongs.members)
			if (item != null && item.visible && x >= 0 && x <= FlxG.width
				&& y >= item.y - 16 && y <= item.y + Math.max(item.height, 64) + 16)
				return index;
		return TouchScrollHandler.NO_TARGET;
	}

	function changeSelection(change:Int = 0, playSound:Bool = true)
	{
		if (player.playingMusic)
			return;

		curSelected = FlxMath.wrap(curSelected + change, 0, songs.length - 1);
		_updateSongLastDifficulty();
		if (playSound)
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		var newColor:Int = songs[curSelected].color;
		if (newColor != intendedColor)
		{
			intendedColor = newColor;
			FlxTween.cancelTweensOf(bg);
			FlxTween.color(bg, 1, bg.color, intendedColor);
		}

		for (num => item in grpSongs.members)
		{
			var icon:HealthIcon = iconArray[num];
			item.alpha = 0.6;
			icon.alpha = 0.6;
			if (item.targetY == curSelected)
			{
				item.alpha = 1;
				icon.alpha = 1;
			}
		}

		Mods.currentModDirectory = songs[curSelected].folder;
		PlayState.storyWeek = songs[curSelected].week;
		Difficulty.loadForSong(songs[curSelected].songName);

		var savedDiff:String = songs[curSelected].lastDifficulty;
		var lastDiff:Int = Difficulty.list.indexOf(lastDifficultyName);
		if (savedDiff != null && Difficulty.list.contains(savedDiff))
			curDifficulty = Math.round(Math.max(0, Difficulty.list.indexOf(savedDiff)));
		else if (lastDiff > -1)
			curDifficulty = lastDiff;
		else if (Difficulty.list.contains(Difficulty.getDefault()))
			curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(Difficulty.getDefault())));
		else
			curDifficulty = 0;

		changeDiff();
		_updateSongLastDifficulty();
	}

	inline private function _updateSongLastDifficulty()
		songs[curSelected].lastDifficulty = Difficulty.getString(curDifficulty, false);

	private function positionHighscore()
	{
		scoreText.x = FlxG.width - scoreText.width - 6;
		scoreBG.scale.x = FlxG.width - scoreText.x + 6;
		scoreBG.x = FlxG.width - (scoreBG.scale.x / 2);
		diffText.x = Std.int(scoreBG.x + (scoreBG.width / 2));
		diffText.x -= diffText.width / 2;
	}

	var _drawDistance:Int = 4;
	var _lastVisibles:Array<Int> = [];

	public function updateTexts(elapsed:Float = 0.0)
	{
		lerpSelected = FlxMath.lerp(curSelected, lerpSelected, Math.exp(-elapsed * 9.6));
		var min:Int = Math.round(Math.max(0, Math.min(songs.length, lerpSelected - _drawDistance)));
		var max:Int = Math.round(Math.max(0, Math.min(songs.length, lerpSelected + _drawDistance)));
		for (i in _lastVisibles)
		{
			if (i < min || i >= max)
			{
				grpSongs.members[i].visible = grpSongs.members[i].active = false;
				iconArray[i].visible = iconArray[i].active = false;
			}
		}
		_lastVisibles.resize(0);

		for (i in min...max)
		{
			var item:Alphabet = grpSongs.members[i];
			if (!item.visible || !item.active)
				item.visible = item.active = true;
			item.x = ((item.targetY - lerpSelected) * item.distancePerItem.x) + item.startPosition.x;
			item.y = ((item.targetY - lerpSelected) * 1.3 * item.distancePerItem.y) + item.startPosition.y;

			var icon:HealthIcon = iconArray[i];
			if (!icon.visible || !icon.active)
				icon.visible = icon.active = true;
			_lastVisibles.push(i);
		}
	}

	#if (MODS_ALLOWED && sys && !mobile)
	function reloadModsFromFreeplay():Void
	{
		FlxG.sound.play(Paths.sound('scrollMenu'));
		#if HSCRIPT_ALLOWED
		scripting.ScriptRegistry.dispose();
		#end
		Mods.updateModList();
		WeekData.reloadWeekFiles(false);
		Mods.loadTopMod();
		persistentUpdate = false;
		MusicBeatState.switchState(FreeplayStateSelector.create());
	}

	function updateModImport():Void
	{
		if (!modImportOverlay.finished)
			return;
		if (modImportOverlay.succeeded)
		{
			modImportOverlay = null;
			reloadModsFromFreeplay();
			return;
		}
		if (controls.ACCEPT || controls.BACK)
		{
			remove(modImportOverlay, true);
			modImportOverlay.destroy();
			modImportOverlay = null;
		}
	}

	function importDroppedModFolder(path:String):Void
	{
		if (modImportOverlay != null || path == null || path.length < 1 || !FileSystem.exists(path) || !FileSystem.isDirectory(path))
			return;

		while (path.length > 1 && (path.endsWith('/') || path.endsWith('\\')))
			path = path.substr(0, path.length - 1);
		var folderName:String = Path.withoutDirectory(path);
		if (folderName == null || folderName.length < 1)
			return;

		modImportOverlay = new ModImportOverlay(path, Paths.mods(folderName), folderName);
		add(modImportOverlay);
	}

	function onDropFile(path:String):Void
	{
		if (modImportOverlay != null || (player != null && player.playingMusic))
			return;
		importDroppedModFolder(path);
	}
	#end

	override function destroy():Void
	{
		#if (MODS_ALLOWED && sys && !mobile)
		if (FlxG.stage != null && FlxG.stage.window != null)
			FlxG.stage.window.onDropFile.remove(onDropFile);
		#end

		super.destroy();

		FlxG.autoPause = ClientPrefs.data.autoPause;
		if (!stopMusicPlay && (FlxG.sound.music == null || !FlxG.sound.music.playing))
			FlxG.sound.playMusic(Paths.music('freakyMenu'));
	}
}

class SongMetadataPsych
{
	public var songName:String = "";
	public var week:Int = 0;
	public var songCharacter:String = "";
	public var color:Int = -7179779;
	public var folder:String = "";
	public var lastDifficulty:String = null;

	public function new(song:String, week:Int, songCharacter:String, color:Int)
	{
		this.songName = song;
		this.week = week;
		this.songCharacter = songCharacter;
		this.color = color;
		this.folder = Mods.currentModDirectory;
		if (this.folder == null)
			this.folder = '';
	}
}

