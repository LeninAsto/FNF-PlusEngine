package states;

import backend.Highscore;
import backend.StageData;
import backend.WeekData;
import backend.Song;
import backend.SongLoadPlan;
import backend.SongLoadMetrics;
import backend.Rating;
import backend.AccuracyTools;
import backend.AudioTempo;
import backend.BotplayCPU;

import flixel.FlxBasic;
import flixel.FlxObject;
import flixel.FlxSubState;
import flixel.util.FlxSort;
import flixel.util.FlxStringUtil;
import flixel.util.FlxSave;
import flixel.graphics.FlxGraphic;
import flixel.input.keyboard.FlxKey;
import flixel.animation.FlxAnimationController;
import lime.utils.Assets;
import openfl.utils.Assets as OpenFlAssets;
import openfl.events.KeyboardEvent;
import haxe.Json;

import cutscenes.DialogueBoxPsych;

import states.StoryMenuState;
import states.FreeplayState;
import states.editors.ChartingState;
import states.editors.CharacterEditorState;
import states.play.BreakTimerHud;
import states.play.HealthIconHud;
import states.play.HudSafeZone;
import states.play.JudgementCounter;
import states.play.NoteSplashHelper;
import states.play.PlayModes;
import states.play.RatingNames;
import mobile.backend.MobileScaleMode;
#if windows
import states.play.WindowBorderPulse;
#end

import substates.PauseSubState;
import substates.GameOverSubstate;

#if !flash
import openfl.filters.ShaderFilter;
#end

import shaders.ErrorHandledShader;

import objects.VideoSprite;
import objects.Note.EventNote;
import objects.*;
import objects.StrumLine.StrumLineType;
import states.stages.*;
import states.stages.objects.*;

#if MODCHART_ALLOWED
import modchart.theoh.Manager;
#end

#if LUA_ALLOWED
import psychlua.*;
import psychlua.backend.*;
#else
import psychlua.backend.LuaUtils;
import psychlua.backend.HScript;
#end

#if HSCRIPT_ALLOWED
import psychlua.backend.HScript.HScriptInfos;
import crowplexus.iris.Iris;
import crowplexus.hscript.Expr.Error as IrisError;
import crowplexus.hscript.Printer;
#end

/**
 * This is where all the Gameplay stuff happens and is managed
 *
 * here's some useful tips if you are making a mod in source:
 *
 * If you want to add your stage to the game, copy states/stages/Template.hx,
 * and put your stage code there, then, on PlayState, search for
 * "switch (curStage)", and add your stage to that list.
 *
 * If you want to code Events, you can either code it on a Stage file or on PlayState, if you're doing the latter, search for:
 *
 * "function eventPushed" - Only called *one time* when the game loads, use it for precaching events that use the same assets, no matter the values
 * "function eventPushedUnique" - Called one time per event, use it for precaching events that uses different assets based on its values
 * "function eventEarlyTrigger" - Used for making your event start a few MILLISECONDS earlier
 * "function triggerEvent" - Called when the song hits your event's timestamp, this is probably what you were looking for
**/
class PlayState extends MusicBeatState
{
	public static var STRUM_X = 42;
	public static var STRUM_X_MIDDLESCROLL = -278;

	public static var ratingStuff:Array<Dynamic> = [
		['You Suck!', 0.2],
		['Shit', 0.4],
		['Bad', 0.5],
		['Bruh', 0.6],
		['Meh', 0.69],
		['Nice', 0.7],
		['Good', 0.8],
		['Great', 0.9],
		['Sick!', 1],
		['Perfect!!', 1]
	];

	public static function getRatingStuff():Array<Dynamic>
		return RatingNames.list();

	//event variables
	private var isCameraOnForcedPos:Bool = false;
	#if EXTRA_CONTENT
	private var funkinStageZoom:Float = 1;
	private var funkinZoomTween:FlxTween;
	private var funkinFocusTween:FlxTween;
	#end

	public var boyfriendMap:Map<String, Character> = new Map<String, Character>();
	public var dadMap:Map<String, Character> = new Map<String, Character>();
	public var gfMap:Map<String, Character> = new Map<String, Character>();

	#if HSCRIPT_ALLOWED
	public var hscriptArray:Array<HScript> = [];
	#end

	public var BF_X:Float = 770;
	public var BF_Y:Float = 100;
	public var DAD_X:Float = 100;
	public var DAD_Y:Float = 100;
	public var GF_X:Float = 400;
	public var GF_Y:Float = 130;

	public var songSpeedTween:FlxTween;
	public var songSpeed(default, set):Float = 1;
	public var songSpeedType:String = "multiplicative";
	public var noteKillOffset:Float = 350;

	public var playbackRate(default, set):Float = 1;

	public var boyfriendGroup:FlxSpriteGroup;
	public var dadGroup:FlxSpriteGroup;
	public var gfGroup:FlxSpriteGroup;
	public static var curStage:String = '';
	public static var stageUI(default, set):String = "normal";
	public static var uiPrefix:String = "";
	public static var uiPostfix:String = "";
	public static var temporaryStageUI:String = null;
	public static var isPixelStage(get, never):Bool;

	@:noCompletion
	static function set_stageUI(value:String):String
	{
		uiPrefix = uiPostfix = "";
		if (value != "normal")
		{
			Paths.setUIPath(value);
			uiPrefix = Paths.getUIPrefix();
			uiPostfix = Paths.uiSuffix;
		}
		else
			Paths.resetUIPath();
		return stageUI = value;
	}

	@:noCompletion
	static function get_isPixelStage():Bool
		return stageUI == "pixel" || stageUI.endsWith("-pixel");

	public static var SONG:SwagSong = null;
	public static var isStoryMode:Bool = false;
	public static var storyWeek:Int = 0;
	public static var storyPlaylist:Array<String> = [];
	public static var storyDifficulty:Int = 1;
	public static var returnToScriptedState:String = null;

	public var spawnTime:Float = 2000;

	public var inst:FlxSound;
	public var vocals:FlxSound;
	public var opponentVocals:FlxSound;

	public var dad:Character = null;
	public var gf:Character = null;
	public var boyfriend:Character = null;

	public var notes:FlxTypedGroup<Note>;
	public var unspawnNotes:Array<Note> = [];
	private var denseChartQueue:Bool = false;
	private var unspawnNoteCursor:Int = 0;
	private var densePlanCursor:Int = 0;
	private var denseMemoryGuardTripped:Bool = false;
	private var denseMemoryGuardTimer:Float = 0;
	private var denseLoadPlan:SongLoadPlan = null;
	private var denseHitVisualsThisFrame:Int = 0;
	private var denseRatingPending:Bool = false;
	private var denseRatingHadMiss:Bool = false;
	private var denseNotesSortedThisFrame:Bool = false;
	private var denseVersionBopThisFrame:Bool = false;
	public var eventNotes:Array<EventNote> = [];

	public var camFollow:FlxObject;
	private static var prevCamFollow:FlxObject;

	public var strumLineNotes:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var opponentStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var playerStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	/** Flat compatibility group for Lua. It is indexed, but never added to the state. */
	public var extraStrums:FlxTypedGroup<StrumNote> = new FlxTypedGroup<StrumNote>();
	public var strumLines:Array<StrumLine> = [];
	/** Runtime-only visual lanes created from Lua. They never own chart notes or input. */
	var luaVisualStrumLines:Map<String, Bool> = new Map();
	public var grpNoteSplashes:FlxTypedGroup<NoteSplash> = new FlxTypedGroup<NoteSplash>();
	public var grpHoldSplashes:FlxTypedGroup<SustainSplash> = new FlxTypedGroup<SustainSplash>();

	#if LUA_ALLOWED
	public var modchartTweens:Map<String, FlxTween> = new Map<String, FlxTween>();
	public var modchartSprites:Map<String, FlxSprite> = new Map<String, FlxSprite>();
	public var modchartTexts:Map<String, FlxText> = new Map<String, FlxText>();
	#end

	public var camZooming:Bool = false;
	public var camZoomingMult:Float = 1;
	public var camZoomingDecay:Float = 1;
	public var cameraBopEnabled:Bool = false;
	public var cameraBopFrequency:Float = 1;
	public var cameraBopIntensity:Float = 1;
	public var windowResizedByScript:Bool = false;
	public var keyViewer:objects.KeyViewer;
	#if MODCHART_ALLOWED
	public var playfieldRenderer:modchart.zoros.PlayfieldRenderer;
	#end
	public var modchartManagerEnabled:Bool = true;
	public var modchartControlsStrumRender:Bool = true;
	#if MODCHART_ALLOWED
	var mcDbgTxt:FlxText = null;
	var mcDbgOn:Bool = false;
	var mcDbgTime:Float = 0;
	var mcDbgSamples:Int = 0;
	var mcDbgFps:Float = 0;
	var mcDbgTick:Float = 0;
	var mcDbgRenderer:String = 'OpenFL - OpenGL Unknown';
	var mcInitCb:Void->Void = null;
	var mcInitDone:Bool = false;
	#end
	private var curSong:String = "";

	public var gfSpeed:Int = 1;
	public var health(default, set):Float = 1;
	private var smoothBugHealth:Float = 1;
	public var combo:Int = 0;

	public var healthBar:Bar;
	public var timeBar:Bar;
	var songPercent:Float = 0;

	public var ratingsData:Array<Rating> = Rating.loadDefault();

	private var generatedMusic:Bool = false;
	public var endingSong:Bool = false;
	public var startingSong:Bool = false;
	private var updateTime:Bool = true;
	public static var changedDifficulty:Bool = false;
	public static var chartingMode:Bool = false;

	//Gameplay settings
	public var healthGain:Float = 1;
	public var healthLoss:Float = 1;

	public var guitarHeroSustains:Bool = false;
	public var instakillOnMiss:Bool = false;
	public var cpuControlled:Bool = false;
	public var practiceMode:Bool = false;
	public var perfectMode(get, never):Bool;
	public var noDropPenalty(get, never):Bool;
	public var opponentDrain(get, never):Bool;
	public var pressMissDamage:Float = 0.05;
	var modes:PlayModes = new PlayModes();

	public var botplaySine:Float = 0;
	public var botplayTxt:FlxText;
	var botplayCPU:BotplayCPU;
	var cachedBotplayLabel:String;
	var displayedDefaultBotplayLabel:String;
	var botplayLabelRevision:Int = -1;
	var botplayLabelPerfect:Bool;
	var botplayLabelCpu:Bool;
	var botplayLabelPractice:Bool;
	var botplayLabelCpuMode:Bool;
	var botplayLabelProfile:String;
	var hitTimes:Array<{time:Float, count:Int}> = [];
	var msTxt:FlxText;
	var msTween:FlxTween;
	var msDropTween:FlxTween;

	public var iconP1:HealthIcon;
	public var iconP2:HealthIcon;
	public var iconGF:HealthIcon;

	public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
	public var camOther:FlxCamera;
	public var luaTpadCam:FlxCamera;
	public var cameraSpeed:Float = 1;

	public var songScore:Int = 0;
	public var songHits:Int = 0;
	public var songMisses:Int = 0;
	public var maxCombo:Int = 0;
	public var totalNotes:Int = 0;
	var bonusLimit:Float = AccuracyTools.BONUS_MAX;
	var bonusLocked:Bool = false;
	public var scoreTxt:FlxText;
	public var judgementCounter:JudgementCounter;
	var timeTxt:FlxText;
	var formattedTimeSeconds:Int = -1;
	var formattedTimeText:String = '';
	var timeTween:FlxTween;
	var scoreTxtTween:FlxTween;
	var endCountdownText:FlxText = null;
	var endCountdownTween:FlxTween = null;
	var lastEndCountdown:Int = -1;
	var iconTurn:Float = 10;
	var lyricText:FlxText;
	var lyricTween:FlxTween;
	var lyricBackground:FlxSprite;
	var lyricBackgroundTween:FlxTween;
	var lyricGroup:FlxSpriteGroup;
	var versionText:FlxText;
	var verTween:FlxTween;
	var languageRevision:Int = -1;
	var gfIconSide:String = '';
	var gfIconSwapOnSing:Bool = false;

	public static var campaignScore:Int = 0;
	public static var campaignMisses:Int = 0;
	public static var campaignPeaks:Int = 0;
	public static var campaignSicks:Int = 0;
	public static var campaignGoods:Int = 0;
	public static var campaignBads:Int = 0;
	public static var campaignShits:Int = 0;
	public static var campaignMaxCombo:Int = 0;
	public static var campaignTotalNotes:Int = 0;
	public static var campaignSongsPlayed:Array<String> = [];
	public static var campaignAccuracySum:Float = 0;
	public static var campaignSongsCount:Int = 0;
	public static var seenCutscene:Bool = false;
	public static var deathCounter:Int = 0;

	public var defaultCamZoom:Float = 1.05;

	// how big to stretch the pixel art assets
	public static var daPixelZoom:Float = 6;
	private var singAnimations:Array<String> = ['singLEFT', 'singDOWN', 'singUP', 'singRIGHT'];

	public var inCutscene:Bool = false;
	public var skipCountdown:Bool = false;
	var songLength:Float = 0;

	public var boyfriendCameraOffset:Array<Float> = null;
	public var opponentCameraOffset:Array<Float> = null;
	public var girlfriendCameraOffset:Array<Float> = null;

	#if DISCORD_ALLOWED
	// Discord RPC variables
	var storyDifficultyText:String = "";
	var detailsText:String = "";
	var detailsPausedText:String = "";
	#end

	//Achievement shit
	var keysPressed:Array<Int> = [];
	var boyfriendIdleTime:Float = 0.0;
	var boyfriendIdled:Bool = false;

	// Lua shit
	public static var instance:PlayState;
	public var initialMiddleScroll(default, null):Bool = false;
	public var initialDownScroll(default, null):Bool = false;
	public var strumLayoutMiddleScroll(default, null):Bool = false;
	#if LUA_ALLOWED public var luaArray:Array<FunkinLua> = []; #end

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	private var luaDebugGroup:FlxTypedGroup<psychlua.backend.DebugLuaText>;
	#end
	public var introSoundsSuffix:String = '';

	// Less laggy controls
	private var keysArray:Array<String>;
	public var songName:String;

	// Callbacks for stages
	public var startCallback:Void->Void = null;
	public var endCallback:Void->Void = null;

	private var shutdownThread:Bool = false;
	private var songSyncLastTime:Float = -1;
	private var songSyncLastAudio:Float = -1;
	private var songSyncLastChannel:openfl.media.SoundChannel;
	public var pausedAfterStall(default, null):Bool = false;

	private static var _lastLoadedModDirectory:String = '';
	public static var nextReloadAll:Bool = false;

	public var luaTouchPad:TouchPad;
	var gameplayStateGuard:backend.GameplayStateGuard;
	var gameplayViewport:backend.ModGameplayViewport;

	public var originalSplashAlpha(default, null):Float;
	#if LUA_ALLOWED
	public var luaVideoRequest:Null<String>;
	public var deduplicateLuaVideo:Bool = false;
	#end

	override public function create()
	{
		initialMiddleScroll = ClientPrefs.data.middleScroll;
		initialDownScroll = ClientPrefs.data.downScroll;
		strumLayoutMiddleScroll = initialMiddleScroll;
		gameplayStateGuard = new backend.GameplayStateGuard();
		gameplayViewport = backend.ModGameplayViewport.forCurrentMod(backend.Song.loadedSongName);
		originalSplashAlpha = ClientPrefs.data.splashAlpha;
		_lastLoadedModDirectory = Mods.currentModDirectory;
		NoteSplash.clearCache();
		Paths.clearStoredMemory();
		if(nextReloadAll)
		{
			#if MODS_ALLOWED
			Mods.updateModList();
			Mods.pushGlobalMods();
			#end
			#if HSCRIPT_ALLOWED
			scripting.ScriptRegistry.dispose();
			#end
			Paths.clearUnusedMemory();
			Language.reloadPhrases();
		}
		nextReloadAll = false;

		startCallback = startCountdown;
		endCallback = endSong;

		// for lua
		instance = this;

		PauseSubState.songName = null; //Reset to default
		playbackRate = ClientPrefs.getGameplaySetting('songspeed');

		keysArray = [
			'note_left',
			'note_down',
			'note_up',
			'note_right'
		];

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();

		// Gameplay settings
		healthGain = ClientPrefs.getGameplaySetting('healthgain');
		healthLoss = ClientPrefs.getGameplaySetting('healthloss');
		instakillOnMiss = ClientPrefs.getGameplaySetting('instakill');
		practiceMode = ClientPrefs.getGameplaySetting('practice');
		cpuControlled = ClientPrefs.getGameplaySetting('botplay');
		modes.load();
		guitarHeroSustains = ClientPrefs.data.guitarHeroSustains;
		showRating = ClientPrefs.data.showRating;
		showCombo = ClientPrefs.data.showCombo;
		showComboNum = ClientPrefs.data.showComboNum;

		if (perfectMode)
		{
			practiceMode = false;
			instakillOnMiss = true;
		}

		// var gameCam:FlxCamera = FlxG.camera;
		camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camOther = new FlxCamera();
		camHUD.zoom = ClientPrefs.data.cameraHudZoom;
		camOther.zoom = ClientPrefs.data.cameraOtherZoom;
		luaTpadCam = new FlxCamera();
		camHUD.bgColor.alpha = 0;
		camOther.bgColor.alpha = 0;
		luaTpadCam.bgColor.alpha = 0;

		FlxG.cameras.add(camHUD, false);
		FlxG.cameras.add(camOther, false);
		FlxG.cameras.add(luaTpadCam, false);

		persistentUpdate = true;
		persistentDraw = true;

		var timingEvents:Array<Dynamic> = null;
		if (Conductor.preciseBPM(SONG))
		{
			try {
				var timingChart = Song.getEventsChart(Paths.formatToSongPath(SONG.song));
				if (timingChart != null) timingEvents = timingChart.events;
			} catch (e:Dynamic) trace('Failed to load BPM events: $e');
		}
		Conductor.mapBPMChanges(SONG, timingEvents);
		Conductor.bpm = SONG.bpm;

		#if DISCORD_ALLOWED
		// String that contains the mode defined here so it isn't necessary to call changePresence for each mode
		storyDifficultyText = Difficulty.getString();

		if (isStoryMode)
			detailsText = Language.getPhrase('playstate.presence.story', 'Story Mode: {1}', [WeekData.getCurrentWeek().weekName]);
		else
			detailsText = Language.getPhrase('playstate.presence.freeplay', 'Freeplay');

		// String for when the game is paused
		detailsPausedText = Language.getPhrase('playstate.presence.paused', 'Paused - {1}', [detailsText]);
		#end

		GameOverSubstate.resetVariables();
		songName = Paths.formatToSongPath(SONG.song);
		if(SONG.stage == null || SONG.stage.length < 1)
			SONG.stage = StageData.vanillaSongStage(Paths.formatToSongPath(Song.loadedSongName));

		curStage = SONG.stage;

		var stageData:StageFile = StageData.getStageFile(curStage);
		defaultCamZoom = stageData.defaultZoom;
		#if EXTRA_CONTENT
		funkinStageZoom = defaultCamZoom;
		#end

		stageUI = "normal";
		if (stageData.stageUI != null && stageData.stageUI.trim().length > 0)
			stageUI = stageData.stageUI;
		else if (stageData.isPixelStage == true) //Backward compatibility
			stageUI = "pixel";

		BF_X = stageData.boyfriend[0];
		BF_Y = stageData.boyfriend[1];
		GF_X = stageData.girlfriend[0];
		GF_Y = stageData.girlfriend[1];
		DAD_X = stageData.opponent[0];
		DAD_Y = stageData.opponent[1];

		if(stageData.camera_speed != null)
			cameraSpeed = stageData.camera_speed;

		boyfriendCameraOffset = stageData.camera_boyfriend;
		if(boyfriendCameraOffset == null) //Fucks sake should have done it since the start :rolling_eyes:
			boyfriendCameraOffset = [0, 0];

		opponentCameraOffset = stageData.camera_opponent;
		if(opponentCameraOffset == null)
			opponentCameraOffset = [0, 0];

		girlfriendCameraOffset = stageData.camera_girlfriend;
		if(girlfriendCameraOffset == null)
			girlfriendCameraOffset = [0, 0];

		boyfriendGroup = new FlxSpriteGroup(BF_X, BF_Y);
		dadGroup = new FlxSpriteGroup(DAD_X, DAD_Y);
		gfGroup = new FlxSpriteGroup(GF_X, GF_Y);

		switch (curStage)
		{
			case 'stage': new StageWeek1(); 			//Week 1
			case 'spooky': new Spooky();				//Week 2
			case 'philly': new Philly();				//Week 3
			case 'limo': new Limo();					//Week 4
			case 'mall': new Mall();					//Week 5 - Cocoa, Eggnog
			case 'mallEvil': new MallEvil();			//Week 5 - Winter Horrorland
			case 'school': new School();				//Week 6 - Senpai, Roses
			case 'schoolEvil': new SchoolEvil();		//Week 6 - Thorns
			case 'tank': new Tank();					//Week 7 - Ugh, Guns, Stress
			case 'phillyStreets': new PhillyStreets(); 	//Weekend 1 - Darnell, Lit Up, 2Hot
			case 'phillyBlazin': new PhillyBlazin();	//Weekend 1 - Blazin
			#if EXTRA_CONTENT
			case 'mainStageErect' | 'spookyMansionErect' | 'phillyTrainErect' | 'limoRideErect' | 'mallXmasErect'
				| 'schoolErect' | 'schoolEvilErect' | 'tankmanBattlefieldErect' | 'phillyStreetsErect' | 'sserafim': new FunkinRemix();
			#end
		}
		if(isPixelStage) introSoundsSuffix = '-pixel';

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		luaDebugGroup = new FlxTypedGroup<psychlua.backend.DebugLuaText>();
		luaDebugGroup.cameras = [camOther];
		add(luaDebugGroup);
		#end

		if (!stageData.hide_girlfriend)
		{
			if(SONG.gfVersion == null || SONG.gfVersion.length < 1) SONG.gfVersion = 'gf'; //Fix for the Chart Editor
			gf = new Character(0, 0, SONG.gfVersion);
			startCharacterPos(gf);
			gfGroup.scrollFactor.set(0.95, 0.95);
			gfGroup.add(gf);
		}

		dad = new Character(0, 0, SONG.player2);
		startCharacterPos(dad, true);
		dadGroup.add(dad);

		boyfriend = new Character(0, 0, SONG.player1, true);
		startCharacterPos(boyfriend);
		boyfriendGroup.add(boyfriend);

		if(stageData.objects != null && stageData.objects.length > 0)
		{
			var list:Map<String, FlxSprite> = StageData.addObjectsToState(stageData.objects, !stageData.hide_girlfriend ? gfGroup : null, dadGroup, boyfriendGroup, this);
			for (key => spr in list)
				if(!StageData.reservedNames.contains(key))
					variables.set(key, spr);
		}
		else
		{
			add(gfGroup);
			add(dadGroup);
			add(boyfriendGroup);
		}

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// "SCRIPTS FOLDER" SCRIPTS
		for (scriptFile in Mods.scriptFiles('scripts/'))
		{
			#if LUA_ALLOWED
			if(scriptFile.toLowerCase().endsWith('.lua'))
				new FunkinLua(scriptFile);
			#end

			#if HSCRIPT_ALLOWED
			if(scriptFile.toLowerCase().endsWith('.hx'))
				initHScript(scriptFile);
			#end
		}
		#end

		var camPos:FlxPoint = FlxPoint.get(girlfriendCameraOffset[0], girlfriendCameraOffset[1]);
		if(gf != null)
		{
			camPos.x += gf.getGraphicMidpoint().x + gf.cameraPosition[0];
			camPos.y += gf.getGraphicMidpoint().y + gf.cameraPosition[1];
		}

		if(dad.curCharacter.startsWith('gf')) {
			dad.setPosition(GF_X, GF_Y);
			if(gf != null)
				gf.visible = false;
		}

		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		// STAGE SCRIPTS
		#if LUA_ALLOWED startLuasNamed('stages/' + curStage + '.lua'); #end
		#if HSCRIPT_ALLOWED startHScriptsNamed('stages/' + curStage + '.hx'); #end

		// CHARACTER SCRIPTS
		if(gf != null) startCharacterScripts(gf.curCharacter);
		startCharacterScripts(dad.curCharacter);
		startCharacterScripts(boyfriend.curCharacter);
		#end

		uiGroup = new FlxSpriteGroup();
		comboGroup = new FlxSpriteGroup();
		noteGroup = new FlxTypedGroup<FlxBasic>();
		add(comboGroup);
		add(uiGroup);
		add(noteGroup);

		Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		var showTime:Bool = (ClientPrefs.data.timeBarType != 'Disabled');
		timeTxt = new FlxText(STRUM_X + (FlxG.width / 2) - 248, 19, 400, "", 32);
		timeTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		timeTxt.scrollFactor.set();
		timeTxt.alpha = 0;
		timeTxt.borderSize = 2;
		timeTxt.visible = updateTime = showTime;
		if(ClientPrefs.data.downScroll) timeTxt.y = HudSafeZone.y() + HudSafeZone.height() - 44;
		if(ClientPrefs.data.timeBarType == 'Song Name') timeTxt.text = SONG.song;

		timeBar = new Bar(0, timeTxt.y + (timeTxt.height / 4), 'timeBar', function() return songPercent, 0, 1);
		timeBar.scrollFactor.set();
		timeBar.x = HudSafeZone.x() + (HudSafeZone.width() - timeBar.width) / 2;
		timeBar.alpha = 0;
		timeBar.visible = showTime;
		uiGroup.add(timeBar);
		uiGroup.add(timeTxt);

		noteGroup.add(strumLineNotes);
		initStrumLines();

		if(ClientPrefs.data.timeBarType == 'Song Name')
		{
			timeTxt.size = 24;
			timeTxt.y += 3;
		}

		try
		{
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		var chartScriptsLoaded:Bool = false;
		#if LUA_ALLOWED
		chartScriptsLoaded = luaArray.length > 0;
		#end
		#if HSCRIPT_ALLOWED
		chartScriptsLoaded = chartScriptsLoaded || hscriptArray.length > 0;
		#end
		if (chartScriptsLoaded) SongLoadPlan.refresh(SONG);
		#end
		generateSong();
		}
		catch (error:Dynamic)
		{
			if (Std.string(error) != backend.ChartMemoryGuard.MESSAGE) throw error;
			backend.MemoryUtil.enable();
			SongLoadPlan.clear();
			denseMemoryGuardTripped = true;
			CoolUtil.showPopUp(backend.ChartMemoryGuard.MESSAGE + '\nThe chart was stopped to protect available memory.', 'Chart Memory Guard');
			MusicBeatState.switchState(states.FreeplayStateSelector.create());
			return;
		}

		noteGroup.add(grpNoteSplashes);
		if(!ClientPrefs.data.hideSustainSplash && !ClientPrefs.data.lowQuality)
			noteGroup.add(grpHoldSplashes);

		if(eventsPushed.contains('Lyric Event'))
		{
			lyricGroup = new FlxSpriteGroup();
			lyricGroup.cameras = [camHUD];
			lyricBackground = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
			lyricBackground.scrollFactor.set();
			lyricBackground.alpha = 0;
			lyricBackground.visible = !ClientPrefs.data.hideHud;
			lyricBackground.cameras = [camHUD];
			lyricGroup.add(lyricBackground);

			lyricText = new FlxText(0, FlxG.height * 0.72, FlxG.width, "", 32);
			lyricText.setFormat(Language.getFontForText('', 'vcr.ttf'), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			lyricText.scrollFactor.set();
			lyricText.borderSize = 2;
			lyricText.alpha = 0;
			lyricText.visible = !ClientPrefs.data.hideHud;
			lyricText.cameras = [camHUD];
			lyricGroup.add(lyricText);
		}

		camFollow = new FlxObject();
		camFollow.setPosition(camPos.x, camPos.y);
		camPos.put();

		if (prevCamFollow != null)
		{
			camFollow = prevCamFollow;
			prevCamFollow = null;
		}
		add(camFollow);

		FlxG.camera.follow(camFollow, LOCKON, 0);
		FlxG.camera.zoom = defaultCamZoom * ClientPrefs.data.cameraGameZoom;
		FlxG.camera.snapToTarget();

		FlxG.worldBounds.set(0, 0, FlxG.width, FlxG.height);
		moveCameraSection();

		healthBar = new Bar(0, HudSafeZone.y() + HudSafeZone.height() * (!ClientPrefs.data.downScroll ? 0.89 : 0.11), 'healthBar', function() return health, 0, 2);
		healthBar.x = HudSafeZone.x() + (HudSafeZone.width() - healthBar.width) / 2;
		healthBar.leftToRight = false;
		healthBar.scrollFactor.set();
		healthBar.visible = !ClientPrefs.data.hideHud;
		healthBar.alpha = ClientPrefs.data.healthBarAlpha;
		reloadHealthBarColors();
		uiGroup.add(healthBar);

		iconP1 = new HealthIcon(boyfriend.healthIcon, true, true, boyfriend.iconFps);
		if (boyfriend.animatedIcon) iconP1.changeIcon(iconP1.getCharacter(), true, true, boyfriend.iconFps);
		iconP1.y = (ClientPrefs.data.iconBounceType == 'Old' || ClientPrefs.data.iconBounceType == 'Kade') ? healthBar.y - (iconP1.height / 2) : healthBar.y - 75;
		iconP1.visible = !ClientPrefs.data.hideHud;
		iconP1.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP1);

		iconP2 = new HealthIcon(dad.healthIcon, false, true, dad.iconFps);
		if (dad.animatedIcon) iconP2.changeIcon(iconP2.getCharacter(), true, true, dad.iconFps);
		iconP2.y = (ClientPrefs.data.iconBounceType == 'Old' || ClientPrefs.data.iconBounceType == 'Kade') ? healthBar.y - (iconP2.height / 2) : healthBar.y - 75;
		iconP2.visible = !ClientPrefs.data.hideHud;
		iconP2.alpha = ClientPrefs.data.healthBarAlpha;
		uiGroup.add(iconP2);

		if(eventsPushed.contains('Add Secondary Icon'))
		{
			iconGF = new HealthIcon(gf != null ? gf.healthIcon : 'gf', true, false, gf != null ? gf.iconFps : 24);
			if (gf != null && gf.animatedIcon) iconGF.changeIcon(iconGF.getCharacter(), false, true, gf != null ? gf.iconFps : 24);
			iconGF.y = (ClientPrefs.data.iconBounceType == 'Old' || ClientPrefs.data.iconBounceType == 'Kade') ? healthBar.y - (iconGF.height / 2) : healthBar.y - 75;
			iconGF.visible = false;
			iconGF.alpha = ClientPrefs.data.healthBarAlpha;
			uiGroup.add(iconGF);
		}

		scoreTxt = new FlxText(0, healthBar.y + 40, FlxG.width, "", 20);
		scoreTxt.setFormat(Paths.font("vcr.ttf"), 20, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		scoreTxt.scrollFactor.set();
		scoreTxt.borderSize = 1.25;
		scoreTxt.visible = !ClientPrefs.data.hideHud;
		uiGroup.add(scoreTxt);

		judgementCounter = new JudgementCounter(ratingsData);
		uiGroup.add(judgementCounter);
		refreshJudgementCounter();

		displayedDefaultBotplayLabel = botplayLabel();
		botplayTxt = new FlxText(400, healthBar.y - 90, FlxG.width - 800, displayedDefaultBotplayLabel, 32);
		botplayTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		botplayTxt.scrollFactor.set();
		botplayTxt.borderSize = 1.25;
		botplayTxt.visible = cpuControlled || perfectMode || practiceMode;
		uiGroup.add(botplayTxt);
		if(ClientPrefs.data.downScroll)
			botplayTxt.y = healthBar.y + 70;

		if(ClientPrefs.data.showKeyViewer && !ClientPrefs.data.hideHud)
		{
			var kv = new objects.KeyViewer(0, 0, this);
			kv.visible = true;
			keyViewer = kv;
			uiGroup.insert(0, kv);
		}

		if(ClientPrefs.data.showVersionText && !ClientPrefs.data.hideHud)
		{
			versionText = new FlxText(0, -22, FlxG.width, versionLabel(), 14);
			versionText.setFormat(Paths.font("vcr.ttf"), 14, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			versionText.scrollFactor.set();
			versionText.borderSize = 1;
			versionText.alpha = 0.75;
			uiGroup.add(versionText);
		}

		uiGroup.cameras = [camHUD];
		noteGroup.cameras = [camHUD];
		grpNoteSplashes.cameras = [camHUD];
		grpHoldSplashes.cameras = [camHUD];
		comboGroup.cameras = [ClientPrefs.data.comboInGame ? camGame : camHUD];
		// Add after every HUD and note group: lyrics remain in camHUD but are its
		// final layer, rather than being hidden by later HUD additions.
		if (lyricGroup != null)
			add(lyricGroup);

		startingSong = true;

		#if LUA_ALLOWED
		if (!skipDenseBotplayNoteScripts())
			for (notetype in noteTypes)
				startLuasNamed('custom_notetypes/' + notetype + '.lua');
		for (event in eventsPushed)
			startLuasNamed('custom_events/' + event + '.lua');
		#end

		#if HSCRIPT_ALLOWED
		if (!skipDenseBotplayNoteScripts())
			for (notetype in noteTypes)
				startHScriptsNamed('custom_notetypes/' + notetype + '.hx');
		for (event in eventsPushed)
			startHScriptsNamed('custom_events/' + event + '.hx');
		#end
		noteTypes = null;
		eventsPushed = null;

		// SONG SPECIFIC SCRIPTS
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		for (scriptFile in Mods.scriptFiles('data/$songName/'))
		{
			#if LUA_ALLOWED
			if(scriptFile.toLowerCase().endsWith('.lua'))
				new FunkinLua(scriptFile);
			#end

			#if HSCRIPT_ALLOWED
			if(scriptFile.toLowerCase().endsWith('.hx'))
				initHScript(scriptFile);
			#end
		}
		#end

		addMobileControls();
		mobileControls.instance.visible = true;
		mobileControls.onButtonDown.add(onButtonPress);
		mobileControls.onButtonUp.add(onButtonRelease);

		if(eventNotes.length > 0)
		{
			for (event in eventNotes) event.strumTime -= eventEarlyTrigger(event);
			eventNotes.sort(sortByTime);
		}

		startCallback();
		RecalculateRating(false, false);

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.addEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		//PRECACHING THINGS THAT GET USED FREQUENTLY TO AVOID LAGSPIKES
		if(!ClientPrefs.data.ghostTapping) for (i in 1...4) Paths.sound('missnote$i');
		Paths.image('alphabet');

		if (PauseSubState.songName != null)
			Paths.music(PauseSubState.songName);
		else if(Paths.formatToSongPath(ClientPrefs.data.pauseMusic) != 'none')
			Paths.music(Paths.formatToSongPath(ClientPrefs.data.pauseMusic));

		resetRPC();

		// Some legacy HScript forks configure modManager from onLoad/onCreatePost.
		// Create and publish it before either callback so their setup is not lost.
		initModchart();
		stagesFunc(function(stage:BaseStage) stage.createPost());
		// `onLoad` is a legacy HScript lifecycle hook used by several Psych forks.
		// Keep it HScript-only; Lua has never had this engine lifecycle callback.
		callOnHScript('onLoad');
		callOnScripts('onCreatePost');
		#if MODCHART_ALLOWED
		if (Manager.instance != null && ClientPrefs.data.modchartDebug)
			mcDebug(0);
		#end

		NoteSplashHelper.warmup(this);

		#if !android
		addTouchPad('NONE', 'P');
		addTouchPadCamera();
		#end

		#if mobile
		MobileScaleMode.onGameSizeChanged.add(relayoutHud);
		#end

		super.create();
		Paths.clearUnusedMemory();

		cacheCountdown();
		cachePopUpScore();
		initBreakTimerHud();

		if(eventNotes.length < 1) checkEventNote();
		if (versionText != null) versionText.cameras = [camOther];
		backend.MemoryManager.collectAfterSongSetup();
		#if cpp
		if (!ClientPrefs.data.enableGameplayGC)
			backend.MemoryUtil.disable();
		#end
	}

	function relayoutHud():Void
	{
		if (healthBar == null || timeBar == null || timeTxt == null)
			return;

		timeTxt.x = STRUM_X + (FlxG.width / 2) - 248;
		timeTxt.y = ClientPrefs.data.downScroll
			? HudSafeZone.y() + HudSafeZone.height() - 44
			: 19;
		if (ClientPrefs.data.timeBarType == 'Song Name')
			timeTxt.y += 3;

		timeBar.y = timeTxt.y + (timeTxt.height / 4);
		timeBar.x = HudSafeZone.x() + (HudSafeZone.width() - timeBar.width) / 2;

		healthBar.y = HudSafeZone.y() + HudSafeZone.height() * (!ClientPrefs.data.downScroll ? 0.89 : 0.11);
		healthBar.x = HudSafeZone.x() + (HudSafeZone.width() - healthBar.width) / 2;

		final oldBounce:Bool = ClientPrefs.data.iconBounceType == 'Old' || ClientPrefs.data.iconBounceType == 'Kade';
		if (iconP1 != null) iconP1.y = oldBounce ? healthBar.y - (iconP1.height / 2) : healthBar.y - 75;
		if (iconP2 != null) iconP2.y = oldBounce ? healthBar.y - (iconP2.height / 2) : healthBar.y - 75;
		if (iconGF != null) iconGF.y = oldBounce ? healthBar.y - (iconGF.height / 2) : healthBar.y - 75;

		if (scoreTxt != null)  { scoreTxt.x = 0;  scoreTxt.fieldWidth  = FlxG.width;  scoreTxt.y  = healthBar.y + 40; }
		if (botplayTxt != null){ botplayTxt.x = 400; botplayTxt.fieldWidth = FlxG.width - 800;
								botplayTxt.y = ClientPrefs.data.downScroll ? healthBar.y + 70 : healthBar.y - 90; }
		if (versionText != null){ versionText.x = 0; versionText.fieldWidth = FlxG.width; }
		if (lyricText != null)  { lyricText.fieldWidth = FlxG.width; lyricText.y = FlxG.height * 0.72; }

	}

	function initModchart():Void
	{
		#if MODCHART_ALLOWED
		if (mcInitDone)
			return;
		mcInitDone = true;

		if (!modchartManagerEnabled)
			return;

		if (modchart.zoros.ZoroRuntime.use(this)) {
			modchart.zoros.ZoroRuntime.ensure(this);
			return;
		}

		try
		{
			ensureModchartManager();
			if (Manager.instance == null)
				return;

			syncModMgr();
            final songName = SONG != null ? SONG.song : 'unknown';
            trace('[Modchart] Renderer Theo initialized successfully (${modchart.zoros.ZoroRuntime.selectionDescription()}, song: $songName).');
			mcInitCb = function()
			{
				if (PlayState.instance != this || Manager.instance == null)
				{
					FlxG.signals.postUpdate.remove(mcInitCb);
					mcInitCb = null;
					return;
				}

				syncModMgr();
				callOnScripts('onInitModchart');
				FlxG.signals.postUpdate.remove(mcInitCb);
				mcInitCb = null;
			};
			FlxG.signals.postUpdate.add(mcInitCb);
		}
		catch (e:Dynamic)
		{
			trace('Error initializing modcharts: $e');
		}
		#end
	}

	#if MODCHART_ALLOWED
	function ensureModchartManager():Void
	{
		if (!modchartManagerEnabled)
			return;
		if (!generatedMusic)
		{
			trace('Modchart Manager postponed: chart notes are not ready yet.');
			return;
		}

		if (Manager.instance == null)
		{
			var manager:Manager = new Manager();
			if (noteGroup != null)
				noteGroup.insert(noteGroup.members.indexOf(strumLineNotes) + 1, manager);
			else
				add(manager);
		}

		if (Manager.instance != null)
		{
			Manager.instance.cameras = [camHUD];
			syncModMgr();
		}
	}

	function syncModMgr():Void
	{
		setOnScripts('instance', Manager.instance);
		setOnScripts('manager', Manager.instance);
		setOnScripts('modManager', Manager.instance);
		setOnScripts('modchartManager', Manager.instance);
	}

	function mcDebug(elapsed:Float):Void
	{
		if (Manager.instance == null || !ClientPrefs.data.modchartDebug)
		{
			mcDebugOff();
			return;
		}

		if (mcDbgTxt == null)
		{
			mcDbgOn = true;
			mcDbgTime = 0;
			mcDbgSamples = 0;
			mcDbgTick = 999;
			mcDbgFps = ClientPrefs.data.framerate;
			mcDbgTxt = new FlxText(0, 10, 560, "", 18);
			mcDbgTxt.setFormat(Paths.font("NotoSans-Medium.ttf"), 18, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.SHADOW, FlxColor.BLACK);
			mcDbgTxt.scrollFactor.set();
			mcDbgTxt.borderSize = 1.2;
			mcDbgTxt.alpha = 0.7;
			mcDbgTxt.wordWrap = false;
			mcDbgTxt.cameras = [camOther];
			mcDbgRenderer = 'OpenFL - ${backend.Native.getOpenGLLabel()} [${backend.GLCapabilities.tierLabel()}]';
			add(mcDbgTxt);
		}

		final stats = Manager.instance.rendererStats;
		stats.collectDebugStats = true;
		if (elapsed > 0)
		{
			mcDbgTime += elapsed;
			mcDbgSamples++;
			if (mcDbgSamples >= 30)
			{
				mcDbgFps = mcDbgSamples / mcDbgTime;
				mcDbgTime = 0;
				mcDbgSamples = 0;
			}

			mcDbgTick += elapsed;
			if (mcDbgTick < 0.12)
				return;
			mcDbgTick = 0;
		}

		final currentFPS = Main.fpsVar != null ? Main.fpsVar.currentFPS : ClientPrefs.data.framerate;
		final averageFPS = mcDbgFps > 0 ? mcDbgFps : currentFPS;
		final drawsPerFrame = stats.dbgDrawCmds;
		final drawsPerSecond = Std.int(Math.round(drawsPerFrame * averageFPS));
		final memoryText = Main.fpsVar != null ? FlxStringUtil.formatBytes(Main.fpsVar.memoryMegas) : "0 MB";
		final itemText = '${stats.dbgArrows}N/${stats.dbgHolds}H/${stats.dbgReceptors}R/${stats.dbgAttachments}A';

		mcDbgTxt.text = '${currentFPS} FPS / ${Std.int(Math.round(averageFPS))} AVG'
			+ '\n${fmt(currentFPS > 0 ? 1000 / currentFPS : 0, 1)} ms frame'
			+ '\nPF ${Manager.instance.activePlayfieldCount} | Mods ${Manager.instance.totalModifierCount} | Events ${Manager.instance.totalEventCount}'
			+ '\nItems ${itemText}'
			+ '\nVerts ${stats.dbgVertices} | Draws ${drawsPerFrame} (${drawsPerSecond}/s)'
			+ '\nHolds ${stats.dbgHoldCmds}/${stats.dbgActiveHolds} | Paths ${stats.dbgPathCmds}'
			+ '\nEmit ${fmt(stats.dbgEmitMs, 2)} ms | Subdiv ${stats.dbgHoldSubdivisions} | Q ${fmt(stats.dbgPathQuality, 2)}'
			+ '\nCollect ${fmt(stats.dbgCollectMs, 2)} | A ${fmt(stats.dbgArrowMs, 2)} H ${fmt(stats.dbgHoldMs, 2)} P ${fmt(stats.dbgPathMs, 2)}'
			+ '\nSort ${fmt(stats.dbgSortMs, 2)} | Submit ${fmt(stats.dbgSubmitMs, 2)} | Mods ${stats.dbgModifierCalls}/${stats.dbgPathSamples}'
			+ '\nCulled ${stats.dbgSpawnCulled} | Hold slots ${stats.dbgSlotsReused}'
			+ '\nLoad ${SongLoadMetrics.summary()}'
			+ '\nGC ${memoryText} | ${mcDbgRenderer}';
		mcDbgTxt.x = FlxG.width - mcDbgTxt.width - 10;
		mcDbgTxt.y = 10;
	}

	function mcDebugOff():Void
	{
		mcDbgOn = false;
		mcDbgTick = 0;
		if (Manager.instance != null)
			Manager.instance.rendererStats.collectDebugStats = false;
		if (mcDbgTxt != null)
		{
			remove(mcDbgTxt);
			mcDbgTxt.destroy();
			mcDbgTxt = null;
		}
	}

	function fmt(value:Float, decimals:Int):String
	{
		var multiplier:Float = Math.pow(10, decimals);
		var rounded:Float = Math.round(value * multiplier) / multiplier;
		var str:String = Std.string(rounded);
		if (str.indexOf('.') == -1)
			str += '.';
		var parts:Array<String> = str.split('.');
		while (parts[1].length < decimals)
			parts[1] += '0';
		return parts[0] + '.' + parts[1];
	}
	#end

	function set_songSpeed(value:Float):Float
	{
		if(generatedMusic)
		{
			var ratio:Float = value / songSpeed; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members)
					if (note != null) note.resizeByRatio(ratio);
				for (i in (denseChartQueue ? unspawnNoteCursor : 0)...unspawnNotes.length)
				{
					var note:Note = unspawnNotes[i];
					if (note != null) note.resizeByRatio(ratio);
				}
			}
		}
		songSpeed = value;
		noteKillOffset = Math.max(Conductor.stepCrochet, 350 / songSpeed * playbackRate);
		return value;
	}

	function set_playbackRate(value:Float):Float
	{
		#if FLX_PITCH
		if(generatedMusic)
		{
			var preservePitch:Bool = ClientPrefs.getGameplaySetting('preservepitch', false);
			AudioTempo.apply(vocals, value, preservePitch);
			AudioTempo.apply(opponentVocals, value, preservePitch);
			AudioTempo.apply(FlxG.sound.music, value, preservePitch);

			var ratio:Float = playbackRate / value; //funny word huh
			if(ratio != 1)
			{
				for (note in notes.members)
					if (note != null) note.resizeByRatio(ratio);
				for (i in (denseChartQueue ? unspawnNoteCursor : 0)...unspawnNotes.length)
				{
					var note:Note = unspawnNotes[i];
					if (note != null) note.resizeByRatio(ratio);
				}
			}
		}
		playbackRate = value;
		FlxG.animationTimeScale = value;
		Conductor.offset = Reflect.hasField(PlayState.SONG, 'offset') ? (PlayState.SONG.offset / value) : 0;
		Conductor.safeZoneOffset = (ClientPrefs.data.safeFrames / 60) * 1000 * value;
		#if VIDEOS_ALLOWED
		if (videoCutscene != null && videoCutscene.videoSprite != null && videoCutscene.videoSprite.bitmap != null)
			videoCutscene.videoSprite.bitmap.rate = value;
		#if LUA_ALLOWED
		psychlua.VideoFunctions.setPlaybackRate(value);
		#end
		#end
		setOnScripts('playbackRate', playbackRate);
		#else
		playbackRate = 1.0; // ensuring -Crow
		#end
		return playbackRate;
	}

	inline function applyAudioRate(sound:FlxSound):Void
	{
		AudioTempo.apply(sound, playbackRate, ClientPrefs.getGameplaySetting('preservepitch', false));
	}

	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	public function addTextToDebug(text:String, color:FlxColor) {
		var debugPanel:psychlua.backend.DebugLuaText = null;
		for (spr in luaDebugGroup.members)
		{
			if (spr != null)
			{
				debugPanel = spr;
				break;
			}
		}
		if (debugPanel == null)
		{
			debugPanel = new psychlua.backend.DebugLuaText();
			luaDebugGroup.add(debugPanel);
		}
		debugPanel.pushMessage(text, color);
		debug.TraceDisplay.addDebugText(Std.string(text), color);

		Sys.println(text);
	}
	#end

	public function reloadHealthBarColors() {
		var dadColor:FlxColor = FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]);
		var bfColor:FlxColor = FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]);

		var leftColor:FlxColor = dadColor;
		var rightColor:FlxColor = bfColor;
		healthBar.setColors(leftColor, rightColor);

		if(timeBar != null)
		{
			if(ClientPrefs.data.shadedTimeBar)
				timeBar.setGradientColors(rightColor, leftColor);
		}
	}

	public function reloadGradientColors():Void
	{
		if (timeBar == null)
			return;

		if (ClientPrefs.data.shadedTimeBar && dad != null && boyfriend != null)
		{
			var dadColor:FlxColor = FlxColor.fromRGB(dad.healthColorArray[0], dad.healthColorArray[1], dad.healthColorArray[2]);
			var bfColor:FlxColor = FlxColor.fromRGB(boyfriend.healthColorArray[0], boyfriend.healthColorArray[1], boyfriend.healthColorArray[2]);
			timeBar.setGradientColors(bfColor, dadColor);
		}
	}

	public function addCharacterToList(newCharacter:String, type:Int) {
		switch(type) {
			case 0:
				if(!boyfriendMap.exists(newCharacter)) {
					var newBoyfriend:Character = new Character(0, 0, newCharacter, true);
					boyfriendMap.set(newCharacter, newBoyfriend);
					boyfriendGroup.add(newBoyfriend);
					startCharacterPos(newBoyfriend);
					newBoyfriend.alpha = 0.00001;
					startCharacterScripts(newBoyfriend.curCharacter);
				}

			case 1:
				if(!dadMap.exists(newCharacter)) {
					var newDad:Character = new Character(0, 0, newCharacter);
					dadMap.set(newCharacter, newDad);
					dadGroup.add(newDad);
					startCharacterPos(newDad, true);
					newDad.alpha = 0.00001;
					startCharacterScripts(newDad.curCharacter);
				}

			case 2:
				if(gf != null && !gfMap.exists(newCharacter)) {
					var newGf:Character = new Character(0, 0, newCharacter);
					newGf.scrollFactor.set(0.95, 0.95);
					gfMap.set(newCharacter, newGf);
					gfGroup.add(newGf);
					startCharacterPos(newGf);
					newGf.alpha = 0.00001;
					startCharacterScripts(newGf.curCharacter);
				}
		}
	}

	function startCharacterScripts(name:String)
	{
		// Lua
		#if LUA_ALLOWED
		var doPush:Bool = false;
		var luaFile:String = 'characters/$name.lua';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(luaFile);
		if(FileSystem.exists(replacePath))
		{
			luaFile = replacePath;
			doPush = true;
		}
		else
		{
			luaFile = Paths.getSharedPath(luaFile);
			if(FileSystem.exists(luaFile))
				doPush = true;
		}
		#else
		luaFile = Paths.getSharedPath(luaFile);
		if(Assets.exists(luaFile)) doPush = true;
		#end

		if(doPush)
		{
			for (script in luaArray)
			{
				if(script.scriptName == luaFile)
				{
					doPush = false;
					break;
				}
			}
			if(doPush) new FunkinLua(luaFile);
		}
		#end

		// HScript
		#if HSCRIPT_ALLOWED
		var doPush:Bool = false;
		var scriptFile:String = 'characters/' + name + '.hx';
		#if MODS_ALLOWED
		var replacePath:String = Paths.modFolders(scriptFile);
		if(FileSystem.exists(replacePath))
		{
			scriptFile = replacePath;
			doPush = true;
		}
		else
		#end
		{
			scriptFile = Paths.getSharedPath(scriptFile);
			if(FileSystem.exists(scriptFile))
				doPush = true;
		}

		if(doPush)
		{
			if(Iris.instances.exists(scriptFile))
				doPush = false;

			if(doPush) initHScript(scriptFile);
		}
		#end
	}

	public function getLuaObject(tag:String):Dynamic
		return variables.get(tag);

	function startCharacterPos(char:Character, ?gfCheck:Bool = false) {
		if(gfCheck && char.curCharacter.startsWith('gf')) { //IF DAD IS GIRLFRIEND, HE GOES TO HER POSITION
			char.setPosition(GF_X, GF_Y);
			char.scrollFactor.set(0.95, 0.95);
			char.danceEveryNumBeats = 2;
		}
		char.x += char.positionArray[0];
		char.y += char.positionArray[1];
	}

	public var videoCutscene:VideoSprite = null;
	public function startVideo(name:String, forMidSong:Bool = false, canSkip:Bool = true, loop:Bool = false, playOnLoad:Bool = true)
	{
		#if VIDEOS_ALLOWED
		inCutscene = !forMidSong;
		canPause = forMidSong;

		var foundFile:Bool = false;
		var fileName:String = Paths.video(name);

		#if sys
		if (FileSystem.exists(fileName))
		#else
		if (OpenFlAssets.exists(fileName))
		#end
		foundFile = true;

		if (foundFile)
		{
			videoCutscene = new VideoSprite(fileName, forMidSong, canSkip, loop);
			if (videoCutscene.videoSprite != null && videoCutscene.videoSprite.bitmap != null)
				videoCutscene.videoSprite.bitmap.rate = playbackRate;

			// Finish callback
			if (!forMidSong)
			{
				function onVideoEnd()
				{
					if (!isDead && generatedMusic && PlayState.SONG.notes[Std.int(curStep / 16)] != null && !endingSong && !isCameraOnForcedPos)
					{
						moveCameraSection();
						FlxG.camera.snapToTarget();
					}
					videoCutscene = null;
					canPause = true;
					inCutscene = false;
					startAndEnd();
				}
				videoCutscene.finishCallback = onVideoEnd;
				videoCutscene.onSkip = onVideoEnd;
			}
			if (GameOverSubstate.instance != null && isDead) GameOverSubstate.instance.add(videoCutscene);
			else add(videoCutscene);

			if (playOnLoad)
				videoCutscene.play();
			return videoCutscene;
		}
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		else addTextToDebug(Language.getPhrase('errors.script_debug.states_playstate.video_not_found_value', "Video not found: {1}", [fileName]), FlxColor.RED);
		#else
		else FlxG.log.error("Video not found: " + fileName);
		#end
		#else
		FlxG.log.warn('Platform not supported!');
		startAndEnd();
		#end
		return null;
	}

	function startAndEnd()
	{
		if(endingSong)
			endSong();
		else
			startCountdown();
	}

	var dialogueCount:Int = 0;
	public var psychDialogue:DialogueBoxPsych;
	//You don't have to add a song, just saying. You can just do "startDialogue(DialogueBoxPsych.parseDialogue(Paths.json(songName + '/dialogue')))" and it should load dialogue.json
	public function startDialogue(dialogueFile:DialogueFile, ?song:String = null):Void
	{
		// TO DO: Make this more flexible, maybe?
		if(psychDialogue != null) return;

		if(dialogueFile.dialogue.length > 0) {
			inCutscene = true;
			psychDialogue = new DialogueBoxPsych(dialogueFile, song);
			psychDialogue.scrollFactor.set();
			if(endingSong) {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					endSong();
				}
			} else {
				psychDialogue.finishThing = function() {
					psychDialogue = null;
					startCountdown();
				}
			}
			psychDialogue.nextDialogueThing = startNextDialogue;
			psychDialogue.skipDialogueThing = skipDialogue;
			psychDialogue.cameras = [camHUD];
			add(psychDialogue);
		} else {
			FlxG.log.warn('Your dialogue file is badly formatted!');
			startAndEnd();
		}
	}

	var startTimer:FlxTimer;
	var finishTimer:FlxTimer = null;

	// For being able to mess with the sprites on Lua
	public var countdownReady:FlxSprite;
	public var countdownSet:FlxSprite;
	public var countdownGo:FlxSprite;
	public static var startOnTime:Float = 0;

	function cacheCountdown()
	{
		var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
		var introImagesArray:Array<String> = switch(stageUI) {
			case "pixel": ['pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
			case "normal": ["ready", "set" ,"go"];
			default: [uiAsset('ready'), uiAsset('set'), uiAsset('go')];
		}
		introAssets.set(stageUI, introImagesArray);
		var introAlts:Array<String> = introAssets.get(stageUI);
		for (asset in introAlts) Paths.image(asset);

		Paths.sound('intro3' + introSoundsSuffix);
		Paths.sound('intro2' + introSoundsSuffix);
		Paths.sound('intro1' + introSoundsSuffix);
		Paths.sound('introGo' + introSoundsSuffix);
	}

	public function startCountdown()
	{
		if(startedCountdown) {
			callOnScripts('onStartCountdown');
			return false;
		}

		seenCutscene = true;
		inCutscene = false;
		var ret:Dynamic = callOnScripts('onStartCountdown', null, true);
		if(ret != LuaUtils.Function_Stop) {
			if (skipCountdown || startOnTime > 0) skipArrowStartTween = true;

			canPause = true;
			strumLayoutMiddleScroll = ClientPrefs.data.middleScroll;
			generateStaticArrows(0);
			generateStaticArrows(1);
			for (i in 2...strumLines.length)
				generateStaticArrows(i);
			if (strumLines.length > 2)
				layoutStrumLines();
			captureDefaultStrumPositions();
			#if MODCHART_ALLOWED
			modchart.zoros.ZoroRuntime.strumsReady(this);
			#end
			for (i in 0...playerStrums.length) {
				setOnScripts('defaultPlayerStrumX' + i, playerStrums.members[i].x);
				setOnScripts('defaultPlayerStrumY' + i, playerStrums.members[i].y);
			}
			for (i in 0...opponentStrums.length) {
				setOnScripts('defaultOpponentStrumX' + i, opponentStrums.members[i].x);
				setOnScripts('defaultOpponentStrumY' + i, opponentStrums.members[i].y);
				//if(ClientPrefs.data.middleScroll) opponentStrums.members[i].visible = false;
			}
			for (i in 0...extraStrums.length) {
				setOnScripts('defaultExtraStrumX' + i, extraStrums.members[i].x);
				setOnScripts('defaultExtraStrumY' + i, extraStrums.members[i].y);
			}
			for (i in 0...strumLineNotes.length) {
				setOnScripts('defaultStrumX' + i, strumLineNotes.members[i].x);
				setOnScripts('defaultStrumY' + i, strumLineNotes.members[i].y);
			}

			startedCountdown = true;
			Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
			setOnScripts('startedCountdown', true);
			callOnScripts('onCountdownStarted');

			var swagCounter:Int = 0;
			if (startOnTime > 0) {
				clearNotesBefore(startOnTime);
				setSongTime(startOnTime - 350);
				return true;
			}
			else if (skipCountdown)
			{
				setSongTime(0);
				return true;
			}
			moveCameraSection();

			startTimer = new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				characterBopper(tmr.loopsLeft);

				var introAssets:Map<String, Array<String>> = new Map<String, Array<String>>();
				var introImagesArray:Array<String> = switch(stageUI) {
					case "pixel": ['pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
					case "normal": ["ready", "set" ,"go"];
					default: [uiAsset('ready'), uiAsset('set'), uiAsset('go')];
				}
				introAssets.set(stageUI, introImagesArray);

				var introAlts:Array<String> = introAssets.get(stageUI);
				var antialias:Bool = (ClientPrefs.data.antialiasing && !isPixelStage);
				var tick:Countdown = THREE;

				switch (swagCounter)
				{
					case 0:
						FlxG.sound.play(Paths.sound('intro3' + introSoundsSuffix), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introAlts[0], antialias);
						FlxG.sound.play(Paths.sound('intro2' + introSoundsSuffix), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introAlts[1], antialias);
						FlxG.sound.play(Paths.sound('intro1' + introSoundsSuffix), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introAlts[2], antialias);
						FlxG.sound.play(Paths.sound('introGo' + introSoundsSuffix), 0.6);
						if (ClientPrefs.data.heyIntro)
							playCountdownHey();
						tick = GO;
					case 4:
						tick = START;
				}

				if(!skipArrowStartTween)
				{
					notes.forEachAlive(function(note:Note) {
						if(ClientPrefs.data.opponentStrums || note.mustPress)
						{
							note.copyAlpha = false;
							note.alpha = note.multAlpha;
							if(ClientPrefs.data.middleScroll && !note.mustPress)
								note.alpha *= 0.35;
						}
					});
				}

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);

				swagCounter += 1;
			}, 5);
		}
		return true;
	}

	function playCountdownHey():Void
	{
		var cheerCharacter = dad != null && dad.curCharacter.startsWith('gf') ? dad : gf;
		for (entry in [{character: boyfriend, anim: 'hey'}, {character: cheerCharacter, anim: 'cheer'}])
		{
			var character = entry.character;
			if (character == null || !character.hasAnimation(entry.anim))
				continue;
			character.playAnim(entry.anim, true);
			character.specialAnim = true;
			character.heyTimer = 0.6;
		}
	}

	inline private function createCountdownSprite(image:String, antialias:Bool):FlxSprite
	{
		var spr:FlxSprite = new FlxSprite().loadGraphic(Paths.image(image));
		spr.cameras = [camHUD];
		spr.scrollFactor.set();
		spr.updateHitbox();

		if (PlayState.isPixelStage)
			spr.setGraphicSize(Std.int(spr.width * daPixelZoom));

		spr.screenCenter();
		spr.antialiasing = antialias;
		insert(members.indexOf(noteGroup), spr);
		FlxTween.tween(spr, {/*y: spr.y + 100,*/ alpha: 0}, Conductor.crochet / 1000, {
			ease: FlxEase.cubeInOut,
			onComplete: function(twn:FlxTween)
			{
				remove(spr);
				spr.destroy();
			}
		});
		return spr;
	}

	public function resumeWithCountdown(?pauseSubState:PauseSubState):Void
	{
		var ret:Dynamic = callOnScripts('onResumeCountdown', null, true);
		if (ret != LuaUtils.Function_Stop)
		{
			var swagCounter:Int = 0;
			new FlxTimer().start(Conductor.crochet / 1000 / playbackRate, function(tmr:FlxTimer)
			{
				var introImagesArray:Array<String> = switch(stageUI) {
					case "pixel": ['pixelUI/ready-pixel', 'pixelUI/set-pixel', 'pixelUI/date-pixel'];
					case "normal": ["ready", "set" ,"go"];
					default: [uiAsset('ready'), uiAsset('set'), uiAsset('go')];
				}
				var antialias:Bool = (ClientPrefs.data.antialiasing && !isPixelStage);
				var tick:Countdown = THREE;

				switch (swagCounter)
				{
					case 0:
						FlxG.sound.play(Paths.sound('intro3' + introSoundsSuffix), 0.6);
						tick = THREE;
					case 1:
						countdownReady = createCountdownSprite(introImagesArray[0], antialias);
						FlxG.sound.play(Paths.sound('intro2' + introSoundsSuffix), 0.6);
						tick = TWO;
					case 2:
						countdownSet = createCountdownSprite(introImagesArray[1], antialias);
						FlxG.sound.play(Paths.sound('intro1' + introSoundsSuffix), 0.6);
						tick = ONE;
					case 3:
						countdownGo = createCountdownSprite(introImagesArray[2], antialias);
						FlxG.sound.play(Paths.sound('introGo' + introSoundsSuffix), 0.6);
						tick = GO;
					case 4:
						if (pauseSubState != null)
							pauseSubState.close();
						else
							finishResumeCountdown();
						callOnScripts('onResumeCountdownFinished');
						return;
				}

				stagesFunc(function(stage:BaseStage) stage.countdownTick(tick, swagCounter));
				callOnLuas('onCountdownTick', [swagCounter]);
				callOnHScript('onCountdownTick', [tick, swagCounter]);
				swagCounter += 1;
			}, 5);
		}
		else
		{
			if (pauseSubState != null)
				pauseSubState.close();
			else
				finishResumeCountdown();
		}
	}

	function finishResumeCountdown():Void
	{
		if (FlxG.sound.music != null && !startingSong && canResync)
			resyncVocals();
		refreshModchartAfterPause();
		resumeGameplayVideos();
		paused = false;
		pausedAfterStall = false;
		resumingWithCountdown = false;
		callOnScripts('onResume');
		resetRPC(startTimer != null && startTimer.finished);
		runSongSyncThread();
	}

	public function addBehindGF(obj:FlxBasic)
	{
		insert(members.indexOf(gfGroup), obj);
	}
	public function addBehindBF(obj:FlxBasic)
	{
		insert(members.indexOf(boyfriendGroup), obj);
	}
	public function addBehindDad(obj:FlxBasic)
	{
		insert(members.indexOf(dadGroup), obj);
	}

	public function clearNotesBefore(time:Float)
	{
		var i:Int;
		if (denseChartQueue)
		{
			if (denseLoadPlan != null)
			{
				while (densePlanCursor < denseLoadPlan.notes.length)
				{
					var planned = denseLoadPlan.notes[densePlanCursor];
					if (planned.strumTime + ClientPrefs.data.noteOffset - 350 >= time) break;
					densePlanCursor++;
					if (planned.sustainLength > 0 && planned.strumTime + ClientPrefs.data.noteOffset + planned.sustainLength - 350 >= time)
						buildDenseChartNote(planned);
					if (denseMemoryGuardTripped) break;
				}
				if (unspawnNoteCursor > 0) unspawnNotes = unspawnNotes.slice(unspawnNoteCursor);
				unspawnNoteCursor = 0;
				unspawnNotes.sort(sortByTime);
			}
			var queued:Note = nextUnspawnNote();
			while (queued != null && queued.strumTime - 350 < time)
			{
				queued.active = queued.visible = false;
				queued.ignoreNote = true;
				queued.destroy();
				queued.releaseDenseLinks();
				unspawnNotes[unspawnNoteCursor] = null;
				unspawnNoteCursor++;
				queued = nextUnspawnNote();
			}
		}
		else
		{
			i = unspawnNotes.length - 1;
			while (i >= 0) {
				var daNote:Note = unspawnNotes[i];
				if(daNote.strumTime - 350 < time)
				{
					daNote.active = false;
					daNote.visible = false;
					daNote.ignoreNote = true;
					unspawnNotes.remove(daNote);
					daNote.destroy();
				}
				--i;
			}
		}

		i = notes.length - 1;
		while (i >= 0) {
			var daNote:Note = notes.members[i];
			if(daNote != null && daNote.strumTime - 350 < time)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.ignoreNote = true;
				invalidateNote(daNote);
			}
			--i;
		}
	}

	// fun fact: Dynamic Functions can be overriden by just doing this
	// `updateScore = function(miss:Bool = false) { ... }
	// its like if it was a variable but its just a function!
	// cool right? -Crow
	public dynamic function updateScore(miss:Bool = false, scoreBop:Bool = true)
	{
		var ret:Dynamic = callOnScripts('preUpdateScore', [miss], true);
		if (ret == LuaUtils.Function_Stop)
			return;

		updateScoreText();
		if (!miss && !cpuControlled && scoreBop)
			doScoreBop();

		callOnScripts('onUpdateScore', [miss]);
	}

	public dynamic function updateScoreText()
	{
		if (cpuControlled && !isBotplayCPU())
		{
			scoreTxt.text = Language.getPhrase('playstate.hud.botplay_mode', 'BOTPLAY MODE');
			return;
		}

		var str:String = Language.getPhrase('rating_$ratingName', ratingName);
		if(totalPlayed != 0)
		{
			str += ' (${AccuracyTools.format(ratingPercent)}) - ' + Language.getPhrase(ratingFC);
		}

		var tempScore:String;
		var score:String = ClientPrefs.data.abbreviateScore ? CoolUtil.formatScore(songScore) : Std.string(songScore);
		if(ClientPrefs.data.psychScoreText)
		{
			if(!instakillOnMiss) tempScore = Language.getPhrase('playstate.hud.score.psych',
				Language.getPhrase('score_text', 'Score: {1} | Misses: {2} | Rating: {3}', [score, songMisses, str]), [score, songMisses, str]);
			else tempScore = Language.getPhrase('playstate.hud.score.psych_instakill',
				Language.getPhrase('score_text_instakill', 'Score: {1} | Rating: {2}', [score, str]), [score, str]);
		}
		else
		{
			var tps:String = Std.string(getTPS());
			if(!instakillOnMiss) tempScore = Language.getPhrase('playstate.hud.score.plus',
				Language.getPhrase('score_text_plus', 'Score: {1} | Misses: {2} | Combo: {3} | TPS: {4} | Rating: {5}',
					[score, songMisses, combo, tps, str]), [score, songMisses, combo, tps, str]);
			else tempScore = Language.getPhrase('playstate.hud.score.plus_instakill',
				Language.getPhrase('score_text_plus_instakill', 'Score: {1} | Combo: {2} | TPS: {3} | Rating: {4}', [score, combo, tps, str]),
				[score, combo, tps, str]);
		}
		scoreTxt.text = tempScore;
	}

	public function refreshJudgementCounter():Void
	{
		if (judgementCounter != null)
		{
			judgementCounter.visible = ClientPrefs.data.showJudgementCounter && !ClientPrefs.data.hideHud;
			judgementCounter.refresh(ratingsData, songMisses, ratingFC);
		}
	}

	function botplayLabel():String
	{
		var cpuMode:Bool = isBotplayCPU();
		var cpuProfile:String = cpuMode ? botplayCPUProfile() : '';
		if (botplayLabelRevision != Language.revision || botplayLabelPerfect != modes.perfect
			|| botplayLabelCpu != cpuControlled || botplayLabelPractice != practiceMode
			|| botplayLabelCpuMode != cpuMode || botplayLabelProfile != cpuProfile)
		{
			botplayLabelRevision = Language.revision;
			botplayLabelPerfect = modes.perfect;
			botplayLabelCpu = cpuControlled;
			botplayLabelPractice = practiceMode;
			botplayLabelCpuMode = cpuMode;
			botplayLabelProfile = cpuProfile;
			cachedBotplayLabel = modes.label(cpuControlled, practiceMode, cpuMode
				? Language.getPhrase('playstate.hud.botplay_cpu', 'BOTPLAY CPU: {1}', [cpuProfile.toUpperCase()])
				: Language.getPhrase('playstate.hud.botplay', 'BOTPLAY'));
		}
		return cachedBotplayLabel;
	}

	function refreshBotplayLabel():Void
	{
		var label = botplayLabel();
		if (botplayTxt != null && botplayTxt.text == displayedDefaultBotplayLabel && label != displayedDefaultBotplayLabel)
			botplayTxt.text = label;
		displayedDefaultBotplayLabel = label;
	}

	function versionLabel():String
	{
		var value:String = Language.getPhrase('playstate.hud.version', '{1} ({2}) - Plus Engine v{3}',
			[SONG.song, Difficulty.getString(), MainMenuState.plusEngineVersion]);
		if(BuildInfo.githubDevBuild && BuildInfo.commit.length > 0)
			value += ' #' + BuildInfo.shortCommit();
		return value;
	}

	function refreshLocalizedHud():Void
	{
		languageRevision = Language.revision;
		if (scoreTxt != null)
			updateScoreText();
		refreshBotplayLabel();
		if (versionText != null)
			versionText.text = versionLabel();
	}

	function botplayKind():String
		return CoolUtil.botplayType(ClientPrefs.getGameplaySetting('botplayType', 'Normal'));

	inline function isBotplayCPU():Bool
		return cpuControlled && botplayKind() == 'CPU';

	function botplayCPUProfile():String
		return BotplayCPU.normalizeProfile(ClientPrefs.getGameplaySetting('botplayCPUProfile', 'Skilled'));

	inline function get_perfectMode():Bool
		return modes.perfect;

	inline function get_noDropPenalty():Bool
		return modes.noDrop;

	inline function get_opponentDrain():Bool
		return modes.drain;

	inline function playerChar():Character
		return boyfriend;

	inline function opponentChar():Character
		return dad;

	function getTPS():Int
	{
		if (cpuControlled && !isBotplayCPU())
			return 0;

		var minTime:Float = Conductor.songPosition - 1000;
		var expired:Int = 0;
		while (expired < hitTimes.length && hitTimes[expired].time < minTime)
			expired++;
		if (expired > 0)
			hitTimes.splice(0, expired);
		var count:Int = 0;
		for (hit in hitTimes)
			count += hit.count;
		return count;
	}

	function botplayCPUHitOffset(note:Note):Float
	{
		if (botplayCPU == null || botplayCPU.profileName != botplayCPUProfile())
			botplayCPU = new BotplayCPU(botplayCPUProfile());
		return botplayCPU.hitOffset(note, Conductor.safeZoneOffset);
	}

	public dynamic function fullComboFunction()
	{
		if(songMisses == 0)
			ratingFC = Rating.fullComboFromRatings(ratingsData, ClientPrefs.data.usePeakRating);
		else {
			if (songMisses < 10) ratingFC = 'SDCB';
			else ratingFC = 'Clear';
		}
	}

	public function doScoreBop():Void {
		if(!ClientPrefs.data.scoreZoom)
			return;

		if(scoreTxtTween != null)
			scoreTxtTween.cancel();

		scoreTxt.scale.x = 1.075;
		scoreTxt.scale.y = 1.075;
		scoreTxtTween = FlxTween.tween(scoreTxt.scale, {x: 1, y: 1}, 0.2, {
			onComplete: function(twn:FlxTween) {
				scoreTxtTween = null;
			}
		});
	}

	public function setSongTime(time:Float)
	{
		resetSongStallSample();
		// Skip-countdown and chart-editor starts can seek before startSong has
		// installed the instrumental as FlxG.sound.music. Preserve the requested
		// timeline position and let startSong initialize the actual audio.
		if (startingSong || FlxG.sound.music == null)
		{
			Conductor.songPosition = time;
			return;
		}
		FlxG.sound.music.pause();
		if (hasAudio(vocals)) vocals.pause();
		if (hasAudio(opponentVocals)) opponentVocals.pause();

		FlxG.sound.music.time = time - Conductor.offset;
		FlxG.sound.music.play();
		#if FLX_PITCH applyAudioRate(FlxG.sound.music); #end

		if (hasAudio(vocals) && Conductor.songPosition < vocals.length)
		{
			vocals.time = time - Conductor.offset;
			vocals.play();
			#if FLX_PITCH applyAudioRate(vocals); #end
		}
		else if (hasAudio(vocals)) vocals.pause();

		if (hasAudio(opponentVocals) && Conductor.songPosition < opponentVocals.length)
		{
			opponentVocals.time = time - Conductor.offset;
			opponentVocals.play();
			#if FLX_PITCH applyAudioRate(opponentVocals); #end
		}
		else if (hasAudio(opponentVocals)) opponentVocals.pause();
		Conductor.songPosition = time;
	}

	inline function hasAudio(sound:FlxSound):Bool
		return sound != null && sound.length > 0;

	public function startNextDialogue() {
		dialogueCount++;
		callOnScripts('onNextDialogue', [dialogueCount]);
	}

	public function skipDialogue() {
		callOnScripts('onSkipDialogue', [dialogueCount]);
	}

	function startSong():Void
	{
		startingSong = false;

		@:privateAccess
		FlxG.sound.playMusic(inst._sound, 1, false);
		#if FLX_PITCH applyAudioRate(FlxG.sound.music); #end
		#if (haxe_ver >= 5.0)
		FlxG.sound.music.onComplete = () -> finishSong();
		#else
		FlxG.sound.music.onComplete = finishSong.bind();
		#end
		if (hasAudio(vocals)) vocals.play();
		if (hasAudio(opponentVocals)) opponentVocals.play();

		setSongTime(Math.max(0, startOnTime - 500) + Conductor.offset);
		startOnTime = 0;

		if(paused) {
			FlxG.sound.music.pause();
			if (hasAudio(vocals)) vocals.pause();
			if (hasAudio(opponentVocals)) opponentVocals.pause();
		}

		stagesFunc(function(stage:BaseStage) stage.startSong());

		// Song duration in a float, useful for the time left feature
		songLength = FlxG.sound.music.length;
		FlxTween.tween(timeBar, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		FlxTween.tween(timeTxt, {alpha: 1}, 0.5, {ease: FlxEase.circOut});
		if (versionText != null)
		{
			FlxTween.tween(versionText, {y: 5}, 0.5, {ease: FlxEase.circOut});
			new FlxTimer().start(5, function(tmr:FlxTimer)
			{
				if (versionText != null)
					FlxTween.tween(versionText, {alpha: 0.4}, 1, {ease: FlxEase.sineInOut});
			});
		}

		#if DISCORD_ALLOWED
		// Updating Discord Rich Presence (with Time Left)
		if(autoUpdateRPC) DiscordClient.changeGameplayPresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength);
		#end
		setOnScripts('songLength', songLength);
		callOnScripts('onSongStart');

		runSongSyncThread();
	}

	public function doTimeBump():Void
	{
		if (timeTxt == null || !ClientPrefs.data.timeBump)
			return;

		if (timeTween != null)
			timeTween.cancel();

		timeTxt.scale.set(1.5, 1.5);
		timeTween = FlxTween.tween(timeTxt.scale, {x: 1, y: 1}, 0.3 / playbackRate, {
			ease: FlxEase.expoOut,
			onComplete: function(twn:FlxTween) timeTween = null
		});
	}

	private var noteTypes:Array<String> = [];
	private var eventsPushed:Array<String> = [];
	private var totalColumns: Int = 4;

	private function generateSong():Void
	{
		var generateStarted:Float = haxe.Timer.stamp();
		// FlxG.log.add(ChartParser.parse());
		songSpeed = PlayState.SONG.speed;
		songSpeedType = ClientPrefs.getGameplaySetting('scrolltype');
		switch(songSpeedType)
		{
			case "multiplicative":
				songSpeed = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed');
			case "constant":
				songSpeed = ClientPrefs.getGameplaySetting('scrollspeed');
		}

		var songData = SONG;
		Conductor.bpm = songData.bpm;

		curSong = songData.song;

		vocals = new FlxSound();
		opponentVocals = new FlxSound();
		try
		{
			if (songData.needsVoices)
			{
				var playerVocals = Paths.chartVoices(songData, true, (boyfriend.vocalsFile == null || boyfriend.vocalsFile.length < 1) ? 'Player' : boyfriend.vocalsFile);
				if (playerVocals == null && songData.playerVocalsSuffix == null) playerVocals = Paths.voices(songData.song);
				if (playerVocals != null) vocals.load(playerVocals);

				var oppVocals = Paths.chartVoices(songData, false, (dad.vocalsFile == null || dad.vocalsFile.length < 1) ? 'Opponent' : dad.vocalsFile);
				if(oppVocals != null && oppVocals.length > 0) opponentVocals.load(oppVocals);
			}
		}
		catch (e:Dynamic) {}
		if (songData.needsVoices && !hasAudio(vocals) && !hasAudio(opponentVocals))
			songData.needsVoices = false;

		#if FLX_PITCH
		if (hasAudio(vocals)) applyAudioRate(vocals);
		if (hasAudio(opponentVocals)) applyAudioRate(opponentVocals);
		#end
		FlxG.sound.list.add(vocals);
		FlxG.sound.list.add(opponentVocals);

		inst = new FlxSound();
		try
		{
			inst.load(Paths.chartInst(songData));
		}
		catch (e:Dynamic) {}
		FlxG.sound.list.add(inst);
		var audioFinished:Float = haxe.Timer.stamp();

		var loadPlan:SongLoadPlan = SongLoadPlan.get(songData);
		Note.setDenseSkinLookupCache(loadPlan.denseChart);
		notes = loadPlan.denseChart ? new backend.DenseNoteGroup() : new FlxTypedGroup<Note>();
		noteGroup.add(notes);

		try
		{
			var eventsChart:SwagSong = Song.getEventsChart(songName);
			if(eventsChart != null)
				for (event in eventsChart.events) //Event Notes
					for (i in 0...event[1].length)
						makeEvent(event, i);
		}
		catch(e:Dynamic) { trace('Failed to load events chart for $songName: $e'); }

		var oldNote:Note = null;
		var ghostNotesCaught:Int = 0;
		var chartNotes:Map<String, Note> = [];
		denseChartQueue = loadPlan.denseChart;
		unspawnNoteCursor = 0;
		denseLoadPlan = denseChartQueue ? loadPlan : null;
		densePlanCursor = 0;
		if (denseChartQueue)
			for (chartNote in loadPlan.notes)
				if (!noteTypes.contains(chartNote.noteType)) noteTypes.push(chartNote.noteType);

		if (!denseChartQueue) for (chartNote in loadPlan.notes)
		{
				var spawnTime:Float = chartNote.strumTime;
				var noteColumn:Int = chartNote.column;
				var holdLength:Float = chartNote.sustainLength;
				var noteType:String = chartNote.noteType;
				var gottaHitNote:Bool = chartNote.gottaHit;
				var mustPress:Bool = gottaHitNote;
				var strumLineIndex:Int = chartNote.strumLineIndex >= 0 ? chartNote.strumLineIndex : (mustPress ? 1 : 0);

				// A map avoids rescanning every generated note for each chart entry.
				var chartNoteKey:String = '$spawnTime|$noteColumn|$strumLineIndex|$noteType';
				var evilNote:Note = chartNotes.get(chartNoteKey);
				if (evilNote != null && evilNote.sustainLength <= 0 && holdLength <= 0)
				{
					for (tail in evilNote.tail)
					{
						tail.destroy();
						unspawnNotes.remove(tail);
					}
					if (oldNote == evilNote)
						oldNote = null;
					evilNote.destroy();
					unspawnNotes.remove(evilNote);
					ghostNotesCaught++;
				}

				var swagNote:Note = new Note(spawnTime, noteColumn, oldNote);
				swagNote.gfNote = chartNote.gfNote;
				swagNote.animSuffix = chartNote.altAnim ? "-alt" : "";
				swagNote.mustPress = mustPress;
				swagNote.strumLineIndex = strumLineIndex;
				swagNote.sustainLength = holdLength;
				swagNote.noteType = noteType;
				swagNote.noteDensity = chartNote.density;

				swagNote.scrollFactor.set();
				unspawnNotes.push(swagNote);
				chartNotes.set(chartNoteKey, swagNote);

				var curStepCrochet:Float = chartNote.stepCrochet;
				var preciseHold = Conductor.preciseBPM(SONG);
				var holdStartStep = preciseHold ? Conductor.getStep(spawnTime) : 0;
				final roundSus:Int = preciseHold ? Math.round(Conductor.getStep(spawnTime + swagNote.sustainLength) - holdStartStep) : Math.round(swagNote.sustainLength / curStepCrochet);
				if(roundSus > 0)
				{
					for (susNote in 0...roundSus)
					{
						oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

						var sustainTime = preciseHold ? Conductor.beatToSeconds((holdStartStep + susNote) / 4) : spawnTime + (curStepCrochet * susNote);
						var tickLength = preciseHold ? Conductor.beatToSeconds((holdStartStep + susNote + 1) / 4) - sustainTime : curStepCrochet;
						var sustainNote:Note = new Note(sustainTime, noteColumn, oldNote, true);
						sustainNote.isSustainEnd = (susNote == roundSus - 1);
						sustainNote.sustainStepLength = tickLength;
						sustainNote.animSuffix = swagNote.animSuffix;
						sustainNote.mustPress = swagNote.mustPress;
						sustainNote.strumLineIndex = swagNote.strumLineIndex;
						sustainNote.gfNote = swagNote.gfNote;
						sustainNote.noteType = swagNote.noteType;
						sustainNote.scrollFactor.set();
						sustainNote.parent = swagNote;
						unspawnNotes.push(sustainNote);
						swagNote.tail.push(sustainNote);

						sustainNote.correctionOffset = swagNote.height / 2;
						if(!PlayState.isPixelStage)
						{
							if(oldNote.isSustainNote)
							{
								oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
								oldNote.scale.y /= playbackRate;
								oldNote.resizeByRatio((preciseHold ? oldNote.sustainStepLength : curStepCrochet) / Conductor.stepCrochet);
							}

							if(ClientPrefs.data.downScroll)
								sustainNote.correctionOffset = 0;
						}
						else if(oldNote.isSustainNote)
						{
							oldNote.scale.y /= playbackRate;
							oldNote.resizeByRatio((preciseHold ? oldNote.sustainStepLength : curStepCrochet) / Conductor.stepCrochet);
						}

						sustainNote.x += HudSafeZone.x();
						if (sustainNote.mustPress)
						{
							sustainNote.x += HudSafeZone.width() / 2;
						}
						else if (ClientPrefs.data.middleScroll)
						{
							sustainNote.x += 310;
							if(noteColumn > 1) sustainNote.x += HudSafeZone.width() / 2 + 25;
						}
					}
				}

				swagNote.x += HudSafeZone.x();
				if (mustPress)
				{
					swagNote.x += HudSafeZone.width() / 2;
				}
				else if (ClientPrefs.data.middleScroll)
				{
					swagNote.x += 310;
					if(noteColumn > 1) swagNote.x += HudSafeZone.width() / 2 + 25;
				}
				if(!noteTypes.contains(swagNote.noteType))
					noteTypes.push(swagNote.noteType);

				oldNote = swagNote;
		}
		trace('["${SONG.song.toUpperCase()}" CHART INFO]: Ghost Notes Cleared: $ghostNotesCaught');
		for (event in songData.events) //Event Notes
			for (i in 0...event[1].length)
				makeEvent(event, i);

		unspawnNotes.sort(sortByTime);
		totalNotes = 0;
		if (denseChartQueue)
		{
			for (chartNote in loadPlan.notes) if (chartNote.gottaHit) totalNotes++;
			trace('[DENSE CHART]: ${loadPlan.sourceNoteCount} entries, ${loadPlan.notes.length} individual notes prepared.');
		}
		else
			for(note in unspawnNotes)
				if(note != null && !note.isSustainNote && note.mustPress)
					totalNotes += noteDensityCount(note);
		// Keep the editable chart intact: plans and queued cache saves share this source.
		generatedMusic = true;
		var generateFinished:Float = haxe.Timer.stamp();
		SongLoadMetrics.recordGeneration((generateFinished - generateStarted) * 1000, (audioFinished - generateStarted) * 1000,
			(generateFinished - audioFinished) * 1000, unspawnNotes.length);
	}

	private function buildDenseChartNote(chartNote:backend.SongLoadPlan.PreparedChartNote):Void
	{
		var oldNote:Note = null;
		var spawnTime:Float = chartNote.strumTime;
		var noteColumn:Int = chartNote.column;
		var holdLength:Float = chartNote.sustainLength;
		var noteType:String = chartNote.noteType;
		var mustPress:Bool = chartNote.gottaHit;
		var strumLineIndex:Int = chartNote.strumLineIndex >= 0 ? chartNote.strumLineIndex : (mustPress ? 1 : 0);
		var swagNote:Note = new Note(spawnTime, noteColumn, oldNote);
		swagNote.gfNote = chartNote.gfNote;
		swagNote.animSuffix = chartNote.altAnim ? "-alt" : "";
		swagNote.mustPress = mustPress;
		swagNote.strumLineIndex = strumLineIndex;
		swagNote.sustainLength = holdLength;
		swagNote.noteType = noteType;
		swagNote.noteDensity = chartNote.density;

		swagNote.scrollFactor.set();
		unspawnNotes.push(swagNote);

		var curStepCrochet:Float = chartNote.stepCrochet;
		var preciseHold = Conductor.preciseBPM(SONG);
		var holdStartStep = preciseHold ? Conductor.getStep(spawnTime) : 0;
		final roundSus:Int = preciseHold ? Math.round(Conductor.getStep(spawnTime + swagNote.sustainLength) - holdStartStep) : Math.round(swagNote.sustainLength / curStepCrochet);
		if(roundSus > 0)
		{
			for (susNote in 0...roundSus)
			{
				if ((susNote & 127) == 0 && backend.ChartMemoryGuard.isNearLimit())
				{
					denseMemoryGuardTripped = true;
					return;
				}
				oldNote = unspawnNotes[Std.int(unspawnNotes.length - 1)];

				var sustainTime = preciseHold ? Conductor.beatToSeconds((holdStartStep + susNote) / 4) : spawnTime + (curStepCrochet * susNote);
				var tickLength = preciseHold ? Conductor.beatToSeconds((holdStartStep + susNote + 1) / 4) - sustainTime : curStepCrochet;
				var sustainNote:Note = new Note(sustainTime, noteColumn, oldNote, true);
				sustainNote.isSustainEnd = (susNote == roundSus - 1);
				sustainNote.sustainStepLength = tickLength;
				sustainNote.animSuffix = swagNote.animSuffix;
				sustainNote.mustPress = swagNote.mustPress;
				sustainNote.strumLineIndex = swagNote.strumLineIndex;
				sustainNote.gfNote = swagNote.gfNote;
				sustainNote.noteType = swagNote.noteType;
				sustainNote.scrollFactor.set();
				sustainNote.parent = swagNote;
				unspawnNotes.push(sustainNote);
				swagNote.tail.push(sustainNote);

				sustainNote.correctionOffset = swagNote.height / 2;
				if(!PlayState.isPixelStage)
				{
					if(oldNote.isSustainNote)
					{
						oldNote.scale.y *= Note.SUSTAIN_SIZE / oldNote.frameHeight;
						oldNote.scale.y /= playbackRate;
						oldNote.resizeByRatio((preciseHold ? oldNote.sustainStepLength : curStepCrochet) / Conductor.stepCrochet);
					}

					if(ClientPrefs.data.downScroll)
						sustainNote.correctionOffset = 0;
				}
				else if(oldNote.isSustainNote)
				{
					oldNote.scale.y /= playbackRate;
					oldNote.resizeByRatio((preciseHold ? oldNote.sustainStepLength : curStepCrochet) / Conductor.stepCrochet);
				}

				sustainNote.x += HudSafeZone.x();
				if (sustainNote.mustPress)
				{
					sustainNote.x += HudSafeZone.width() / 2;
				}
				else if (ClientPrefs.data.middleScroll)
				{
					sustainNote.x += 310;
					if(noteColumn > 1) sustainNote.x += HudSafeZone.width() / 2 + 25;
				}
			}
		}

		swagNote.x += HudSafeZone.x();
		if (mustPress)
		{
			swagNote.x += HudSafeZone.width() / 2;
		}
		else if (ClientPrefs.data.middleScroll)
		{
			swagNote.x += 310;
			if(noteColumn > 1) swagNote.x += HudSafeZone.width() / 2 + 25;
		}

	}

	private function fillDenseQueue(until:Float):Void
	{
		if (denseLoadPlan == null || densePlanCursor >= denseLoadPlan.notes.length
			|| denseLoadPlan.notes[densePlanCursor].strumTime + ClientPrefs.data.noteOffset > until) return;
		var generated:Int = 0;
		if (unspawnNoteCursor > 0)
		{
			if (unspawnNoteCursor >= unspawnNotes.length)
				unspawnNotes.resize(0);
			else
				unspawnNotes = unspawnNotes.slice(unspawnNoteCursor);
			unspawnNoteCursor = 0;
		}
		var needsSort:Bool = false;
		for (i in 1...unspawnNotes.length)
			if (unspawnNotes[i - 1].strumTime > unspawnNotes[i].strumTime) { needsSort = true; break; }
		var previousTime:Float = unspawnNotes.length > 0 ? unspawnNotes[unspawnNotes.length - 1].strumTime : Math.NEGATIVE_INFINITY;
		while (densePlanCursor < denseLoadPlan.notes.length
			&& denseLoadPlan.notes[densePlanCursor].strumTime + ClientPrefs.data.noteOffset <= until)
		{
			if ((generated & 127) == 0 && backend.ChartMemoryGuard.isNearLimit())
			{
				denseMemoryGuardTripped = true;
				break;
			}
			var chartNote = denseLoadPlan.notes[densePlanCursor++];
			if (chartNote.sustainLength > 0 || (chartNote.noteType != null && chartNote.noteType.length > 0)
				|| chartNote.strumTime + ClientPrefs.data.noteOffset < previousTime)
				needsSort = true;
			buildDenseChartNote(chartNote);
			previousTime = chartNote.strumTime + ClientPrefs.data.noteOffset;
			generated++;
			if (denseMemoryGuardTripped) break;
		}
		if (needsSort) unspawnNotes.sort(sortByTime);
	}

	// called only once per different event (Used for precaching)
	function eventPushed(event:EventNote) {
		eventPushedUnique(event);
		if(eventsPushed.contains(event.event)) {
			return;
		}

		stagesFunc(function(stage:BaseStage) stage.eventPushed(event));
		eventsPushed.push(event.event);
	}

	// called by every event with the same name
	function eventPushedUnique(event:EventNote) {
		switch(event.event) {
			case "Change Character":
				var charType:Int = 0;
				switch(event.value1.toLowerCase()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						var val1:Int = Std.parseInt(event.value1);
						if(Math.isNaN(val1)) val1 = 0;
						charType = val1;
				}

				var newCharacter:String = event.value2;
				addCharacterToList(newCharacter, charType);

			case 'Play Sound':
				Paths.sound(event.value1); //Precache sound
		}
		stagesFunc(function(stage:BaseStage) stage.eventPushedUnique(event));
	}

	function eventEarlyTrigger(event:EventNote):Float {
		var returnedValue:Null<Float> = callOnScripts('eventEarlyTrigger', [event.event, event.value1, event.value2, event.strumTime], true);
		if(returnedValue != null && returnedValue != 0) {
			return returnedValue;
		}

		switch(event.event) {
			case 'Kill Henchmen': //Better timing so that the kill sound matches the beat intended
				return 280; //Plays 280ms before the actual position
		}
		return 0;
	}

	public static function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
		return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);

	public static function sortNotesByY(order:Int, noteA:Note, noteB:Note):Int
	{
		if (noteA == null)
			return noteB == null ? 0 : 1;
		if (noteB == null)
			return -1;
		return FlxSort.byY(order, noteA, noteB);
	}

	function makeEvent(event:Array<Dynamic>, i:Int)
	{
		var subEvent:EventNote = {
			strumTime: event[0] + ClientPrefs.data.noteOffset,
			event: event[1][i][0],
			value1: event[1][i][1],
			value2: event[1][i][2]
		};

		eventNotes.push(subEvent);
		eventPushed(subEvent);
		callOnScripts('onEventPushed', [subEvent.event, subEvent.value1 != null ? subEvent.value1 : '', subEvent.value2 != null ? subEvent.value2 : '', subEvent.strumTime]);
	}

	public var skipArrowStartTween:Bool = false; //for lua

	function initStrumLines():Void
	{
		strumLines.resize(0);
		extraStrums.clear();
		luaVisualStrumLines.clear();
		strumLines.push(new StrumLine('opponent', 0, StrumLineType.OPPONENT, opponentStrums, 'dad'));
		strumLines.push(new StrumLine('player', 1, StrumLineType.PLAYER, playerStrums, 'boyfriend'));
		if (SONG == null || SONG.extraStrumLines == null) return;

		var used:Map<String, Bool> = ['opponent' => true, 'player' => true];
		for (data in SONG.extraStrumLines)
		{
			if (data == null || strumLines.length >= 7) break;
			var id = data.id == null ? '' : data.id.trim().toLowerCase();
			if (id.length == 0 || used.exists(id))
			{
				FlxG.log.warn('Ignored invalid or duplicate Extra StrumLine id: "${data.id}"');
				continue;
			}
			used.set(id, true);
			var group = new FlxTypedGroup<StrumNote>();
			var line = new StrumLine(id, strumLines.length, StrumLineType.ADDITIONAL, group,
				data.character == null ? 'gf' : data.character, data.visible != false);
			line.x = data.x;
			line.y = data.y;
			line.scale = data.scale;
			line.spacing = data.spacing;
			strumLines.push(line);
		}
	}

	public function getStrumLine(id:String):Null<StrumLine>
	{
		if (id == null) return null;
		var key = id.trim().toLowerCase();
		for (line in strumLines) if (line.id == key) return line;
		return null;
	}

	/**
	 * Creates a four-receptor, visual-only strumline during gameplay.
	 *
	 * This is intentionally separate from `SONG.extraStrumLines`: generated
	 * receptors do not alter chart ownership, spawning, inputs, score or health.
	 * `sourceId` chooses an existing line whose skin, direction and placement are
	 * copied, typically `player` or `opponent`.
	 */
	public function makeLuaStrumLine(id:String, ?sourceId:String = 'player'):Bool
	{
		if (id == null || strumLines.length >= 7)
			return false;

		var key = id.trim().toLowerCase();
		if (key.length == 0 || getStrumLine(key) != null)
			return false;

		var source = getStrumLine(sourceId == null ? 'player' : sourceId);
		if (source == null || source.receptors.length != 4)
			return false;

		var receptors = new FlxTypedGroup<StrumNote>();
		var line = new StrumLine(key, strumLines.length, StrumLineType.ADDITIONAL, receptors, source.character, source.visible);
		line.active = true;
		line.effectiveScale = source.effectiveScale;
		line.effectiveSpacing = source.effectiveSpacing;

		for (lane in 0...4)
		{
			var template = source.receptor(lane);
			if (template == null)
				return false;

			var receptor = new StrumNote(template.x, template.y, lane, line.index);
			if (template.texture != null)
				receptor.texture = template.texture;
			receptor.downScroll = template.downScroll;
			receptor.direction = template.direction;
			receptor.sustainReduce = template.sustainReduce;
			receptor.layoutScale = template.layoutScale;
			receptor.scale.set(template.scale.x, template.scale.y);
			receptor.alpha = template.alpha;
			receptor.visible = line.visible && template.visible;
			receptor.updateHitbox();

			receptors.add(receptor);
			extraStrums.add(receptor);
			strumLineNotes.add(receptor);
			line.defaultX.push(receptor.x);
			line.defaultY.push(receptor.y);
		}

		strumLines.push(line);
		luaVisualStrumLines.set(key, true);
		return true;
	}

	public inline function isLuaStrumLine(id:String):Bool
		return id != null && luaVisualStrumLines.exists(id.trim().toLowerCase());

	public inline function getStrumLineForNote(note:Note):Null<StrumLine>
	{
		if (note == null) return null;
		var idx = note.strumLineIndex >= 0 ? note.strumLineIndex : (note.mustPress ? 1 : 0);
		return idx >= 0 && idx < strumLines.length ? strumLines[idx] : null;
	}

	public function getStrumForNote(note:Note):Null<StrumNote>
	{
		var line = getStrumLineForNote(note);
		return line == null ? null : line.receptor(Note.normalizeNoteData(note.noteData));
	}

	public function setStrumLinePosition(id:String, x:Float, y:Float):Bool
	{
		var line = getStrumLine(id);
		if (line == null || line.receptors.length == 0) return false;
		var first = line.receptors.members[0];
		if (first == null) return false;
		var dx = x - first.x;
		var dy = y - first.y;
		for (strum in line.receptors.members) if (strum != null) { strum.x += dx; strum.y += dy; }
		return true;
	}

	public function setStrumLineScale(id:String, value:Float):Bool
	{
		var line = getStrumLine(id);
		if (line == null || !Math.isFinite(value) || value <= 0) return false;
		var ratio = value / Math.max(0.0001, line.effectiveScale);
		line.effectiveScale = value;
		for (strum in line.receptors.members) if (strum != null)
		{
			strum.layoutScale = value;
			strum.scale.scale(ratio);
			strum.updateHitbox();
		}
		for (note in unspawnNotes) if (note != null && !note.spawned && getStrumLineForNote(note) == line)
			scaleNoteForStrumLine(note, ratio);
		if (notes != null) for (note in notes) if (note != null && getStrumLineForNote(note) == line)
			scaleNoteForStrumLine(note, ratio);
		return true;
	}

	inline function scaleNoteForStrumLine(note:Note, ratio:Float):Void
	{
		note.scale.x *= ratio;
		if (note.isSustainNote)
		{
			// Sustain offsets are calculated before the StrumLine layout exists.
			// Keep their centre and head connection proportional to the receptor.
			if (note.isSustainEnd)
				note.scale.y *= ratio;
			note.offsetX *= ratio;
			note.correctionOffset *= ratio;
		}
		else
			note.scale.y *= ratio;
		note.updateHitbox();
	}

	public function setStrumLineSpacing(id:String, value:Float):Bool
	{
		var line = getStrumLine(id);
		if (line == null || !Math.isFinite(value) || value <= 0 || line.receptors.length == 0) return false;
		line.effectiveSpacing = value;
		var first = line.receptors.members[0];
		if (first == null) return false;
		for (lane in 1...line.receptors.length)
		{
			var strum = line.receptors.members[lane];
			if (strum != null) strum.x = first.x + lane * Note.swagWidth * line.effectiveScale * value;
		}
		return true;
	}

	public function setStrumLineVisible(id:String, value:Bool):Bool
	{
		var line = getStrumLine(id);
		if (line == null) return false;
		line.visible = value;
		var runtimeVisible = value && line.active;
		for (strum in line.receptors.members) if (strum != null) strum.visible = runtimeVisible;
		for (note in unspawnNotes) if (note != null && !note.spawned && getStrumLineForNote(note) == line) note.visible = runtimeVisible;
		if (notes != null) for (note in notes) if (note != null && getStrumLineForNote(note) == line) note.visible = runtimeVisible;
		return true;
	}

	function captureDefaultStrumPositions():Void
	{
		for (line in strumLines)
		{
			line.defaultX.resize(0);
			line.defaultY.resize(0);
			for (strum in line.receptors.members)
				if (strum != null)
				{
					line.defaultX.push(strum.x);
					line.defaultY.push(strum.y);
				}
		}
	}

	function layoutStrumLines():Void
	{
		var visible:Array<StrumLine> = [];
		for (line in strumLines) if (line.visible) visible.push(line);
		if (visible.length == 0) return;

		var gap:Float = 10;
		var available:Float = Math.max(1, HudSafeZone.width() - 24);
		var autoScale:Float = Math.min(1, (available - gap * (visible.length - 1)) / (visible.length * Note.swagWidth * 4));
		autoScale = Math.max(0.25, autoScale);
		var ordered:Array<StrumLine> = [];
		if (ClientPrefs.data.middleScroll)
		{
			var cpu:Array<StrumLine> = [for (line in visible) if (line.index != 1) line];
			var split = Math.ceil(cpu.length / 2);
			for (i in 0...split) ordered.push(cpu[i]);
			var player = strumLines[1];
			if (player.visible) ordered.push(player);
			for (i in split...cpu.length) ordered.push(cpu[i]);
		}
		else
		{
			if (strumLines[0].visible) ordered.push(strumLines[0]);
			for (i in 2...strumLines.length) if (strumLines[i].visible) ordered.push(strumLines[i]);
			if (strumLines[1].visible) ordered.push(strumLines[1]);
		}

		var totalWidth:Float = 0;
		for (line in ordered)
		{
			line.effectiveScale = line.scale == null ? autoScale : Math.max(0.1, line.scale);
			line.effectiveSpacing = line.spacing == null ? 1 : Math.max(0.1, line.spacing);
			totalWidth += Note.swagWidth * line.effectiveScale * (3 * line.effectiveSpacing + 1);
		}
		totalWidth += gap * (ordered.length - 1);
		var cursor:Float = HudSafeZone.x() + (HudSafeZone.width() - totalWidth) * 0.5;
		var baseY:Float = HudSafeZone.y() + (ClientPrefs.data.downScroll ? HudSafeZone.height() - 150 : 50);
		for (line in ordered)
		{
			var left = line.x == null ? cursor : line.x;
			var y = line.y == null ? baseY : line.y;
			for (lane in 0...line.receptors.length)
			{
				var strum = line.receptors.members[lane];
				if (strum == null) continue;
				var baseScaleX = strum.scale.x;
				var baseScaleY = strum.scale.y;
				strum.layoutScale = line.effectiveScale;
				strum.scale.set(baseScaleX * line.effectiveScale, baseScaleY * line.effectiveScale);
				strum.updateHitbox();
				strum.setPosition(left + lane * Note.swagWidth * line.effectiveScale * line.effectiveSpacing, y);
				strum.visible = line.visible;
			}
			cursor += Note.swagWidth * line.effectiveScale * (3 * line.effectiveSpacing + 1) + gap;
		}

		for (note in unspawnNotes)
			if (note != null)
			{
				var line = getStrumLineForNote(note);
				if (line != null)
					scaleNoteForStrumLine(note, line.effectiveScale);
			}
	}

	private function generateStaticArrows(player:Int):Void
	{
		if (player < 0 || player >= strumLines.length) return;
		var line = strumLines[player];
		var strumLineX:Float = ClientPrefs.data.middleScroll ? STRUM_X_MIDDLESCROLL : STRUM_X;
		var strumLineY:Float = HudSafeZone.y() + (ClientPrefs.data.downScroll ? (HudSafeZone.height() - 150) : 50);

		for (i in 0...4)
		{
			var targetAlpha:Float = 1;
			if (player < 1)
			{
				if(!ClientPrefs.data.opponentStrums) targetAlpha = 0;
				else if(ClientPrefs.data.middleScroll) targetAlpha = 0.35;
			}

			var babyArrow:StrumNote = new StrumNote(strumLineX, strumLineY, i, player);
			babyArrow.downScroll = ClientPrefs.data.downScroll;
			if (!isStoryMode && !skipArrowStartTween)
			{
				babyArrow.alpha = 0;
				FlxTween.tween(babyArrow, {alpha: targetAlpha}, 1, {ease: FlxEase.circOut, startDelay: 0.5 + (0.2 * i)});
			}
			else babyArrow.alpha = targetAlpha;

			if (player == 1)
				playerStrums.add(babyArrow);
			else if (player == 0)
			{
				if (ClientPrefs.data.middleScroll)
				{
					babyArrow.x += 310;
					if (i > 1)
						babyArrow.x += HudSafeZone.width() / 2 + 25;
				}
				opponentStrums.add(babyArrow);
			}
			else
			{
				line.receptors.add(babyArrow);
				extraStrums.add(babyArrow);
				babyArrow.visible = line.visible;
			}

			strumLineNotes.add(babyArrow);
			if (player < 2) babyArrow.playerPosition();
			else babyArrow.x += Note.swagWidth * i;
		}
	}

	override function openSubState(SubState:FlxSubState)
	{
		stagesFunc(function(stage:BaseStage) stage.openSubState(SubState));
		if (paused)
		{
			if (FlxG.sound.music != null)
			{
				FlxG.sound.music.pause();
				vocals.pause();
				opponentVocals.pause();
			}
			pauseGameplayVideos();
			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = false);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = false);
		}

		super.openSubState(SubState);
	}

	public var canResync:Bool = true;
	override function closeSubState()
	{
		super.closeSubState();

		stagesFunc(function(stage:BaseStage) stage.closeSubState());
		if (paused)
		{
			if (ClientPrefs.data.pauseCountdown)
				resumingWithCountdown = true;

			FlxTimer.globalManager.forEach(function(tmr:FlxTimer) if(!tmr.finished) tmr.active = true);
			FlxTween.globalManager.forEach(function(twn:FlxTween) if(!twn.finished) twn.active = true);

			if (resumingWithCountdown)
			{
				resumeWithCountdown();
				return;
			}

			finishResumeCountdown();
		}
	}

	override public function onFocus():Void
	{
		super.onFocus();
		#if DISCORD_ALLOWED
		if (!paused && health > 0)
		{
			resetRPC(Conductor.songPosition > 0.0);
		}
		#end
		shutdownThread = false;
		runSongSyncThread();
	}

	override public function onFocusLost():Void
	{
		super.onFocusLost();
		#if DISCORD_ALLOWED
		if (FlxG.autoPause && !paused && health > 0 && autoUpdateRPC)
		{
			DiscordClient.changeGameplayPresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		}
		#end
		shutdownThread = true;
		resetSongStallSample();
	}

	// Updating Discord Rich Presence.
	public var autoUpdateRPC:Bool = true; //performance setting for custom RPC things
	function resetRPC(?showTime:Bool = false)
	{
		#if DISCORD_ALLOWED
		if(!autoUpdateRPC) return;

		if (showTime)
			DiscordClient.changeGameplayPresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter(), true, songLength - Conductor.songPosition - ClientPrefs.data.noteOffset);
		else
			DiscordClient.changeGameplayPresence(detailsText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	function resyncVocals():Void
	{
		if(finishTimer != null) return;

		trace('resynced vocals at ' + Math.floor(Conductor.songPosition));

		FlxG.sound.music.play();
		#if FLX_PITCH applyAudioRate(FlxG.sound.music); #end
		Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

		var checkVocals = [vocals, opponentVocals];
		for (voc in checkVocals)
		{
			if (!hasAudio(voc))
				continue;
			if (FlxG.sound.music.time < voc.length)
			{
				voc.time = FlxG.sound.music.time;
				#if FLX_PITCH applyAudioRate(voc); #end
				voc.play();
			}
			else voc.pause();
		}
	}

	function pauseGameplayVideos():Void
	{
		if (videoCutscene != null)
			videoCutscene.pause();
		#if LUA_ALLOWED
		psychlua.VideoFunctions.pauseAll();
		#end
	}

	function resumeGameplayVideos():Void
	{
		if (videoCutscene != null)
			videoCutscene.resume();
		#if LUA_ALLOWED
		psychlua.VideoFunctions.resumeAll();
		#end
	}

	function refreshModchartAfterPause():Void
	{
		#if MODCHART_ALLOWED
		if (Manager.instance != null)
			Manager.instance.refreshFrameState();
		#end
	}

	public var paused:Bool = false;
	#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
	var shaderRepairWarningTimer:Float = 0;
	#end
	public var modchartDebugFrozen(default, null):Bool = false;
	var debugFrozenTimers:Array<flixel.util.FlxTimer> = [];
	var debugFrozenTweens:Array<flixel.tweens.FlxTween> = [];

	@:keep public function setModchartDebugFrozen(freeze:Bool):Bool {
		if (freeze == modchartDebugFrozen) return modchartDebugFrozen;
		if (freeze) {
			if (paused || startingSong || endingSong || !startedCountdown || FlxG.sound.music == null) return false;
			modchartDebugFrozen = true;
			paused = true;
			FlxG.sound.music.pause();
			if (hasAudio(vocals)) vocals.pause();
			if (hasAudio(opponentVocals)) opponentVocals.pause();
			pauseGameplayVideos();
			FlxTimer.globalManager.forEach(function(timer:FlxTimer) if (timer.active && !timer.finished) {
				debugFrozenTimers.push(timer); timer.active = false;
			});
			FlxTween.globalManager.forEach(function(tween:FlxTween) if (tween.active && !tween.finished) {
				debugFrozenTweens.push(tween); tween.active = false;
			});
		} else {
			modchartDebugFrozen = false;
			paused = false;
			for (timer in debugFrozenTimers) if (timer != null && !timer.finished) timer.active = true;
			for (tween in debugFrozenTweens) if (tween != null && !tween.finished) tween.active = true;
			debugFrozenTimers.resize(0);
			debugFrozenTweens.resize(0);
			resyncVocals();
			resumeGameplayVideos();
		}
		return modchartDebugFrozen;
	}
	public var resumingWithCountdown:Bool = false;
	public var canReset:Bool = true;
	var audioRecoveryPending:Bool = false;
	var startedCountdown:Bool = false;
	var canPause:Bool = true;
	var freezeCamera:Bool = false;
	var allowDebugKeys:Bool = true;

	private inline function nextUnspawnNote():Note
		return denseChartQueue ? (unspawnNoteCursor < unspawnNotes.length ? unspawnNotes[unspawnNoteCursor] : null) : unspawnNotes[0];

	private static inline function noteDensityCount(note:Note):Int
		return note == null ? 1 : Std.int(Math.max(1, Math.round(note.noteDensity)));

	private inline function findNoteIndex(note:Note):Int
		return denseChartQueue && Std.isOfType(notes, backend.DenseNoteGroup)
			? cast(notes, backend.DenseNoteGroup).indexOf(note) : notes.members.indexOf(note);

	private inline function hasLuaScripts():Bool
	{
		#if LUA_ALLOWED
		return luaArray != null && luaArray.length > 0;
		#else
		return false;
		#end
	}

	private inline function hasGameplayScripts():Bool
	{
		#if LUA_ALLOWED
		if (luaArray != null && luaArray.length > 0) return true;
		#end
		#if HSCRIPT_ALLOWED
		if (hscriptArray != null && hscriptArray.length > 0) return true;
		#end
		return false;
	}

	private function hasLuaNoteHook(name:String):Bool
	{
		if (!denseChartQueue) return hasLuaScripts();
		#if LUA_ALLOWED
		if (luaArray != null)
			for (script in luaArray)
				if (script != null && script.definesHook(name)) return true;
		#end
		return false;
	}

	private function hasHScriptNoteHook(name:String):Bool
	{
		if (!denseChartQueue) return true;
		#if HSCRIPT_ALLOWED
		if (hscriptArray != null)
			for (script in hscriptArray)
				@:privateAccess
				if (script != null && script.exists(name)) return true;
		#end
		return false;
	}

	#if MODCHART_ALLOWED
	private inline function needsModchartFrameRefresh(manager:Manager):Bool
	{
		if (manager.hasRuntimeWork() || hasGameplayScripts()) return true;
		return MusicBeatState.hasGlobalScripts();
	}
	#end

	private inline function skipDenseBotplayNoteScripts():Bool
		return denseChartQueue && cpuControlled && ClientPrefs.data.skipDenseBotplayScripts;

	private inline function skipUltraDenseBotplayScripts():Bool
		return cpuControlled && ClientPrefs.data.skipDenseBotplayScripts && denseLoadPlan != null && denseLoadPlan.ultraDenseChart;

	private inline function requestRatingRecalculation(badHit:Bool):Void
	{
		if (!denseChartQueue)
		{
			RecalculateRating(badHit);
			return;
		}
		denseRatingPending = true;
		if (badHit)
			denseRatingHadMiss = true;
	}

	private function flushDenseRatingRecalculation():Void
	{
		if (!denseRatingPending)
			return;
		var badHit:Bool = denseRatingHadMiss;
		denseRatingPending = false;
		denseRatingHadMiss = false;
		RecalculateRating(badHit);
	}

	override public function draw():Void
	{
		#if MODCHART_ALLOWED
		if (Manager.instance != null) Manager.instance.prepareReceptorsForDraw();
		#end
		super.draw();
	}

	override public function update(elapsed:Float)
	{
		#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
		shaderRepairWarningTimer += elapsed;
		if (shaderRepairWarningTimer >= 0.5 && luaDebugGroup != null)
		{
			shaderRepairWarningTimer = 0;
			var warnings = shaders.ShaderCompatibility.takeRepairWarnings();
			if (warnings != null)
				for (warning in warnings) addTextToDebug(warning, FlxColor.YELLOW);
		}
		#end
		if (modchartDebugFrozen) {
			if (FlxG.keys.justPressed.ESCAPE) setModchartDebugFrozen(false);
			callOnScripts('onUpdatePost', [0.0]);
			#if MODCHART_ALLOWED
			if (Manager.instance != null) Manager.instance.refreshFrameState();
			#end
			return;
		}
		denseHitVisualsThisFrame = 0;
		denseNotesSortedThisFrame = false;
		denseVersionBopThisFrame = false;
		if(!inCutscene && !paused && !freezeCamera) {
			FlxG.camera.followLerp = 0.04 * cameraSpeed * playbackRate;
			var pc:Character = playerChar();
			var animName:String = pc.getAnimationName();
			var idleAnim:Bool = (animName.startsWith('idle') || animName.startsWith('danceLeft') || animName.startsWith('danceRight'));
			if(!startingSong && !endingSong && idleAnim) {
				boyfriendIdleTime += elapsed;
				if(boyfriendIdleTime >= 0.15) { // Kind of a mercy thing for making the achievement easier to get as it's apparently frustrating to some playerss
					boyfriendIdled = true;
				}
			} else {
				boyfriendIdleTime = 0;
			}
		}
		else FlxG.camera.followLerp = 0;
		if (Conductor.preciseBPM(SONG))
		{
			var timingPosition = Conductor.songPosition - ClientPrefs.data.noteOffset;
			var activeBpm = timingPosition < 0 && Conductor.bpmChangeMap.length > 0
				? Conductor.bpmChangeMap[0].bpm : Conductor.getBPMFromSeconds(timingPosition).bpm;
			if (activeBpm != Conductor.bpm)
			{
				Conductor.bpm = activeBpm;
				setOnScripts('curBpm', Conductor.bpm);
				setOnScripts('crochet', Conductor.crochet);
				setOnScripts('stepCrochet', Conductor.stepCrochet);
			}
		}
		if (!skipUltraDenseBotplayScripts() && hasGameplayScripts())
			callOnScripts('onUpdate', [elapsed]);
		if (languageRevision != Language.revision)
			refreshLocalizedHud();

		super.update(elapsed);
		#if MODCHART_ALLOWED
		// Psych note tweens update the receptors during super.update(). Refresh
		// their cached origins afterwards so notes and holds use that same pose
		// even when a Lua modchart jumps in a fraction of a frame.
		if (Manager.instance != null && needsModchartFrameRefresh(Manager.instance))
			Manager.instance.refreshFrameState();
		#end
		if (audioRecoveryPending && startedCountdown && !startingSong && !endingSong && !paused && FlxG.sound.music != null)
		{
			audioRecoveryPending = false;
			setSongTime(Math.max(0, Conductor.songPosition));
		}

		if (ClientPrefs.data.runOnLightVisual)
		    updatePooledComboSprites(elapsed);

		#if MODCHART_ALLOWED
		mcDebug(elapsed);
		#end

		setOnScripts('curDecStep', curDecStep);
		setOnScripts('curDecBeat', curDecBeat);

		if(botplayTxt != null && botplayTxt.visible) {
			refreshBotplayLabel();
			botplaySine += 180 * elapsed;
			botplayTxt.alpha = 1 - Math.sin((Math.PI * botplaySine) / 180);
		}

		if (controls.PAUSE #if android || FlxG.android.justReleased.BACK #end && startedCountdown && canPause)
		{
			var ret:Dynamic = callOnScripts('onPause', null, true);
			if (modchartDebugFrozen) return;
			if(ret != LuaUtils.Function_Stop) {
				openPauseMenu();
			}
		}

		if(!endingSong && !inCutscene && allowDebugKeys)
		{
			if (controls.justPressed('debug_1'))
				openChartEditor();
			else if (controls.justPressed('debug_2'))
				openCharacterEditor();
		}

		if (ClientPrefs.data.smoothHealthBug)
		{
			if (healthBar != null && healthBar.bounds != null && healthBar.bounds.max != null && health > healthBar.bounds.max)
				smoothBugHealth = Math.max(smoothBugHealth, health);
			else
				smoothBugHealth = FlxMath.lerp(smoothBugHealth, health, 1 - Math.pow(0.9, Math.max(0, elapsed) * 60));
		}
		else
			smoothBugHealth = health;

		if (healthBar != null && healthBar.bounds != null && healthBar.bounds.max != null && health > healthBar.bounds.max)
			health = healthBar.bounds.max;

		updateIconsScale(elapsed);
		updateIconsPosition();

		if (startedCountdown && !paused)
		{
			Conductor.songPosition += elapsed * 1000 * playbackRate;
			// The countdown can cross zero before startSong creates the music.
			// Never read the previous menu track (or a null music object) here.
			if (!startingSong && FlxG.sound.music != null && Conductor.songPosition >= Conductor.offset)
			{
				Conductor.songPosition = FlxMath.lerp(FlxG.sound.music.time + Conductor.offset, Conductor.songPosition, Math.exp(-elapsed * 5));
				var timeDiff:Float = (FlxG.sound.music.time + Conductor.offset) - Conductor.songPosition;
				if (Math.abs(timeDiff) > 1000 * playbackRate)
					Conductor.songPosition = Conductor.songPosition + 1000 * FlxMath.signOf(timeDiff);
			}
		}

		if (startingSong)
		{
			if (startedCountdown && Conductor.songPosition >= Conductor.offset)
				startSong();
			else if(!startedCountdown)
				Conductor.songPosition = -Conductor.crochet * 5 + Conductor.offset;
		}
		else if (!paused && updateTime)
		{
			if (breakTimerHud != null && playerStrums != null && playerStrums.length > 0)
				breakTimerHud.updateDisplay(Conductor.songPosition, startingSong, playerStrums, ClientPrefs.data.downScroll, strumCenterX, strumTopY);

			var curTime:Float = Math.max(0, Conductor.songPosition - ClientPrefs.data.noteOffset);
			songPercent = (curTime / songLength);

			var songCalc:Float = (songLength - curTime);
			if(ClientPrefs.data.timeBarType == 'Time Elapsed') songCalc = curTime;

			var secondsTotal:Int = Math.floor(songCalc / 1000);
			if(secondsTotal < 0) secondsTotal = 0;

			if(ClientPrefs.data.timeBarType != 'Song Name')
			{
				if (formattedTimeSeconds != secondsTotal)
				{
					formattedTimeSeconds = secondsTotal;
					formattedTimeText = FlxStringUtil.formatTime(secondsTotal, false);
				}
				timeTxt.text = formattedTimeText;
			}

			if (ClientPrefs.data.endCountdown || endCountdownText != null)
				updateEndCountdown(curTime);
		}

		if (camZooming #if EXTRA_CONTENT || (cameraBopEnabled && (curStage.endsWith('Erect') || curStage == 'sserafim')) #end)
		{
			final zoomLerp = Math.exp(-elapsed * 3.125 * camZoomingDecay * playbackRate);
			FlxG.camera.zoom = FlxMath.lerp(defaultCamZoom * ClientPrefs.data.cameraGameZoom, FlxG.camera.zoom, zoomLerp);
			camHUD.zoom = FlxMath.lerp(ClientPrefs.data.cameraHudZoom, camHUD.zoom, zoomLerp);
			if (ClientPrefs.data.cameraOtherBumps)
				camOther.zoom = FlxMath.lerp(ClientPrefs.data.cameraOtherZoom, camOther.zoom, zoomLerp);
		}

		FlxG.watch.addQuick("secShit", curSection);
		FlxG.watch.addQuick("beatShit", curBeat);
		FlxG.watch.addQuick("stepShit", curStep);

		// RESET = Quick Game Over Screen
		if (!ClientPrefs.data.noReset && controls.RESET && canReset && !inCutscene && startedCountdown && !endingSong)
		{
			health = 0;
			trace("RESET = True");
		}
		doDeathCheck();

		var denseWindow:Float = 0;
		if (denseChartQueue && denseLoadPlan != null)
		{
			denseMemoryGuardTimer -= elapsed;
			if (denseMemoryGuardTimer <= 0)
			{
				denseMemoryGuardTimer = 0.5;
				denseMemoryGuardTripped = backend.ChartMemoryGuard.isNearLimit();
			}
			denseWindow = spawnTime;
			#if MODCHART_ALLOWED
			if (Manager.instance != null)
				for (line in 0...strumLines.length) denseWindow = Math.max(denseWindow, Manager.instance.getNoteSpawnTime(line, spawnTime));
			#end
			if (spawnTime == 2000 && denseWindow == spawnTime && songSpeed > 1) denseWindow /= songSpeed;
			denseWindow *= playbackRate;
			if (songSpeed < 1) denseWindow /= songSpeed;
			if (songSpeed > 0 && camHUD != null)
			{
				var viewportDiagonal = Math.sqrt(FlxG.width * FlxG.width + FlxG.height * FlxG.height) / Math.max(0.1, Math.abs(camHUD.zoom));
				var visibleWindow = (viewportDiagonal + Note.swagWidth * 2) / (0.45 * songSpeed) * playbackRate;
				denseWindow = Math.max(denseWindow, visibleWindow);
			}
			denseWindow += Math.min(0.1, Math.max(0, elapsed)) * 2000 * playbackRate;
			if (!denseMemoryGuardTripped) fillDenseQueue(Conductor.songPosition + denseWindow);
			if (denseMemoryGuardTripped)
			{
				backend.MemoryUtil.enable();
				SongLoadPlan.clear();
				denseLoadPlan = null;
				CoolUtil.showPopUp(backend.ChartMemoryGuard.MESSAGE + '\nThe chart was stopped to protect available memory.', 'Chart Memory Guard');
				MusicBeatState.switchState(states.FreeplayStateSelector.create());
				return;
			}
		}

		var queuedNote:Note = nextUnspawnNote();
		if (queuedNote != null)
		{
			var time:Float = spawnTime;
			#if MODCHART_ALLOWED
			if (Manager.instance != null)
				time = Manager.instance.getNoteSpawnTime(queuedNote.strumLineIndex >= 0 ? queuedNote.strumLineIndex : (queuedNote.mustPress ? 1 : 0), time);
			#end
			// Chart time advances playbackRate times faster than real time. Scale the
			// final Manager/fallback window so notes still enter from off-screen.
			var useDenseDefaultWindow:Bool = denseChartQueue && spawnTime == 2000 && time == spawnTime;
			time *= playbackRate;
			if (useDenseDefaultWindow && songSpeed > 1)
				time /= songSpeed;
			if(songSpeed < 1) time /= songSpeed;
			if (denseChartQueue) time = Math.max(time, denseWindow);
			if(queuedNote.multSpeed < 1) time /= queuedNote.multSpeed;

			while ((queuedNote = nextUnspawnNote()) != null && queuedNote.strumTime - Conductor.songPosition < time)
			{
				var dunceNote:Note = queuedNote;
				if (denseChartQueue)
					notes.add(dunceNote);
				else
					notes.insert(0, dunceNote);
				dunceNote.spawned = true;
				var ownerLine = getStrumLineForNote(dunceNote);
				if (ownerLine != null && (!ownerLine.visible || !ownerLine.active)) dunceNote.visible = false;

				if (!skipDenseBotplayNoteScripts())
				{
					#if LUA_ALLOWED
					if (hasLuaNoteHook('onSpawnNote'))
					callOnLuas('onSpawnNote', [findNoteIndex(dunceNote), dunceNote.noteData, dunceNote.noteType, dunceNote.isSustainNote, dunceNote.strumTime]);
					#end
					if (hasHScriptNoteHook('onSpawnNote')) callOnHScript('onSpawnNote', [dunceNote]);
				}

				if (denseChartQueue)
				{
					unspawnNotes[unspawnNoteCursor] = null;
					unspawnNoteCursor++;
				}
				else
					unspawnNotes.splice(0, 1);
			}
		}

		if (generatedMusic)
		{
			if(!inCutscene)
			{
				if(!cpuControlled)
					keysCheck();
				else
					playerDance();

				if(notes.length > 0)
				{
					if(startedCountdown)
					{
						var fakeCrochet:Float = (60 / SONG.bpm) * 1000;
						var i:Int = 0;
						while(i < notes.length)
						{
							var daNote:Note = notes.members[i];
							if(daNote == null)
							{
								i++;
								continue;
							}

							var strum:StrumNote = getStrumForNote(daNote);
							if (strum == null)
							{
								i++;
								continue;
							}
							if (!daNote.mustPress)
								daNote.updateOpponentHitState(Conductor.songPosition);
							daNote.followStrumNote(strum, fakeCrochet, songSpeed / playbackRate);

							if(daNote.strumLineIndex >= 2)
							{
								var extraLine = getStrumLineForNote(daNote);
								if (extraLine != null && extraLine.active && daNote.wasGoodHit && !daNote.hitByOpponent && !daNote.ignoreNote)
									extraNoteHit(daNote);
								else if (extraLine != null && !extraLine.active && daNote.wasGoodHit)
								{
									daNote.hitByOpponent = true;
									if (!daNote.isSustainNote) invalidateNote(daNote);
								}
							}
							else if(daNote.mustPress)
							{
								if(cpuControlled && !daNote.blockHit
									&& (daNote.canBeHit || (denseChartQueue && !isBotplayCPU() && !daNote.isSustainNote && daNote.strumTime <= Conductor.songPosition))
									&& (daNote.isSustainNote || daNote.strumTime <= Conductor.songPosition))
								{
									var realSongPosition:Float = Conductor.songPosition;
									var canHit:Bool = true;
									if (isBotplayCPU() && !daNote.isSustainNote)
									{
										var hitMs:Float = botplayCPUHitOffset(daNote);
										canHit = !Math.isNaN(hitMs);
										if (canHit)
											Conductor.songPosition = daNote.strumTime + ClientPrefs.data.ratingOffset - (hitMs * playbackRate);
									}
									else if (isBotplayCPU())
										canHit = !Math.isNaN(botplayCPUHitOffset(daNote));
									else
										Conductor.songPosition = daNote.strumTime + ClientPrefs.data.ratingOffset;

									if (canHit)
									{

										goodNoteHit(daNote);
									}
									else
										daNote.blockHit = true;
									Conductor.songPosition = realSongPosition;
								}
							}
							else if (daNote.wasGoodHit && !daNote.hitByOpponent && !daNote.ignoreNote)
								opponentNoteHit(daNote);

							if (!daNote.exists)
							{
								if (i < notes.length && notes.members[i] == daNote) i++;
								continue;
							}
							if(daNote.isSustainNote && strum.sustainReduce) daNote.clipToStrumNote(strum);

							// Kill extremely late notes and cause misses
							if (Conductor.songPosition - daNote.strumTime > noteKillOffset
								&& (!daNote.mustPress || daNote.wasGoodHit || daNote.ignoreNote
									|| Conductor.songPosition - daNote.strumTime > Conductor.safeZoneOffset * Math.max(1, daNote.lateHitMult)))
							{
								var shouldMiss:Bool = daNote.mustPress && (!cpuControlled || isBotplayCPU()) && !daNote.ignoreNote && !endingSong && (daNote.tooLate || !daNote.wasGoodHit);

								if (shouldMiss && daNote.isSustainNote && noDropPenalty)
									shouldMiss = false;

								if (shouldMiss)
									noteMiss(daNote);

								daNote.active = daNote.visible = false;
								invalidateNote(daNote);
							}
							if(daNote.exists) i++;
						}
					}
					else
					{
						notes.forEachAlive(function(daNote:Note)
						{
							daNote.canBeHit = false;
							daNote.wasGoodHit = false;
						});
					}
				}
			}
			flushDenseRatingRecalculation();
			checkEventNote();
		}

		#if debug
		if(!endingSong && !startingSong) {
			if (FlxG.keys.justPressed.ONE) {
				KillNotes();
				FlxG.sound.music.onComplete();
			}
			if(FlxG.keys.justPressed.TWO) { //Go 10 seconds into the future :O
				setSongTime(Conductor.songPosition + 10000);
				clearNotesBefore(Conductor.songPosition);
			}
		}
		#end

		if (hasGameplayScripts()) {
			setOnScripts('botPlay', cpuControlled);
			setOnScripts('botPlayCPUProfile', isBotplayCPU() ? botplayCPUProfile() : '');
		}
		if (!skipUltraDenseBotplayScripts() && (hasGameplayScripts() || MusicBeatState.hasGlobalScripts()))
			callOnScripts('onUpdatePost', [elapsed]);
		#if MODCHART_ALLOWED
		if (Manager.instance != null && Manager.instance.isRenderingNotes())
			Manager.instance.refreshFrameState();
		#end

		// Lua modcharts commonly move/scale receptors in onUpdatePost, which runs
		// after Flixel has updated grpHoldSplashes. Re-sync here so the cover is
		// rendered from the same final receptor pose instead of one frame behind.
		for (splash in grpHoldSplashes.members)
			if (splash != null && splash.exists)
				splash.refreshStrumTransform();
		updateChartDiagnostics();
	}

	private var renderedNotesText:FlxText;
	private var renderedNotesLastRefresh:Float = 0;
	function updateChartDiagnostics():Void
	{
		if (!ClientPrefs.data.showRenderedNotes) { if (renderedNotesText != null) renderedNotesText.visible = false; return; }
		if (notes == null || camHUD == null) return;
		var now = haxe.Timer.stamp();
		if (now - renderedNotesLastRefresh < 0.5) return;
		renderedNotesLastRefresh = now;
		if (renderedNotesText == null) {
			renderedNotesText = new FlxText(10, 0, FlxG.width - 20, '', 14);
			renderedNotesText.setFormat(Paths.font('vcr.ttf'), 14, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			renderedNotesText.cameras = [camOther];
			add(renderedNotesText);
		}
		var active = 0; var onscreen = 0;
		for (note in notes.members) if (note != null && note.exists && note.alive) {
			active++; if (note.visible && note.alpha > 0 && note.isOnScreen(camHUD)) onscreen++;
		}
		renderedNotesText.visible = true;
		renderedNotesText.text = 'On-screen notes: $onscreen / $active active';
		renderedNotesText.y = FlxG.height - renderedNotesText.height - 10;
	}

	override function onAudioDeviceReopened():Void
	{
		audioRecoveryPending = true;
	}

	// Health icon updaters
	public dynamic function updateIconsScale(elapsed:Float)
		HealthIconHud.scale(elapsed, playbackRate, iconP1, iconP2, iconGF);

	public dynamic function updateIconsPosition()
	{
		if (healthBar == null)
			return;

		var section:Null<SwagSection> = currentSongSection();
		var isGFSinging:Bool = section != null && section.gfSection == true;
		var center:Null<Float> = null;
		if (ClientPrefs.data.smoothHealthBug && healthBar.bounds != null && healthBar.bounds.min != null && healthBar.bounds.max != null)
		{
			var min:Float = healthBar.bounds.min;
			var max:Float = healthBar.bounds.max;
			if (max > min && Math.isFinite(smoothBugHealth))
			{
				var overflow:Float = smoothBugHealth - FlxMath.bound(smoothBugHealth, min, max);
				center = healthBar.barCenter + (healthBar.leftToRight ? 1 : -1) * healthBar.barWidth * overflow / (max - min);
			}
		}
		HealthIconHud.position(healthBar, isGFSinging, gfIconSide, gfIconSwapOnSing, iconP1, iconP2, iconGF, center);
	}

	/**
	 * The conductor can advance one section after the final chart section while
	 * the song-end transition is still running. Never index SONG.notes directly
	 * from frame/update paths: Android's generated array access throws there.
	 */
	inline function currentSongSection():Null<SwagSection>
	{
		if (SONG == null || SONG.notes == null || curSection < 0 || curSection >= SONG.notes.length)
			return null;
		return SONG.notes[curSection];
	}

	function updateIconAnimations():Void
		HealthIconHud.frames(healthBar, gfIconSide, iconP1, iconP2, iconGF);

	function set_health(value:Float):Float // You can alter how icon animations work here
	{
		value = FlxMath.roundDecimal(value, 5); //Fix Float imprecision
		if(healthBar == null || !healthBar.enabled || healthBar.valueFunction == null)
		{
			health = value;
			return health;
		}

		// update health bar
		health = value;
		var newPercent:Null<Float> = FlxMath.remapToRange(FlxMath.bound(healthBar.valueFunction(), healthBar.bounds.min, healthBar.bounds.max), healthBar.bounds.min, healthBar.bounds.max, 0, 100);
		healthBar.percent = (newPercent != null ? newPercent : 0);

		updateIconAnimations();
		return health;
	}

	function openPauseMenu()
	{
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		persistentDraw = true;
		paused = true;

		if(FlxG.sound.music != null) {
			FlxG.sound.music.pause();
			vocals.pause();
			opponentVocals.pause();
		}
		if(!cpuControlled)
		{
			for (note in playerStrums)
				if(note.animation.curAnim != null && note.animation.curAnim.name != 'static')
				{
					note.playAnim('static');
					note.resetAnim = 0;
				}
		}
		#if HSCRIPT_ALLOWED
		openSubState(backend.ScriptableSubstate.tryCreate('PauseSubState', new PauseSubState()));
		#else
		openSubState(new PauseSubState());
		#end

		#if DISCORD_ALLOWED
		if(autoUpdateRPC) DiscordClient.changeGameplayPresence(detailsPausedText, SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
		#end
	}

	public function openChartEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		SongLoadPlan.clear();
		chartingMode = true;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if(vocals != null)
			vocals.pause();
		if(opponentVocals != null)
			opponentVocals.pause();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence(Language.getPhrase('playstate.presence.chart_editor', 'Chart Editor'), null, null, true);
		DiscordClient.resetClientID();
		#end

		MusicBeatState.switchStateFactory(() -> new ChartingState(), ChartingState);
	}

	function openCharacterEditor()
	{
		canResync = false;
		FlxG.camera.followLerp = 0;
		persistentUpdate = false;
		paused = true;

		if(FlxG.sound.music != null)
			FlxG.sound.music.stop();
		if(vocals != null)
			vocals.pause();
		if(opponentVocals != null)
			opponentVocals.pause();

		#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end
		MusicBeatState.switchStateFactory(() -> new CharacterEditorState(SONG.player2), CharacterEditorState);
	}

	public var isDead:Bool = false; //Don't mess with this on Lua!!!
	public var gameOverTimer:FlxTimer;
	function doDeathCheck(?skipHealthCheck:Bool = false) {
		if (((skipHealthCheck && instakillOnMiss) || health <= 0) && !practiceMode && !isDead && gameOverTimer == null)
		{
			var ret:Dynamic = callOnScripts('onGameOver', null, true);
			if(ret != LuaUtils.Function_Stop)
			{
				#if WINDOWS_FUNCTIONS_ALLOWED
				psychlua.backend.WindowTweens.resetModSystemState();
				#end
				FlxG.animationTimeScale = 1;
				playerChar().stunned = true;
				deathCounter++;

				paused = true;
				canResync = false;
				canPause = false;
				#if VIDEOS_ALLOWED
				if(videoCutscene != null)
				{
					videoCutscene.destroy();
					videoCutscene = null;
				}
				#end

				persistentUpdate = false;
				persistentDraw = false;
				FlxTimer.globalManager.clear();
				FlxTween.globalManager.clear();
				FlxG.camera.filters = [];

				if(GameOverSubstate.deathDelay > 0)
				{
					gameOverTimer = new FlxTimer().start(GameOverSubstate.deathDelay, function(_)
					{
						vocals.stop();
						opponentVocals.stop();
						FlxG.sound.music.stop();
						#if HSCRIPT_ALLOWED
						openSubState(backend.ScriptableSubstate.tryCreate('GameOverSubstate', new GameOverSubstate(playerChar())));
						#else
						openSubState(new GameOverSubstate(playerChar()));
						#end
						gameOverTimer = null;
					});
				}
				else
				{
					vocals.stop();
					opponentVocals.stop();
					FlxG.sound.music.stop();
					#if HSCRIPT_ALLOWED
					openSubState(backend.ScriptableSubstate.tryCreate('GameOverSubstate', new GameOverSubstate(playerChar())));
					#else
					openSubState(new GameOverSubstate(playerChar()));
					#end
				}

				// MusicBeatState.switchStateFactory(() -> new GameOverState(boyfriend.getScreenPosition().x, boyfriend.getScreenPosition().y), GameOverState);

				#if DISCORD_ALLOWED
				// Game Over doesn't get his its variable because it's only used here
				if(autoUpdateRPC) DiscordClient.changeGameplayPresence(Language.getPhrase('playstate.presence.game_over', 'Game Over - {1}', [detailsText]),
					SONG.song + " (" + storyDifficultyText + ")", iconP2.getCharacter());
				#end
				isDead = true;
				return true;
			}
		}
		return false;
	}

	public function checkEventNote() {
		while(eventNotes.length > 0) {
			var leStrumTime:Float = eventNotes[0].strumTime;
			if(Conductor.songPosition < leStrumTime) {
				return;
			}

			var value1:String = '';
			if(eventNotes[0].value1 != null)
				value1 = eventNotes[0].value1;

			var value2:String = '';
			if(eventNotes[0].value2 != null)
				value2 = eventNotes[0].value2;

			triggerEvent(eventNotes[0].event, value1, value2, leStrumTime);
			eventNotes.shift();
		}
	}

	public function triggerEvent(eventName:String, value1:String, value2:String, strumTime:Float) {
		var flValue1:Null<Float> = Std.parseFloat(value1);
		var flValue2:Null<Float> = Std.parseFloat(value2);
		if(Math.isNaN(flValue1)) flValue1 = null;
		if(Math.isNaN(flValue2)) flValue2 = null;

		switch(eventName) {
			#if EXTRA_CONTENT
			case 'Funkin Focus Camera':
				try
				{
					var data:Dynamic = haxe.Json.parse(value1);
					var target:Int = data.char != null ? data.char : 0;
					var oldX:Float = camFollow.x;
					var oldY:Float = camFollow.y;
					isCameraOnForcedPos = true;
					if (funkinFocusTween != null) funkinFocusTween.cancel();
					switch (target)
					{
						case 0:
							if (curStage == 'sserafim') camFollow.setPosition(1430, 528.5); else moveCamera(false);
						case 1:
							if (curStage == 'sserafim') camFollow.setPosition(220, 361.5); else moveCamera(true);
						case 2:
							if (curStage == 'sserafim') camFollow.setPosition(938.5, 93); else if (gf != null) moveCameraToGirlfriend();
						case -1: camFollow.setPosition(0, 0);
					}
					var targetX:Float = camFollow.x + (data.x != null ? data.x : 0);
					var targetY:Float = camFollow.y + (data.y != null ? data.y : 0);
					var easeName:String = data.ease != null ? data.ease : 'CLASSIC';
					if (data.easeDir != null && data.easeDir != '' && Reflect.field(FlxEase, easeName + data.easeDir) != null) easeName += data.easeDir;
					var duration:Float = data.duration != null ? data.duration : 4;
					if (easeName == 'CLASSIC' || easeName == 'INSTANT' || duration <= 0)
						camFollow.setPosition(targetX, targetY);
					else
					{
						camFollow.setPosition(oldX, oldY);
						var easing:Dynamic = Reflect.field(FlxEase, easeName);
						funkinFocusTween = FlxTween.tween(camFollow, {x: targetX, y: targetY}, Conductor.stepCrochet * duration / 1000,
							{ease: easing != null ? easing : FlxEase.linear});
					}
				}
				catch (e:Dynamic) trace('Invalid Funkin camera focus: $e');

			case 'Funkin Zoom Camera':
				try
				{
					var data:Dynamic = haxe.Json.parse(value1);
					var zoom:Float = data.zoom != null ? data.zoom : 1;
					if (data.mode == 'stage') zoom *= funkinStageZoom;
					var duration:Float = data.duration != null ? data.duration : 4;
					var easeName:String = data.ease != null ? data.ease : 'linear';
					if (data.easeDir != null && data.easeDir != '' && Reflect.field(FlxEase, easeName + data.easeDir) != null) easeName += data.easeDir;
					if (funkinZoomTween != null) funkinZoomTween.cancel();
					if (easeName == 'INSTANT' || duration <= 0) defaultCamZoom = zoom;
					else
					{
						var easing:Dynamic = Reflect.field(FlxEase, easeName);
						funkinZoomTween = FlxTween.tween(this, {defaultCamZoom: zoom}, Conductor.stepCrochet * duration / 1000,
							{ease: easing != null ? easing : FlxEase.linear});
					}
				}
				catch (e:Dynamic) trace('Invalid Funkin camera zoom: $e');

			case 'Funkin Play Animation':
				try
				{
					var data:Dynamic = haxe.Json.parse(value1);
					var target:Character = switch (Std.string(data.target).toLowerCase()) {
						case 'bf' | 'boyfriend' | 'player': boyfriend;
						case 'gf' | 'girlfriend': gf;
						default: dad;
					};
					if (target != null && data.anim != null) { target.playAnim(data.anim, data.force == true); target.specialAnim = true; }
				}
				catch (e:Dynamic) trace('Invalid Funkin animation event: $e');

			#end
			case 'Hey!':
				var value:Int = 2;
				switch(value1.toLowerCase().trim()) {
					case 'bf' | 'boyfriend' | '0':
						value = 0;
					case 'gf' | 'girlfriend' | '1':
						value = 1;
				}

				if(flValue2 == null || flValue2 <= 0) flValue2 = 0.6;

				if(value != 0) {
					if(dad.curCharacter.startsWith('gf')) { //Tutorial GF is actually Dad! The GF is an imposter!! ding ding ding ding ding ding ding, dindinding, end my suffering
						dad.playAnim('cheer', true);
						dad.specialAnim = true;
						dad.heyTimer = flValue2;
					} else if (gf != null) {
						gf.playAnim('cheer', true);
						gf.specialAnim = true;
						gf.heyTimer = flValue2;
					}
				}
				if(value != 1) {
					boyfriend.playAnim('hey', true);
					boyfriend.specialAnim = true;
					boyfriend.heyTimer = flValue2;
				}

			case 'Set GF Speed':
				if(flValue1 == null || flValue1 < 1) flValue1 = 1;
				gfSpeed = Math.round(flValue1);

			case 'Add Camera Zoom':
				if(ClientPrefs.data.camZooms && FlxG.camera.zoom < 1.35 * ClientPrefs.data.cameraGameZoom) {
					if(flValue1 == null) flValue1 = 0.015;
					if(flValue2 == null) flValue2 = 0.03;

					FlxG.camera.zoom += flValue1;
					camHUD.zoom += flValue2;
					if (ClientPrefs.data.cameraOtherBumps) camOther.zoom += flValue2;
				}

			case 'Set Camera Bopping':
				if(flValue1 == null || flValue1 <= 0) flValue1 = 1;
				if(flValue2 == null) flValue2 = 1;

				cameraBopFrequency = flValue1;
				cameraBopIntensity = flValue2;
				cameraBopEnabled = cameraBopIntensity > 0;

			case 'Play Animation':
				var char:Character = dad;
				switch(value2.toLowerCase().trim()) {
					case 'bf' | 'boyfriend':
						char = boyfriend;
					case 'gf' | 'girlfriend':
						char = gf;
					default:
						if(flValue2 == null) flValue2 = 0;
						switch(Math.round(flValue2)) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.playAnim(value1, true);
					char.specialAnim = true;
				}

			case 'Camera Follow Pos':
				if(camFollow != null)
				{
					isCameraOnForcedPos = false;
					if(flValue1 != null || flValue2 != null)
					{
						isCameraOnForcedPos = true;
						if(flValue1 == null) flValue1 = 0;
						if(flValue2 == null) flValue2 = 0;
						camFollow.x = flValue1;
						camFollow.y = flValue2;
					}
				}

			case 'Alt Idle Animation':
				var char:Character = dad;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						char = gf;
					case 'boyfriend' | 'bf':
						char = boyfriend;
					default:
						var val:Int = Std.parseInt(value1);
						if(Math.isNaN(val)) val = 0;

						switch(val) {
							case 1: char = boyfriend;
							case 2: char = gf;
						}
				}

				if (char != null)
				{
					char.idleSuffix = value2;
					char.recalculateDanceIdle();
				}

			case 'Screen Shake':
				var valuesArray:Array<String> = [value1, value2];
				var targetsArray:Array<FlxCamera> = [camGame, camHUD];
				for (i in 0...targetsArray.length) {
					var split:Array<String> = valuesArray[i].split(',');
					var duration:Float = 0;
					var intensity:Float = 0;
					if(split[0] != null) duration = Std.parseFloat(split[0].trim());
					if(split[1] != null) intensity = Std.parseFloat(split[1].trim());
					if(Math.isNaN(duration)) duration = 0;
					if(Math.isNaN(intensity)) intensity = 0;

					if(duration > 0 && intensity != 0) {
						targetsArray[i].shake(intensity, duration);
					}
				}


			case 'Change Character':
				var charType:Int = 0;
				switch(value1.toLowerCase().trim()) {
					case 'gf' | 'girlfriend':
						charType = 2;
					case 'dad' | 'opponent':
						charType = 1;
					default:
						charType = Std.parseInt(value1);
						if(Math.isNaN(charType)) charType = 0;
				}

				switch(charType) {
					case 0:
						if(boyfriend.curCharacter != value2) {
							if(!boyfriendMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var lastAlpha:Float = boyfriend.alpha;
							boyfriend.alpha = 0.00001;
							boyfriend = boyfriendMap.get(value2);
							boyfriend.alpha = lastAlpha;
							iconP1.changeIcon(boyfriend.healthIcon, true, boyfriend.animatedIcon, boyfriend.iconFps);
							updateIconAnimations();
						}
						setOnScripts('boyfriendName', boyfriend.curCharacter);

					case 1:
						if(dad.curCharacter != value2) {
							if(!dadMap.exists(value2)) {
								addCharacterToList(value2, charType);
							}

							var wasGf:Bool = dad.curCharacter.startsWith('gf-') || dad.curCharacter == 'gf';
							var lastAlpha:Float = dad.alpha;
							dad.alpha = 0.00001;
							dad = dadMap.get(value2);
							if(!dad.curCharacter.startsWith('gf-') && dad.curCharacter != 'gf') {
								if(wasGf && gf != null) {
									gf.visible = true;
								}
							} else if(gf != null) {
								gf.visible = false;
							}
							dad.alpha = lastAlpha;
							iconP2.changeIcon(dad.healthIcon, true, dad.animatedIcon, dad.iconFps);
							updateIconAnimations();
						}
						setOnScripts('dadName', dad.curCharacter);

					case 2:
						if(gf != null)
						{
							if(gf.curCharacter != value2)
							{
								if(!gfMap.exists(value2)) {
									addCharacterToList(value2, charType);
								}

								var lastAlpha:Float = gf.alpha;
								gf.alpha = 0.00001;
								gf = gfMap.get(value2);
								gf.alpha = lastAlpha;
								if(iconGF != null)
									iconGF.changeIcon(gf.healthIcon, false, gf.animatedIcon, gf.iconFps);
								updateIconAnimations();
							}
							setOnScripts('gfName', gf.curCharacter);
						}
				}
				reloadHealthBarColors();

			case 'Change Scroll Speed':
				if (songSpeedType != "constant")
				{
					if(flValue1 == null) flValue1 = 1;
					if(flValue2 == null) flValue2 = 0;

					var newValue:Float = SONG.speed * ClientPrefs.getGameplaySetting('scrollspeed') * flValue1;
					if(flValue2 <= 0)
						songSpeed = newValue;
					else
						songSpeedTween = FlxTween.tween(this, {songSpeed: newValue}, flValue2 / playbackRate, {ease: FlxEase.linear, onComplete:
							function (twn:FlxTween)
							{
								songSpeedTween = null;
							}
						});
				}

			case 'Set Property':
				try
				{
					var trueValue:Dynamic = value2.trim();
					if (trueValue == 'true' || trueValue == 'false') trueValue = trueValue == 'true';
					else if (flValue2 != null) trueValue = flValue2;
					else trueValue = value2;

					var split:Array<String> = value1.split('.');
					if(split.length > 1) {
						LuaUtils.setVarInArray(LuaUtils.getPropertyLoop(split), split[split.length-1], trueValue);
					} else {
						LuaUtils.setVarInArray(this, value1, trueValue);
					}
				}
				catch(e:Dynamic)
				{
					var len:Int = e.message.indexOf('\n') + 1;
					if(len <= 0) len = e.message.length;
					#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
					addTextToDebug(Language.getPhrase('errors.script_debug.states_playstate.error_set_property_event_value', "ERROR (\"Set Property\" Event) - {1}", [e.message.substr(0, len)]), FlxColor.RED);
					#else
					FlxG.log.warn('ERROR ("Set Property" Event) - ' + e.message.substr(0, len));
					#end
				}

			case 'Play Sound':
				if(flValue2 == null) flValue2 = 1;
				FlxG.sound.play(Paths.sound(value1), flValue2);

			case 'Change BPM' | 'BPM Change':
				if (!Conductor.preciseBPM(SONG) && eventName == 'Change BPM' && flValue1 != null && flValue1 > 0)
				{
					Conductor.bpm = flValue1;
					Conductor.crochet = (60 / flValue1) * 1000;
					Conductor.stepCrochet = Conductor.crochet / 4;
					setOnScripts('curBpm', Conductor.bpm);
					setOnScripts('crochet', Conductor.crochet);
					setOnScripts('stepCrochet', Conductor.stepCrochet);
				}

			case 'Lyric Event':
				if(lyricText != null)
				{
					if(lyricTween != null)
					{
						lyricTween.cancel();
						lyricTween = null;
					}
					if(lyricBackgroundTween != null)
					{
						lyricBackgroundTween.cancel();
						lyricBackgroundTween = null;
					}

					var lyr = value1.replace('\\n', '\n').trim();
					if(lyr.length > 0)
					{
						var col = FlxColor.WHITE;
						var parts:Array<String> = value2.split('|');
						var raw = parts[0].trim();
						if(raw.length > 0)
						{
							try
							{
								col = FlxColor.fromString(raw);
							}
							catch(e:Dynamic)
							{
								col = FlxColor.WHITE;
							}
						}

						lyricText.font = Language.getFontForText(lyr, 'vcr.ttf');
						lyricText.text = lyr;
						lyricText.color = col;
						lyricText.alpha = 0;
						var bgRaw:String = parts.length > 1 ? parts[1].trim() : '';
						if(lyricBackground != null && bgRaw.length > 0)
						{
							try { lyricBackground.color = FlxColor.fromString(bgRaw); }
							catch(e:Dynamic) { lyricBackground.color = FlxColor.BLACK; }
							var padding:Float = 14;
							lyricBackground.setPosition(lyricText.x + (lyricText.width - lyricText.textField.textWidth) / 2 - padding,
								lyricText.y - padding * 0.5);
							lyricBackground.setGraphicSize(lyricText.textField.textWidth + padding * 2, lyricText.textField.textHeight + padding);
							lyricBackground.updateHitbox();
							lyricBackground.alpha = 0;
							lyricBackgroundTween = FlxTween.tween(lyricBackground, {alpha: 0.72}, 0.25, {ease: FlxEase.cubeOut,
								onComplete: function(t:FlxTween) lyricBackgroundTween = null});
						}
						else if(lyricBackground != null)
							lyricBackground.alpha = 0;
						lyricTween = FlxTween.tween(lyricText, {alpha: 1}, 0.25, {
							ease: FlxEase.cubeOut,
							onComplete: function(t:FlxTween) lyricTween = null
						});
					}
					else
					{
						if(lyricBackground != null)
							lyricBackgroundTween = FlxTween.tween(lyricBackground, {alpha: 0}, 0.4, {ease: FlxEase.cubeIn});
						lyricTween = FlxTween.tween(lyricText, {alpha: 0}, 0.4, {
							ease: FlxEase.cubeIn,
							onComplete: function(t:FlxTween)
							{
								lyricText.text = "";
								lyricTween = null;
							}
						});
					}
				}

			case 'Add Secondary Icon':
				gfIconSide = value1.toLowerCase().trim();
				gfIconSwapOnSing = (value2.toLowerCase().trim() == 'true');

				if (iconGF != null)
				{
					var valid:Bool = (gfIconSide == 'dad' || gfIconSide == 'bf');
					iconGF.visible = !ClientPrefs.data.hideHud && valid;
					iconGF.flipX = (gfIconSide == 'bf');
				}

		    case 'Change UI':
				var skinChanged:Bool = false;

				if (value1 != null && value1.trim().length > 0)
				{
					SONG.arrowSkin = value1.trim();
					skinChanged = true;
				}
				if (value2 != null && value2.trim().length > 0)
				{
					SONG.splashSkin = value2.trim();
					skinChanged = true;
				}

				if (skinChanged)
					reloadAllNotesSkin();

				callOnScripts('onUIChanged');

			case 'Change Stage UI':
				if (temporaryStageUI == null)
					temporaryStageUI = stageUI;
				var targetUI = (value1 != null) ? value1.trim() : '';
				if (targetUI.length > 0)
					stageUI = targetUI;
				else if (temporaryStageUI != null)
					stageUI = temporaryStageUI;

			    callOnScripts('onStageUIChanged');
		}

		stagesFunc(function(stage:BaseStage) stage.eventCalled(eventName, value1, value2, flValue1, flValue2, strumTime));
		callOnScripts('onEvent', [eventName, value1, value2, strumTime]);
	}

	public function moveCameraSection(?sec:Null<Int>):Void {
		if(sec == null) sec = curSection;
		if(sec < 0) sec = 0;

		if(SONG.notes[sec] == null) return;

		if (gf != null && SONG.notes[sec].gfSection)
		{
			moveCameraToGirlfriend();
			callOnScripts('onMoveCamera', ['gf']);
			return;
		}

		var isDad:Bool = (SONG.notes[sec].mustHitSection != true);
		moveCamera(isDad);
		if (isDad)
			callOnScripts('onMoveCamera', ['dad']);
		else
			callOnScripts('onMoveCamera', ['boyfriend']);
	}

	public function moveCameraToGirlfriend()
	{
		camFollow.setPosition(gf.getMidpoint().x, gf.getMidpoint().y);
		camFollow.x += gf.cameraPosition[0] + girlfriendCameraOffset[0];
		camFollow.y += gf.cameraPosition[1] + girlfriendCameraOffset[1];
		tweenCamIn();
	}

	var cameraTwn:FlxTween;
	public function moveCamera(isDad:Bool)
	{
		if(isDad)
		{
			if(dad == null) return;
			camFollow.setPosition(dad.getMidpoint().x + 150, dad.getMidpoint().y - 100);
			camFollow.x += dad.cameraPosition[0] + opponentCameraOffset[0];
			camFollow.y += dad.cameraPosition[1] + opponentCameraOffset[1];
			tweenCamIn();
		}
		else
		{
			if(boyfriend == null) return;
			camFollow.setPosition(boyfriend.getMidpoint().x - 100, boyfriend.getMidpoint().y - 100);
			camFollow.x -= boyfriend.cameraPosition[0] - boyfriendCameraOffset[0];
			camFollow.y += boyfriend.cameraPosition[1] + boyfriendCameraOffset[1];

			if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1)
			{
				cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
					function (twn:FlxTween) { cameraTwn = null; }
				});
			}
		}
	}

	public function tweenCamIn() {
		if (songName == 'tutorial' && cameraTwn == null && FlxG.camera.zoom != 1.3) {
			cameraTwn = FlxTween.tween(FlxG.camera, {zoom: 1.3}, (Conductor.stepCrochet * 4 / 1000), {ease: FlxEase.elasticInOut, onComplete:
				function (twn:FlxTween) {
					cameraTwn = null;
				}
			});
		}
	}

	public function finishSong(?ignoreNoteOffset:Bool = false):Void
	{
		updateTime = false;
		FlxG.sound.music.volume = 0;

		vocals.volume = 0;
		vocals.pause();
		opponentVocals.volume = 0;
		opponentVocals.pause();

		if(ClientPrefs.data.noteOffset <= 0 || ignoreNoteOffset) {
			endCallback();
		} else {
			finishTimer = new FlxTimer().start(ClientPrefs.data.noteOffset / 1000, function(tmr:FlxTimer) {
				endCallback();
			});
		}
	}


	public var transitioning = false;

	public static function exitToScriptedStateIfNeeded():Bool
	{
		#if HSCRIPT_ALLOWED
		var explicitTarget:String = returnToScriptedState;
		returnToScriptedState = null;

		if (Mods.launchedMod == null || Mods.launchedMod.length < 1 || !Mods.isLaunchable(Mods.launchedMod))
			return false;

		var target:String = explicitTarget;
		if (target == null || target.length < 1)
			target = scripting.ScriptedStates.activeScriptedState;
		if (target == null || target.length < 1)
			target = Mods.getEntryState(Mods.launchedMod);
		if (target == null || target.length < 1)
			return false;

		scripting.ScriptedStates.playMenuMusic(Mods.launchedMod);
		MusicBeatState.switchStateFactory(() -> new scripting.ScriptedStates.ScriptedReturnState(target, scripting.ScriptedStates.ResolveScope.LAUNCHED), scripting.ScriptedStates.ScriptedReturnState);
		return true;
		#else
		return false;
		#end
	}

	public static function setExitTarget(name:String):Void
	{
		returnToScriptedState = name;
	}

	public static function exitToState(name:String):Void
	{
		returnToScriptedState = name;
		if (exitToScriptedStateIfNeeded())
			return;

		FlxG.sound.playMusic(Paths.music('freakyMenu'), 0);
		MusicBeatState.switchState(states.FreeplayStateSelector.create());
	}

	public function endSong()
	{
		mobileControls.instance.visible = #if !android touchPad.visible = #end false;
		//Should kill you if you tried to cheat
		if(!startingSong)
		{
			notes.forEachAlive(function(daNote:Note)
			{
				if(daNote.strumTime < songLength - Conductor.safeZoneOffset)
						health -= 0.05 * healthLoss * noteDensityCount(daNote);
			});
			for (i in (denseChartQueue ? unspawnNoteCursor : 0)...unspawnNotes.length)
			{
				var daNote:Note = unspawnNotes[i];
				if(daNote != null && daNote.strumTime < songLength - Conductor.safeZoneOffset)
					health -= 0.05 * healthLoss * noteDensityCount(daNote);
			}
			if (denseChartQueue && denseLoadPlan != null)
				for (i in densePlanCursor...denseLoadPlan.notes.length)
				{
					var planned = denseLoadPlan.notes[i];
					if (planned.strumTime + ClientPrefs.data.noteOffset >= songLength - Conductor.safeZoneOffset) break;
					var penaltyNotes:Int = 1;
					if (planned.sustainLength > 0 && planned.stepCrochet > 0)
					{
						var holdTicks:Int = Math.round(planned.sustainLength / planned.stepCrochet);
						var beforeEnd:Int = Math.ceil((songLength - Conductor.safeZoneOffset - planned.strumTime - ClientPrefs.data.noteOffset) / planned.stepCrochet);
						penaltyNotes += Std.int(Math.max(0, Math.min(holdTicks, beforeEnd)));
					}
					health -= 0.05 * healthLoss * penaltyNotes;
				}
			if(doDeathCheck()) {
				return false;
			}
		}

		clearEndCountdown();
		timeBar.visible = false;
		timeTxt.visible = false;
		canPause = false;
		endingSong = true;
		camZooming = false;
		inCutscene = false;
		updateTime = false;

		deathCounter = 0;
		seenCutscene = false;

		#if ACHIEVEMENTS_ALLOWED
		var weekNoMiss:String = WeekData.getWeekFileName() + '_nomiss';
		checkForAchievement([weekNoMiss, 'ur_bad', 'ur_good', 'hype', 'two_keys', 'toastie' #if BASE_GAME_FILES, 'debugger' #end]);
		#end

		var ret:Dynamic = callOnScripts('onEndSong', null, true);
		if(ret != LuaUtils.Function_Stop && !transitioning)
		{
			var previousHighScore:Int = Song.loadedSongName != null ? Highscore.getScore(Song.loadedSongName, storyDifficulty) : 0;
			#if !switch
			var percent:Float = ratingPercent;
			if(Math.isNaN(percent)) percent = 0;
			Highscore.saveScore(Song.loadedSongName, songScore, storyDifficulty, percent);
			#end
			playbackRate = 1;

			if (!chartingMode && !isStoryMode)
			{
				if (ClientPrefs.data.resultsStateAtEnd && !cpuControlled)
				{
					trace('WENT BACK TO RESULTS??');
					new FlxTimer().start(0, function(_) {
						MusicBeatState.switchState(backend.ScriptableState.tryCreate('ResultsState', new ResultsState({
							score: songScore,
							prevHighScore: previousHighScore,
							accuracy: ratingPercent,
							peakEnabled: ClientPrefs.data.usePeakRating,
							peaks: Rating.getHits(ratingsData, 'peak'),
							sicks: Rating.getHits(ratingsData, 'sick'),
							goods: Rating.getHits(ratingsData, 'good'),
							bads: Rating.getHits(ratingsData, 'bad'),
							shits: Rating.getHits(ratingsData, 'shit'),
							misses: songMisses,
							maxCombo: maxCombo,
							totalNotes: totalNotes,
							songName: SONG.song,
							difficulty: Difficulty.getString(),
							isMod: Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0,
							modFolder: Mods.currentModDirectory,
							isPractice: practiceMode,
							ratingName: ratingName,
							ratingFC: ratingFC
						})));
					});
					transitioning = true;
					return true;
				}

				trace('WENT BACK TO FREEPLAY??');
				Mods.loadTopMod();
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

				canResync = false;
				if(!exitToScriptedStateIfNeeded())
				{
					MusicBeatState.switchState(states.FreeplayStateSelector.create());
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
				}
				changedDifficulty = false;
				transitioning = true;
				return true;
			}

			if (chartingMode)
			{
				openChartEditor();
				return false;
			}

			if (isStoryMode)
			{
				campaignScore += songScore;
				campaignMisses += songMisses;
				campaignPeaks += Rating.getHits(ratingsData, 'peak');
				campaignSicks += Rating.getHits(ratingsData, 'sick');
				campaignGoods += Rating.getHits(ratingsData, 'good');
				campaignBads += Rating.getHits(ratingsData, 'bad');
				campaignShits += Rating.getHits(ratingsData, 'shit');
				if(maxCombo > campaignMaxCombo)
					campaignMaxCombo = maxCombo;
				campaignTotalNotes += totalNotes;
				campaignSongsPlayed.push(SONG.song);
				if(!Math.isNaN(ratingPercent))
					campaignAccuracySum += ratingPercent;
				campaignSongsCount++;

				storyPlaylist.remove(storyPlaylist[0]);

				if (storyPlaylist.length <= 0)
				{
					Mods.loadTopMod();
					#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

					canResync = false;
					if (ClientPrefs.data.resultsStateAtEnd && !cpuControlled)
					{
						var weekAccuracy:Float = 0;
						if(campaignSongsCount > 0)
							weekAccuracy = campaignAccuracySum / campaignSongsCount;

						var allSongsName:String = campaignSongsPlayed.join(" + ");
						var weekRatingName:String = '';
						var weekRatingFC:String = '';

						var ratingStuff:Array<Dynamic> = PlayState.getRatingStuff();
						for (i in 0...ratingStuff.length)
						{
							if (weekAccuracy < ratingStuff[i][1])
							{
								weekRatingName = ratingStuff[i][0];
								break;
							}
						}
						if (weekRatingName == '')
							weekRatingName = ratingStuff[ratingStuff.length - 1][0];

						if (campaignMisses == 0)
						{
							var fullCombo = Rating.fullCombo(campaignPeaks, campaignSicks, campaignGoods, campaignBads, campaignShits,
								ClientPrefs.data.usePeakRating);
							if (fullCombo.length > 0) weekRatingFC = Language.getPhrase('rating_' + fullCombo.toLowerCase(), fullCombo);
						}
						else
						{
							if (campaignMisses < 2)
								weekRatingFC = Language.getPhrase('rating_smc', 'SMC');
							else if (campaignMisses < 5)
								weekRatingFC = Language.getPhrase('rating_lmc', 'LMC');
							else if (campaignMisses < 10)
								weekRatingFC = Language.getPhrase('rating_mmc', 'MMC');
							else
								weekRatingFC = Language.getPhrase('rating_clear', 'Clear');
						}

						if(!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay')) {
							StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);
							Highscore.saveWeekScore(WeekData.getWeekFileName(), campaignScore, storyDifficulty);

							FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
							FlxG.save.flush();
						}
						changedDifficulty = false;

						MusicBeatState.switchState(backend.ScriptableState.tryCreate('ResultsState', new ResultsState({
							score: campaignScore,
							prevHighScore: Highscore.getWeekScore(WeekData.getWeekFileName(), storyDifficulty),
							accuracy: weekAccuracy,
							peakEnabled: ClientPrefs.data.usePeakRating,
							peaks: campaignPeaks,
							sicks: campaignSicks,
							goods: campaignGoods,
							bads: campaignBads,
							shits: campaignShits,
							misses: campaignMisses,
							maxCombo: campaignMaxCombo,
							totalNotes: campaignTotalNotes,
							songName: allSongsName,
							difficulty: Difficulty.getString(),
							isMod: Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0,
							modFolder: Mods.currentModDirectory,
							isPractice: practiceMode,
							ratingName: weekRatingName,
							ratingFC: weekRatingFC,
							isWeek: true
						})));
					}
					else
					{
						FlxG.sound.playMusic(Paths.music('freakyMenu'));
						MusicBeatState.switchState(backend.ScriptableState.tryCreate('StoryMenuState', new StoryMenuState()));

						if(!ClientPrefs.getGameplaySetting('practice') && !ClientPrefs.getGameplaySetting('botplay')) {
							StoryMenuState.weekCompleted.set(WeekData.weeksList[storyWeek], true);
							Highscore.saveWeekScore(WeekData.getWeekFileName(), campaignScore, storyDifficulty);

							FlxG.save.data.weekCompleted = StoryMenuState.weekCompleted;
							FlxG.save.flush();
						}
					}
					changedDifficulty = false;
				}
				else
				{
					var difficulty:String = Difficulty.getFilePath();

					trace('LOADING NEXT SONG');
					trace(Paths.formatToSongPath(PlayState.storyPlaylist[0]) + difficulty);

					FlxTransitionableState.skipNextTransIn = true;
					FlxTransitionableState.skipNextTransOut = true;
					prevCamFollow = camFollow;
					// Story dialogue belongs to each song. The previous song's countdown
					// marks this static flag, so clear it before creating the next state.
					seenCutscene = false;

					Song.loadFromJson(PlayState.storyPlaylist[0] + difficulty, PlayState.storyPlaylist[0]);
					FlxG.sound.music.stop();

					canResync = false;
					LoadingState.prepareToSong();
					LoadingState.loadAndSwitchState(new PlayState(), false, false);
				}
			}
			else
			{
				trace('WENT BACK TO FREEPLAY??');
				Mods.loadTopMod();
				#if DISCORD_ALLOWED DiscordClient.resetClientID(); #end

				canResync = false;
				if(!exitToScriptedStateIfNeeded())
				{
					MusicBeatState.switchState(states.FreeplayStateSelector.create());
					FlxG.sound.playMusic(Paths.music('freakyMenu'));
				}
				changedDifficulty = false;
			}
			transitioning = true;
		}
		return true;
	}

	public function KillNotes() {
		for (daNote in notes.members)
			if (daNote != null)
			{
				daNote.active = false;
				daNote.visible = false;
				daNote.destroy();
			}
		notes.clear();
		unspawnNotes = [];
		unspawnNoteCursor = 0;
		denseLoadPlan = null;
		eventNotes = [];
	}

	public var totalPlayed:Int = 0;
	public var totalNotesHit:Float = 0.0;

	public var showCombo:Bool = false;
	public var showComboNum:Bool = true;
	public var showRating:Bool = true;

	// Stores Ratings and Combo Sprites in a group
	public var comboGroup:FlxSpriteGroup;
	public static inline final COMBO_LABEL_SCALE:Float = 0.85;
	var comboSpritePool:Array<FlxSprite> = [];
	var pooledComboSpritePool:Array<FlxSprite> = [];
	var pooledComboSpriteLife:Array<Float> = [];
	var pooledComboSpriteFadeStart:Array<Float> = [];
	var pooledRatingGraphics:Map<String, FlxGraphic> = new Map<String, FlxGraphic>();
	var pooledNumGraphics:Array<FlxGraphic> = [];
	var pooledMinusGraphic:FlxGraphic;
	var pooledComboKGraphic:FlxGraphic;
	var pooledComboMGraphic:FlxGraphic;
	var pooledComboDotGraphic:FlxGraphic;
	var pooledComboGraphic:FlxGraphic;
	var breakTimerHud:BreakTimerHud = null;
	// Stores HUD Objects in a Group
	public var uiGroup:FlxSpriteGroup;
	// Stores Note Objects in a Group
	public var noteGroup:FlxTypedGroup<FlxBasic>;

	private function cachePopUpScore()
	{
		for (rating in ratingsData)
			Paths.image(uiAsset(rating.image));
		for (i in 0...10)
			Paths.image(uiAsset('num' + i));
		Paths.image(uiAsset('k'));
		Paths.image(uiAsset('m'));
		Paths.image(uiAsset('dot'));
		Paths.image(uiAsset('combo'));
		Paths.image(uiAsset('miss'));
		Paths.image(popupMinusAsset());
		Paths.image(uiAsset('early'));
		Paths.image(uiAsset('late'));

		if (ClientPrefs.data.runOnLightVisual)
		{
			pooledRatingGraphics.clear();
			pooledNumGraphics.resize(0);
			for (rating in ratingsData)
				pooledRatingGraphics.set(rating.image, Paths.image(uiAsset(rating.image)));
			pooledRatingGraphics.set('miss', Paths.image(uiAsset('miss')));
			pooledMinusGraphic = Paths.image(popupMinusAsset());
			pooledComboKGraphic = Paths.image(uiAsset('k'));
			pooledComboMGraphic = Paths.image(uiAsset('m'));
			pooledComboDotGraphic = Paths.image(uiAsset('dot'));
			pooledComboGraphic = Paths.image(uiAsset('combo'));
			for (i in 0...10)
				pooledNumGraphics[i] = Paths.image(uiAsset('num' + i));
			for (i in 0...18)
				createPooledComboSprite();
		}
	}

	function createPooledComboSprite():FlxSprite
	{
		var spr:FlxSprite = new FlxSprite();
		spr.ID = pooledComboSpritePool.length;
		spr.exists = false;
		spr.active = false;
		spr.visible = false;
		pooledComboSpritePool.push(spr);
		pooledComboSpriteLife.push(0);
		pooledComboSpriteFadeStart.push(0);
		return spr;
	}

	function getPooledComboSprite():FlxSprite
	{
		for (spr in pooledComboSpritePool)
			if (spr != null && !spr.exists)
			{
				// Recycled sprites keep their old group index. Move each new popup to
				// the end so a newer combo is always drawn above the previous one.
				if (comboGroup != null && comboGroup.members.indexOf(spr) >= 0)
					comboGroup.remove(spr, true);
				resetComboSprite(spr);
				spr.revive();
				return spr;
			}
		return createPooledComboSprite();
	}

	function releasePooledComboSprite(spr:FlxSprite):Void
	{
		if (spr == null)
			return;

		spr.exists = false;
		spr.active = false;
		spr.visible = false;
		spr.alpha = 1;
		spr.color = FlxColor.WHITE;
		spr.velocity.set();
		spr.acceleration.set();
		if (spr.ID >= 0 && spr.ID < pooledComboSpriteLife.length)
		{
			pooledComboSpriteLife[spr.ID] = 0;
			pooledComboSpriteFadeStart[spr.ID] = 0;
		}
	}

	function setupPooledComboSprite(spr:FlxSprite, graphic:FlxGraphic, x:Float, y:Float, scale:Float, antialias:Bool, visible:Bool):Void
	{
		if (spr == null || graphic == null)
			return;

		spr.loadGraphic(graphic);
		spr.setGraphicSize(Std.int(spr.width * scale));
		spr.updateHitbox();
		if (comboGroup != null && comboGroup.members.indexOf(spr) < 0)
			comboGroup.add(spr);
		spr.x = x;
		spr.y = y;
		spr.alpha = 1;
		spr.visible = visible;
		spr.color = FlxColor.WHITE;
		spr.active = true;
		spr.exists = visible;
		spr.antialiasing = antialias;
		spr.velocity.set(0, -125 * playbackRate);
		spr.acceleration.set(0, 360 * playbackRate * playbackRate);

		if (visible)
		{
			var safeRate:Float = playbackRate <= 0 ? 1 : playbackRate;
			pooledComboSpriteLife[spr.ID] = 0.28 / safeRate;
			pooledComboSpriteFadeStart[spr.ID] = 0.16 / safeRate;
		}
	}

	function updatePooledComboSprites(elapsed:Float):Void
	{
		for (spr in pooledComboSpritePool)
		{
			if (spr == null || !spr.exists)
				continue;

			var id:Int = spr.ID;
			var life:Float = pooledComboSpriteLife[id] - elapsed;
			pooledComboSpriteLife[id] = life;
			if (life <= 0)
			{
				releasePooledComboSprite(spr);
				continue;
			}

			var fadeStart:Float = pooledComboSpriteFadeStart[id];
			if (life < fadeStart && fadeStart > 0)
				spr.alpha = life / fadeStart;
		}
	}

	function popUpScorePooled(daRating:Rating, isMiss:Bool = false, hitDiff:Float = 0):Void
	{
		if (!ClientPrefs.data.popUpRating || ClientPrefs.data.hideHud || comboGroup == null)
			return;

		var antialias:Bool = ClientPrefs.data.antialiasing;
		if (stageUI != "normal")
			antialias = !isPixelStage;

		var placement:Float = FlxG.width * 0.35;
		var ratingScale:Float = PlayState.isPixelStage ? daPixelZoom * 0.85 : 0.7;
		var numScale:Float = PlayState.isPixelStage ? daPixelZoom : 0.5;
		var rating:FlxSprite = getPooledComboSprite();
		var ratingGraphic = pooledRatingGraphics.get(isMiss ? 'miss' : daRating.image);
		setupPooledComboSprite(rating, ratingGraphic, placement - 40 + ClientPrefs.data.comboOffset[0],
			(FlxG.height - (ratingGraphic != null ? ratingGraphic.height : 0)) * 0.5 - 60 - ClientPrefs.data.comboOffset[1], ratingScale, antialias, showRating);

		var popupCount:Int = isMiss ? songMisses : combo;
		var comboStr:String = !isMiss && popupCount >= 10000 && ClientPrefs.data.showMinusDotKM
			? formatComboCount(popupCount)
			: (ClientPrefs.data.dynamicCombo ? Std.string(popupCount) : Std.string(popupCount).lpad('0', 3));
		if (!isMiss && showCombo && pooledComboGraphic != null)
		{
			var comboSpr:FlxSprite = getPooledComboSprite();
			setupPooledComboSprite(comboSpr, pooledComboGraphic, placement + (43 * (comboStr.length - 1)) - 40 + ClientPrefs.data.comboLabelOffset[0],
				(FlxG.height - pooledComboGraphic.height) * 0.5 + 60 - ClientPrefs.data.comboLabelOffset[1], ratingScale * COMBO_LABEL_SCALE, antialias, true);
		}

		if (!showComboNum || (!isMiss && combo > 0 && combo < 10))
		{
			if (!isMiss)
				addTiming(rating, hitDiff, antialias);
			return;
		}
		for (i in 0...(comboStr.length + (isMiss ? 1 : 0)))
		{
			var isMinus:Bool = isMiss && i == 0;
			var character:String = isMinus ? '-' : comboStr.charAt(i - (isMiss ? 1 : 0));
			var digit:Null<Int> = isMinus ? null : Std.parseInt(character);
			var graphic:FlxGraphic = switch (character)
			{
				case '-': ClientPrefs.data.showMinusDotKM ? pooledMinusGraphic : null;
				case '.': ClientPrefs.data.showMinusDotKM ? pooledComboDotGraphic : null;
				case 'k': ClientPrefs.data.showMinusDotKM ? pooledComboKGraphic : null;
				case 'M': ClientPrefs.data.showMinusDotKM ? pooledComboMGraphic : null;
				default: digit != null && digit >= 0 && digit <= 9 ? pooledNumGraphics[digit] : null;
			};
			if (graphic == null)
				continue;

			var numScore:FlxSprite = getPooledComboSprite();
			setupPooledComboSprite(numScore, graphic, placement + (43 * i) - 90 + ClientPrefs.data.comboOffset[2],
				(FlxG.height - graphic.height) * 0.5 + 80 - ClientPrefs.data.comboOffset[3], numScale, antialias, true);
			numScore.velocity.x = ClientPrefs.data.comboStacking ? 0 : FlxG.random.float(-3, 3) * playbackRate;
			if (isMiss) numScore.color = 0xFFB060FF;
		}
		if (!isMiss)
			addTiming(rating, hitDiff, antialias);
	}

	inline static function uiAsset(name:String):String
		return Paths.getUIPath(name);

	public static function formatComboCount(value:Int):String
	{
		if (value < 10000)
			return Std.string(value);
		if (value >= 1000000)
		{
			var tenths:Int = Math.floor(value / 100000);
			return '${Std.int(tenths / 10)}.${tenths % 10}M';
		}
		var tenths:Int = Math.floor(value / 100);
		return '${Std.int(tenths / 10)}.${tenths % 10}k';
	}

	public static function comboCharacterAsset(character:String):String
	{
		if (!ClientPrefs.data.showMinusDotKM && (character == '.' || character == 'k' || character == 'M'))
			return null;

		return switch (character)
		{
			case '.': uiAsset('dot');
			case 'k': uiAsset('k');
			case 'M': uiAsset('m');
			default: uiAsset('num' + character);
		}
	}

	function getComboSprite():FlxSprite
	{
		for (spr in comboSpritePool)
		{
			if (spr != null && !spr.exists)
			{
				spr.revive();
				if (comboGroup != null && comboGroup.members.indexOf(spr) >= 0)
					comboGroup.remove(spr, true);
				resetComboSprite(spr);
				return spr;
			}
		}

		var spr = new FlxSprite();
		comboSpritePool.push(spr);
		resetComboSprite(spr);
		return spr;
	}

	inline function resetComboSprite(spr:FlxSprite):Void
	{
		FlxTween.cancelTweensOf(spr);
		FlxTween.cancelTweensOf(spr.scale);
		spr.alpha = 1;
		spr.angle = 0;
		spr.color = FlxColor.WHITE;
		spr.visible = true;
		spr.active = true;
		spr.velocity.set();
		spr.acceleration.set();
		spr.scale.set(1, 1);
	}

	inline function releaseComboSprite(spr:FlxSprite):Void
	{
		if (spr == null)
			return;
		FlxTween.cancelTweensOf(spr);
		FlxTween.cancelTweensOf(spr.scale);
		spr.kill();
		spr.alpha = 1;
	}

	function popupMinusAsset():String
	{
		var custom = uiAsset('minus');
		return Paths.fileExists('images/$custom.png', IMAGE) ? custom : (isPixelStage ? 'pixelUI/minus-pixel' : 'minus');
	}

	function initBreakTimerHud():Void
	{
		if (!ClientPrefs.data.breakTimer || breakTimerHud != null)
			return;

		breakTimerHud = new BreakTimerHud(camHUD);
		breakTimerHud.addTo(this);
		if (denseChartQueue && denseLoadPlan != null)
			breakTimerHud.cacheNoteTimes(denseBreakTimerTimes());
		else
			breakTimerHud.cacheNotes(unspawnNotes);
	}

	private function denseBreakTimerTimes():Array<Float>
	{
		var times:Array<Float> = [];
		var last:Float = -1;
		var lastStored:Float = -1;
		for (prepared in denseLoadPlan.notes)
		{
			if (!prepared.gottaHit)
				continue;
			var time:Float = prepared.strumTime + ClientPrefs.data.noteOffset;
			if (last < 0)
			{
				times.push(time);
				lastStored = time;
			}
			else if (time - last >= 2000)
			{
				if (last != lastStored)
					times.push(last);
				times.push(time);
				lastStored = time;
			}
			last = time;
		}
		return times;
	}

	function refreshBreakTimerVisualStyle():Void
	{
		if (breakTimerHud != null)
			breakTimerHud.refreshVisualStyle();
	}

	inline function strumCenterX(strum:StrumNote):Float
		return strum.x + strum.width * 0.5;

	inline function strumTopY(strum:StrumNote):Float
		return strum.y;

	function updateEndCountdown(curTime:Float):Void
	{
		if (!ClientPrefs.data.endCountdown)
		{
			clearEndCountdown();
			return;
		}

		var secs:Int = ClientPrefs.data.endCountSecs;
		if (secs <= 0)
		{
			clearEndCountdown();
			return;
		}

		var timeLeft:Int = Math.floor((songLength - curTime) / 1000);
		if (timeLeft > secs || timeLeft <= 0)
		{
			clearEndCountdown();
			return;
		}

		if (endCountdownText == null)
		{
			endCountdownText = new FlxText(0, 0, 0, "", 40);
			endCountdownText.setFormat(Paths.font("vcr.ttf"), 40, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			endCountdownText.cameras = [camOther];
			endCountdownText.scrollFactor.set();
			endCountdownText.borderSize = 3;
			add(endCountdownText);
		}

		if (lastEndCountdown != timeLeft)
		{
			endCountdownText.text = Std.string(timeLeft);
			endCountdownText.updateHitbox();
			endCountdownText.x = FlxG.width * 0.5 - endCountdownText.width * 0.5;
			endCountdownText.y = FlxG.height * 0.5 - 150;

			if (endCountdownTween != null)
				endCountdownTween.cancel();
			endCountdownText.scale.set(2, 2);
			endCountdownTween = FlxTween.tween(endCountdownText.scale, {x: 1, y: 1}, 0.25, {
				ease: FlxEase.circOut,
				onComplete: function(_) endCountdownTween = null
			});
			lastEndCountdown = timeLeft;
		}
	}

	function clearEndCountdown():Void
	{
		if (endCountdownTween != null)
		{
			endCountdownTween.cancel();
			endCountdownTween = null;
		}
		lastEndCountdown = -1;
		if (endCountdownText != null)
		{
			remove(endCountdownText);
			endCountdownText.destroy();
			endCountdownText = null;
		}
	}

	function addTiming(rating:FlxSprite, hitDiff:Float, antialias:Bool):Void
	{
		if ((cpuControlled && !isBotplayCPU()) || rating == null || comboGroup == null || (!ClientPrefs.data.showTimingTags && !ClientPrefs.data.showHitMs))
			return;

		var early:Bool = hitDiff > 0;
		var color:FlxColor = early ? 0xFF66D9FF : 0xFFFFD166;
		var showTag:Bool = ClientPrefs.data.showTimingTags && Math.abs(hitDiff) >= Math.max(1, Conductor.safeZoneOffset * 0.5);

		if (showTag)
		{
			var tag:FlxSprite = getComboSprite().loadGraphic(Paths.image(uiAsset(early ? 'early' : 'late')));
			comboGroup.add(tag);
			tag.setGraphicSize(Std.int(Math.max(1, rating.width * 0.48)));
			tag.updateHitbox();
			tag.x = early ? rating.x - tag.width * 0.18 : rating.x + rating.width - tag.width * 0.82;
			tag.y = rating.y - tag.height * 0.82;
			tag.angle = early ? -18 : 18;
			tag.antialiasing = antialias;
			tag.velocity.set(rating.velocity.x, rating.velocity.y);
			tag.acceleration.set(rating.acceleration.x, rating.acceleration.y);
			FlxTween.tween(tag, {alpha: 0}, 0.2 / playbackRate, {
				startDelay: Conductor.crochet * 0.001 / playbackRate,
				onComplete: function(twn:FlxTween) releaseComboSprite(tag)
			});
		}

		if (ClientPrefs.data.showHitMs)
		{
			if (msTxt == null)
			{
				msTxt = new FlxText(0, 0, 96, "", 18);
				msTxt.setFormat(Paths.font("vcr.ttf"), 18, color, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
				msTxt.borderSize = 1.25;
			}
			if (msTween != null)
				msTween.cancel();
			if (msDropTween != null)
				msDropTween.cancel();
			if (comboGroup.members.indexOf(msTxt) < 0)
				comboGroup.add(msTxt);

			msTxt.text = Language.getPhrase('playstate.hud.milliseconds', '{1}ms', [Std.int(Math.round(hitDiff))]);
			msTxt.color = color;
			msTxt.alpha = 1;
			msTxt.visible = true;
			msTxt.x = FlxG.width * 0.35 - msTxt.fieldWidth * 0.5 + ClientPrefs.data.hitMsOffset[0];
			var targetY:Float = FlxG.height * 0.5 + 8 - ClientPrefs.data.hitMsOffset[1];
			msTxt.y = targetY - 12;
			msTxt.velocity.set();
			msTxt.acceleration.set();
			msDropTween = FlxTween.tween(msTxt, {y: targetY}, 0.12 / playbackRate, {ease: FlxEase.quadOut, onComplete: function(_) msDropTween = null});
			msTween = FlxTween.tween(msTxt, {alpha: 0}, 0.2 / playbackRate, {
				startDelay: 0.22 / playbackRate,
				onComplete: function(twn:FlxTween)
				{
					if (comboGroup != null && msTxt != null)
						comboGroup.remove(msTxt, true);
					if (msTxt != null)
						msTxt.visible = false;
					msTween = null;
				}
			});
		}
	}

	function showMissPopup():Void
	{
		popUpScore(null, true);
	}

	function clearComboPopups():Void
	{
		if (comboGroup == null || comboGroup.members.length == 0)
			return;

		if (msTxt != null && comboGroup.members.indexOf(msTxt) >= 0)
		{
			if (msTween != null)
			{
				msTween.cancel();
				msTween = null;
			}
			if (msDropTween != null)
			{
				msDropTween.cancel();
				msDropTween = null;
			}
			comboGroup.remove(msTxt, true);
			msTxt.visible = false;
			msTxt.alpha = 0;
		}

		for (spr in comboGroup.members)
		{
			if (spr == null || spr == msTxt || !spr.exists)
				continue;

			FlxTween.cancelTweensOf(spr);
			if (spr.scale != null) FlxTween.cancelTweensOf(spr.scale);
			if (ClientPrefs.data.runOnLightVisual)
				if (spr.ID >= 0 && spr.ID < pooledComboSpritePool.length && pooledComboSpritePool[spr.ID] == spr)
				{
					releasePooledComboSprite(spr);
					continue;
				}
			releaseComboSprite(spr);
		}
	}

	private function popUpScore(note:Note = null, isMiss:Bool = false):Void
	{
		if (!isMiss && note == null) return;
		var density:Int = noteDensityCount(note);
		var suppressDenseVisuals:Bool = denseChartQueue && !isMiss && denseHitVisualsThisFrame >= 1;
		if (denseChartQueue && !isMiss)
			denseHitVisualsThisFrame++;
		var hitDiff:Float = isMiss ? 0 : (note.strumTime - Conductor.songPosition + ClientPrefs.data.ratingOffset) / playbackRate;
		var noteDiff:Float = Math.abs(hitDiff);
		if (!isMiss) vocals.volume = 1;
		var lightHitVisuals:Bool = ClientPrefs.data.runOnLightVisual;

		if (!suppressDenseVisuals && !lightHitVisuals
			&& (skipDenseBotplayNoteScripts() || !ClientPrefs.data.comboStacking || ClientPrefs.data.nfRatingStyle))
			clearComboPopups();

		var placement:Float = FlxG.width * 0.35;
		var score:Int = if (ClientPrefs.data.systemScoreMultiplier == 'Codename') 300 else 350;

		//tryna do MS based judgment due to popular demand
		var daRating:Rating = isMiss ? null : Conductor.judgeNote(ratingsData, noteDiff);

		if (!isMiss)
		{
			totalNotesHit += daRating.ratingMod * density;
			note.ratingMod = daRating.ratingMod;
			if (!note.ratingDisabled)
			{
				daRating.hits += density;
				if (judgementCounter != null) judgementCounter.record(daRating.name, daRating.hits);
			}
			note.rating = daRating.name;
			score = daRating.score;

			if(!suppressDenseVisuals && !lightHitVisuals && daRating.noteSplash && !note.noteSplashData.disabled)
				spawnNoteSplashOnNote(note);

			if(!cpuControlled || isBotplayCPU()) {
				songScore += score * density;
				if(!note.ratingDisabled)
				{
					if (!perfectBonusHit(daRating.name))
						lockAccuracyBonus();
					songHits += density;
					totalPlayed += density;
					hitTimes.push({time: Conductor.songPosition, count: density});
					requestRatingRecalculation(false);

					if (perfectMode && !practiceMode && !perfectBonusHit(daRating.name))
						doDeathCheck(true);
				}
				if (ClientPrefs.data.badShitBreakCombo && (daRating.name == 'bad' || daRating.name == 'shit'))
				{
					combo = 0;
					isMiss = true;
				}
			}
		}
		if (suppressDenseVisuals)
			return;
		if (isMiss && (!ClientPrefs.data.popUpRating || ClientPrefs.data.hideHud || comboGroup == null)) return;

		if (lightHitVisuals)
		{
			popUpScorePooled(daRating, isMiss, hitDiff);
			return;
		}
		var antialias:Bool = ClientPrefs.data.antialiasing;
		if (stageUI != "normal")
		{
			antialias = !isPixelStage;
		}

		if (ClientPrefs.data.popUpRating || ClientPrefs.data.showTimingTags || ClientPrefs.data.showHitMs)
		{
			var rating:FlxSprite = getComboSprite();
			rating.loadGraphic(Paths.image(uiAsset(isMiss ? 'miss' : daRating.image)));
			rating.screenCenter();
			rating.x = placement - 40;
			rating.y -= 60;
			rating.acceleration.y = 550 * playbackRate * playbackRate;
			rating.velocity.y = -(ClientPrefs.data.comboStacking ? 160 : FlxG.random.int(140, 175)) * playbackRate;
			rating.velocity.x = ClientPrefs.data.comboStacking ? 0 : -FlxG.random.int(0, 10) * playbackRate;
			if (ClientPrefs.data.nfRatingStyle)
			{
				rating.velocity.set(0, 0);
				rating.acceleration.set(0, 0);
			}
			rating.visible = (ClientPrefs.data.popUpRating && !ClientPrefs.data.hideHud && showRating);
			rating.x += ClientPrefs.data.comboOffset[0];
			rating.y -= ClientPrefs.data.comboOffset[1];
			rating.antialiasing = antialias;
			var comboSpr:FlxSprite = getComboSprite().loadGraphic(Paths.image(uiAsset('combo')));
			comboSpr.screenCenter();
			comboSpr.x = placement;
			comboSpr.acceleration.y = (ClientPrefs.data.comboStacking ? 250 : FlxG.random.int(200, 300)) * playbackRate * playbackRate;
			comboSpr.velocity.y = -(ClientPrefs.data.comboStacking ? 150 : FlxG.random.int(140, 160)) * playbackRate;
			if (ClientPrefs.data.nfRatingStyle)
			{
				comboSpr.velocity.set(0, 0);
				comboSpr.acceleration.set(0, 0);
			}
			comboSpr.visible = (!isMiss && ClientPrefs.data.popUpRating && !ClientPrefs.data.hideHud && showCombo);
			comboSpr.y -= ClientPrefs.data.comboLabelOffset[1];
			comboSpr.antialiasing = antialias;
			comboSpr.y += 60;
			comboSpr.velocity.x = ClientPrefs.data.comboStacking ? 0 : FlxG.random.int(1, 10) * playbackRate;
			if (!PlayState.isPixelStage)
			{
				rating.setGraphicSize(Std.int(rating.width * 0.7));
				comboSpr.setGraphicSize(Std.int(comboSpr.width * 0.7 * COMBO_LABEL_SCALE));
			}
			else
			{
				rating.setGraphicSize(Std.int(rating.width * daPixelZoom * 0.85));
				comboSpr.setGraphicSize(Std.int(comboSpr.width * daPixelZoom * 0.85 * COMBO_LABEL_SCALE));
			}

			comboSpr.updateHitbox();
			rating.updateHitbox();
			comboGroup.add(rating);
			if (showCombo)
				comboGroup.add(comboSpr);

			var daLoop:Int = 0;
			var xThing:Float = 0;
			var popupCount:Int = isMiss ? songMisses : combo;
			var comboStr:String = !isMiss && popupCount >= 10000 && ClientPrefs.data.showMinusDotKM
				? formatComboCount(popupCount)
				: (ClientPrefs.data.dynamicCombo ? Std.string(popupCount) : Std.string(popupCount).lpad('0', 3));
			for (i in 0...(comboStr.length + (isMiss ? 1 : 0)))
			{
				var isMinus:Bool = isMiss && i == 0;
				if (isMinus && !ClientPrefs.data.showMinusDotKM)
					continue;
				var numberAsset:String = isMinus ? popupMinusAsset() : comboCharacterAsset(comboStr.charAt(i - (isMiss ? 1 : 0)));
			if (numberAsset == null)
				continue;
				var numScore:FlxSprite = getComboSprite().loadGraphic(Paths.image(numberAsset));
				if (isMiss) numScore.color = 0xFFB060FF;
				numScore.screenCenter();
				numScore.x = placement + (43 * daLoop) - 90 + ClientPrefs.data.comboOffset[2];
				numScore.y += 80 - ClientPrefs.data.comboOffset[3];

				if (!PlayState.isPixelStage)
					numScore.setGraphicSize(Std.int(numScore.width * 0.5));
				else
					numScore.setGraphicSize(Std.int(numScore.width * daPixelZoom));
				numScore.updateHitbox();

				numScore.acceleration.y = (ClientPrefs.data.comboStacking ? 250 : FlxG.random.int(200, 300)) * playbackRate * playbackRate;
				numScore.velocity.y = -(ClientPrefs.data.comboStacking ? 150 : FlxG.random.int(140, 160)) * playbackRate;
				numScore.velocity.x = ClientPrefs.data.comboStacking ? 0 : FlxG.random.float(-5, 5) * playbackRate;
				if (ClientPrefs.data.nfRatingStyle)
				{
					numScore.velocity.set(0, 0);
					numScore.acceleration.set(0, 0);
				}
				numScore.visible = ClientPrefs.data.popUpRating && !ClientPrefs.data.hideHud && showComboNum
					&& (isMiss || combo >= 10 || combo == 0);
				numScore.antialiasing = antialias;
				if (showComboNum)
					comboGroup.add(numScore);

				if (ClientPrefs.data.nfRatingStyle)
					FlxTween.tween(numScore.scale, {x: numScore.scale.x * 0.88, y: numScore.scale.y * 0.88}, 0.12 / playbackRate, {ease: FlxEase.quadOut});

				FlxTween.tween(numScore, {alpha: 0}, 0.2 / playbackRate, {
					onComplete: function(tween:FlxTween)
					{
						releaseComboSprite(numScore);
					},
					startDelay: Conductor.crochet * (ClientPrefs.data.nfRatingStyle ? 0.0016 : 0.002) / playbackRate
				});

				daLoop++;
				if (numScore.x > xThing)
					xThing = numScore.x;
			}
			comboSpr.x = xThing + 50 - ClientPrefs.data.comboOffset[2] + ClientPrefs.data.comboLabelOffset[0];
			if (ClientPrefs.data.nfRatingStyle)
			{
				rating.scale.scale(1.16);
				comboSpr.scale.scale(1.1);
				FlxTween.tween(rating.scale, {x: rating.scale.x / 1.16, y: rating.scale.y / 1.16}, 0.12 / playbackRate, {ease: FlxEase.quadOut});
				FlxTween.tween(comboSpr.scale, {x: comboSpr.scale.x / 1.1, y: comboSpr.scale.y / 1.1}, 0.12 / playbackRate, {ease: FlxEase.quadOut});
			}
			if (!isMiss) addTiming(rating, hitDiff, antialias);
			FlxTween.tween(rating, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween)
				{
					releaseComboSprite(rating);
				},
				startDelay: Conductor.crochet * (ClientPrefs.data.nfRatingStyle ? 0.0016 : 0.001) / playbackRate
			});

			FlxTween.tween(comboSpr, {alpha: 0}, 0.2 / playbackRate, {
				onComplete: function(tween:FlxTween)
				{
					releaseComboSprite(comboSpr);
				},
				startDelay: Conductor.crochet * (ClientPrefs.data.nfRatingStyle ? 0.0016 : 0.002) / playbackRate
			});
		}
	}

	public var strumsBlocked:Array<Bool> = [];
	private var hitCandidates:Array<Note> = [];
	private var inputCheckDepth:Int = 0;
	private var inputBuffers:Array<{hold:Array<Bool>, press:Array<Bool>, release:Array<Bool>}> = [];
	private function onKeyPress(event:KeyboardEvent):Void
	{

		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);

		if (!controls.controllerMode)
		{
			#if debug
			//Prevents crash specifically on debug without needing to try catch shit
			@:privateAccess if (!FlxG.keys._keyListMap.exists(eventKey)) return;
			#end

			if(FlxG.keys.checkStatus(eventKey, JUST_PRESSED)) keyPressed(key);
		}
	}

	private function keyPressed(key:Int)
	{
		if(cpuControlled || paused || inCutscene || key < 0 || key >= playerStrums.length || !generatedMusic || endingSong || playerChar().stunned) return;
		if (recoverSongStall()) return;

		if(keyViewer != null)
			keyViewer.keyPressed(key);

		var ret:Dynamic = callOnScripts('onKeyPressPre', [key]);
		if(ret == LuaUtils.Function_Stop) return;
		if (strumsBlocked[key] != true)
			backend.Hitsound.playKey();

		// more accurate hit time for the ratings?
		var lastTime:Float = Conductor.songPosition;
		if(!startingSong && FlxG.sound.music != null && Conductor.songPosition >= 0)
			Conductor.songPosition = FlxG.sound.music.time + Conductor.offset;

		// obtain notes that the player can hit
		var plrInputNotes = hitCandidates;
		plrInputNotes.resize(0);
		for (n in notes.members)
		{
			var canHit:Bool = n != null && !strumsBlocked[n.noteData] && n.canBeHit && n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit;
			if (canHit && !n.isSustainNote && n.noteData == key)
				plrInputNotes.push(n);
		}
		plrInputNotes.sort(sortHitNotes);
		var funnyNote:Note = plrInputNotes.length > 0 ? plrInputNotes[0] : null;
		var doubleNote:Note = plrInputNotes.length > 1 ? plrInputNotes[1] : null;
		// Release candidate references before any script can recursively dispatch input.
		plrInputNotes.resize(0);

		if (funnyNote != null) {
			if (doubleNote != null) {
				if (doubleNote.noteData == funnyNote.noteData) {
					// if the note has a 0ms distance (is on top of the current note), kill it
					if (!denseChartQueue && Math.abs(doubleNote.strumTime - funnyNote.strumTime) < 1.0)
						invalidateNote(doubleNote);
					else if (doubleNote.strumTime < funnyNote.strumTime)
					{
						// replace the note if its ahead of time (or at least ensure "doubleNote" is ahead)
						funnyNote = doubleNote;
					}
				}
			}
			goodNoteHit(funnyNote);
		}
		else
		{
			if (ClientPrefs.data.ghostTapping)
				callOnScripts('onGhostTap', [key]);
			else
				noteMissPress(key);
		}

		// Needed for the  "Just the Two of Us" achievement.
		//									- Shadow Mario
		if(!keysPressed.contains(key)) keysPressed.push(key);

		//more accurate hit time for the ratings? part 2 (Now that the calculations are done, go back to the time it was before for not causing a note stutter)
		Conductor.songPosition = lastTime;

		var spr:StrumNote = playerStrums.members[key];
		if(strumsBlocked[key] != true && spr != null && spr.animation.curAnim.name != 'confirm')
		{
			spr.playAnim('pressed');
			spr.resetAnim = 0;
		}
		callOnScripts('onKeyPress', [key]);
	}

	public static function sortHitNotes(a:Note, b:Note):Int
	{
		if (a.lowPriority && !b.lowPriority)
			return 1;
		else if (!a.lowPriority && b.lowPriority)
			return -1;

		return FlxSort.byValues(FlxSort.ASCENDING, a.strumTime, b.strumTime);
	}

	private function onKeyRelease(event:KeyboardEvent):Void
	{
		var eventKey:FlxKey = event.keyCode;
		var key:Int = getKeyFromEvent(keysArray, eventKey);
		if(!controls.controllerMode && key > -1) keyReleased(key);
	}

	private function keyReleased(key:Int)
	{
		if(cpuControlled || !startedCountdown || paused || key < 0 || key >= playerStrums.length) return;

		if(keyViewer != null)
			keyViewer.keyReleased(key);

		var ret:Dynamic = callOnScripts('onKeyReleasePre', [key]);
		if(ret == LuaUtils.Function_Stop) return;

		var spr:StrumNote = playerStrums.members[key];
		if(spr != null)
		{
			spr.playAnim('static');
			spr.resetAnim = 0;
			for (splash in grpHoldSplashes.members)
				if (splash != null && splash.exists && splash.strumNote == spr)
					splash.finishHold();
		}
		callOnScripts('onKeyRelease', [key]);
	}

	public static function getKeyFromEvent(arr:Array<String>, key:FlxKey):Int
	{
		if(key != NONE)
		{
			for (i in 0...arr.length)
			{
				var note:Array<FlxKey> = Controls.instance.getKeyboardBind(arr[i]);
				if (note == null) continue;
				for (noteKey in note)
					if(key == noteKey)
						return i;
			}
		}
		return -1;
	}

	private function onButtonPress(button:TouchButton):Void
	{
		if (button.IDs.filter(id -> id.toString().startsWith("EXTRA")).length > 0)
			return;

		var buttonCode:Int = (button.IDs[0].toString().startsWith('NOTE')) ? button.IDs[0] : button.IDs[1];
		callOnScripts('onButtonPressPre', [buttonCode]);
		if (button.justPressed) keyPressed(buttonCode);
		callOnScripts('onButtonPress', [buttonCode]);
	}

	private function onButtonRelease(button:TouchButton):Void
	{
		if (button.IDs.filter(id -> id.toString().startsWith("EXTRA")).length > 0)
			return;

		var buttonCode:Int = (button.IDs[0].toString().startsWith('NOTE')) ? button.IDs[0] : button.IDs[1];
		callOnScripts('onButtonReleasePre', [buttonCode]);
		if(buttonCode > -1) keyReleased(buttonCode);
		callOnScripts('onButtonRelease', [buttonCode]);
	}

	// Hold notes
	private function keysCheck():Void
	{
		// Scripts can reenter input handling; each depth owns its snapshot.
		if (inputCheckDepth == inputBuffers.length)
			inputBuffers.push({hold: [], press: [], release: []});
		var buffer = inputBuffers[inputCheckDepth++];
		try
		{
			checkKeysWithBuffers(buffer.hold, buffer.press, buffer.release);
		}
		catch (error:Dynamic)
		{
			inputCheckDepth--;
			throw error;
		}
		inputCheckDepth--;
	}

	private function checkKeysWithBuffers(holdArray:Array<Bool>, pressArray:Array<Bool>, releaseArray:Array<Bool>):Void
	{
		// HOLDING
		if (holdArray.length != keysArray.length)
		{
			holdArray.resize(keysArray.length);
			pressArray.resize(keysArray.length);
			releaseArray.resize(keysArray.length);
		}
		for (i in 0...keysArray.length)
		{
			var key:String = keysArray[i];
			holdArray[i] = controls.pressed(key);
			pressArray[i] = controls.justPressed(key);
			releaseArray[i] = controls.justReleased(key);

			#if mobile
			if (mobileControls != null && mobileControls.instance != null && i < 4)
			{
				var mobileButtonID:MobileInputID = cast i;
				if (mobileControls.instance.buttonPressed(mobileButtonID))
					holdArray[i] = true;
				if (mobileControls.instance.buttonJustPressed(mobileButtonID))
					pressArray[i] = true;
				if (mobileControls.instance.buttonJustReleased(mobileButtonID))
					releaseArray[i] = true;
			}
			#end
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if(controls.controllerMode && pressArray.contains(true))
			for (i in 0...pressArray.length)
				if(pressArray[i] && strumsBlocked[i] != true)
					keyPressed(i);

		if (startedCountdown && !inCutscene && !playerChar().stunned && generatedMusic)
		{
			if (notes.length > 0 && holdArray.contains(true)) {
				for (n in notes) { // I can't do a filter here, that's kinda awesome
					var canHit:Bool = (n != null && !strumsBlocked[n.noteData] && n.canBeHit
						&& n.mustPress && !n.tooLate && !n.wasGoodHit && !n.blockHit);

					if (guitarHeroSustains)
						canHit = canHit && n.parent != null && n.parent.wasGoodHit;

					if (canHit && n.isSustainNote) {
						var released:Bool = !holdArray[n.noteData];

						if (!released)
							goodNoteHit(n);
					}
				}
			}

			if (!holdArray.contains(true) || endingSong)
				playerDance();

			#if ACHIEVEMENTS_ALLOWED
			else checkForAchievement(['oversinging']);
			#end
		}

		// TO DO: Find a better way to handle controller inputs, this should work for now
		if((controls.controllerMode || strumsBlocked.contains(true)) && releaseArray.contains(true))
			for (i in 0...releaseArray.length)
				if(releaseArray[i] || strumsBlocked[i] == true)
					keyReleased(i);
	}

	function noteMiss(daNote:Note):Void { //You didn't hit the key and let it go offscreen, also used by Hurt Notes
		if (!skipDenseBotplayNoteScripts())
		{
			var result:Dynamic = hasLuaScripts() ? callOnLuas('noteMissPre',
				[findNoteIndex(daNote), daNote.noteData, daNote.noteType, daNote.isSustainNote]) : LuaUtils.Function_Continue;
			if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
				result = callOnHScript('noteMissPre', [daNote]);
			if (result == LuaUtils.Function_Stop)
				return;
		}

		//Dupe note remove
		// Dense charts already merge equivalent taps during loading. Scanning every
		// live sprite for each miss would turn a dense burst into quadratic work.
		if (!denseChartQueue)
		{
			notes.forEachAlive(function(note:Note) {
				if (daNote != note && daNote.mustPress && daNote.noteData == note.noteData && daNote.isSustainNote == note.isSustainNote && Math.abs(daNote.strumTime - note.strumTime) < 1)
					invalidateNote(note);
			});
		}

		noteMissCommon(daNote.noteData, daNote);
		stagesFunc(function(stage:BaseStage) stage.noteMiss(daNote));
		if (!skipDenseBotplayNoteScripts())
		{
			var result:Dynamic = hasLuaScripts() ? callOnLuas('noteMiss', [findNoteIndex(daNote), daNote.noteData, daNote.noteType, daNote.isSustainNote]) : LuaUtils.Function_Continue;
			if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll) callOnHScript('noteMiss', [daNote]);
		}
	}

	function noteMissPress(direction:Int = 1):Void //You pressed a key when there was no notes to press for this key
	{
		if(ClientPrefs.data.ghostTapping) return; //fuck it

		noteMissCommon(direction);
		FlxG.sound.play(Paths.soundRandom('missnote', 1, 3), FlxG.random.float(0.1, 0.2));
		stagesFunc(function(stage:BaseStage) stage.noteMissPress(direction));
		callOnScripts('noteMissPress', [direction]);
	}

	function noteMissCommon(direction:Int, note:Note = null)
	{
		var density:Int = noteDensityCount(note);
		// score and data
		var subtract:Float = pressMissDamage;
		if(note != null) subtract = note.missHealth;

		// GUITAR HERO SUSTAIN CHECK LOL!!!!
		if (note != null && guitarHeroSustains && note.parent == null) {
			if (note.missed)
				return;
			if(note.tail.length > 0) {
				note.alpha = 0.35;
				for(childNote in note.tail) {
					childNote.alpha = note.alpha;
					childNote.missed = true;
					childNote.canBeHit = false;
					childNote.ignoreNote = true;
					childNote.tooLate = true;
				}
				note.missed = true;
				note.canBeHit = false;

				//subtract += 0.385; // you take more damage if playing with this gameplay changer enabled.
				// i mean its fair :p -Crow
				subtract *= note.tail.length + 1;
				// i think it would be fair if damage multiplied based on how long the sustain is -[REDACTED]
			}
		}
		if (note != null && guitarHeroSustains && note.parent != null && note.isSustainNote) {
			if (note.missed)
				return;

			var parentNote:Note = note.parent;
			if (parentNote.wasGoodHit && parentNote.tail.length > 0) {
				for (child in parentNote.tail) if (child != note) {
					child.missed = true;
					child.canBeHit = false;
					child.ignoreNote = true;
					child.tooLate = true;
				}
			}
		}

		if(instakillOnMiss)
		{
			vocals.volume = 0;
			opponentVocals.volume = 0;
			doDeathCheck(true);
		}

		var lastCombo:Int = combo;
		combo = 0;

		health -= subtract * healthLoss * density;
		songScore -= 10 * density;
		lockAccuracyBonus();
		if (!endingSong)
		{
			songMisses += density;
			if (judgementCounter != null) judgementCounter.record('miss', songMisses);
		}
		if (!endingSong) showMissPopup();
		totalPlayed += density;
		requestRatingRecalculation(true);

		// play character anims
		var char:Character = playerChar();
		var section:Null<SwagSection> = currentSongSection();
		if((note != null && note.gfNote) || (section != null && section.gfSection == true)) char = gf;

		if(char != null && (note == null || !note.noMissAnimation) && char.hasMissAnimations)
		{
			var postfix:String = '';
			if(note != null) postfix = note.animSuffix;

			var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, direction)))] + 'miss' + postfix;
			char.playAnim(animToPlay, true);

			if(char != gf && lastCombo > 5 && gf != null && gf.hasAnimation('sad'))
			{
				gf.playAnim('sad');
				gf.specialAnim = true;
			}
		}
		vocals.volume = 0;
	}

	function opponentNoteHit(note:Note):Void
	{
		var result:Dynamic = LuaUtils.Function_Continue;
		if (!skipDenseBotplayNoteScripts())
		{
			if (hasLuaNoteHook('opponentNoteHitPre')) result = callOnLuas('opponentNoteHitPre', [findNoteIndex(note), Math.abs(note.noteData), note.noteType, note.isSustainNote]);
			if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll && hasHScriptNoteHook('opponentNoteHitPre')) result = callOnHScript('opponentNoteHitPre', [note]);
		}

		if(result == LuaUtils.Function_Stop) return;

		if (songName != 'tutorial')
			camZooming = true;

		if(note.noteType == 'Hey!' && opponentChar().hasAnimation('hey'))
		{
			opponentChar().playAnim('hey', true);
			opponentChar().specialAnim = true;
			opponentChar().heyTimer = 0.6;
		}
		else if(!note.noAnimation)
		{
			var char:Character = opponentChar();
			var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, note.noteData)))] + note.animSuffix;
			if(note.gfNote) char = gf;

			if(char != null)
			{
				var canPlay:Bool = true;
				if(note.isSustainNote)
				{
					var holdAnim:String = animToPlay + '-hold';
					if(char.animation.exists(holdAnim)) animToPlay = holdAnim;
					if(char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop') canPlay = false;
				}

				if(canPlay) char.playAnim(animToPlay, true);
				char.holdTimer = 0;
			}
		}

		if(opponentVocals.length <= 0) vocals.volume = 1;
		strumPlayAnim(true, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
		note.hitByOpponent = true;
		if (opponentDrain && !note.isSustainNote && !practiceMode && health > PlayModes.DRAIN_FLOOR)
			health = Math.max(PlayModes.DRAIN_FLOOR, health - note.hitHealth * healthLoss * noteDensityCount(note));

		for (stage in stages) if (stage != null && stage.exists && stage.active) stage.opponentNoteHit(note);
		if (!skipDenseBotplayNoteScripts())
		{
			var result:Dynamic = hasLuaNoteHook('opponentNoteHit') ? callOnLuas('opponentNoteHit', [findNoteIndex(note), Math.abs(note.noteData), note.noteType, note.isSustainNote]) : LuaUtils.Function_Continue;
			if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll && hasHScriptNoteHook('opponentNoteHit')) callOnHScript('opponentNoteHit', [note]);
		}

		spawnHoldSplashOnNote(note);
		if (!note.isSustainNote) invalidateNote(note);
	}

	function extraNoteHit(note:Note):Void
	{
		var line = getStrumLineForNote(note);
		if (line == null || line.index < 2) return;
		var noteIndex = findNoteIndex(note);
		var result:Dynamic = callOnLuas('extraNoteHitPre', [noteIndex, note.noteData, note.noteType, note.isSustainNote, line.id]);
		if (result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll)
			result = callOnHScript('extraNoteHitPre', [note, line.id]);
		if (result == LuaUtils.Function_Stop) return;

		if (!note.noAnimation && line.character != 'none')
		{
			var char:Character = switch (line.character)
			{
				case 'dad', 'opponent': opponentChar();
				case 'boyfriend', 'bf', 'player': playerChar();
				case 'gf', 'girlfriend': gf;
				default: gf;
			}
			if (char != null)
			{
				var anim = singAnimations[Note.normalizeNoteData(note.noteData)] + note.animSuffix;
				if (note.isSustainNote && char.animation.exists(anim + '-hold')) anim += '-hold';
				if (!note.isSustainNote || char.getAnimationName() != anim) char.playAnim(anim, true);
				char.holdTimer = 0;
			}
		}

		var strum = line.receptor(Note.normalizeNoteData(note.noteData));
		if (strum != null)
			playStrumConfirm(strum, Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
		note.hitByOpponent = true;
		if (!note.isSustainNote && !note.noteSplashData.disabled) spawnNoteSplashOnNote(note);
		spawnHoldSplashOnNote(note);
		callOnLuas('extraNoteHit', [noteIndex, note.noteData, note.noteType, note.isSustainNote, line.id]);
		callOnHScript('extraNoteHit', [note, line.id]);
		if (!note.isSustainNote) invalidateNote(note);
	}

	public function goodNoteHit(note:Note):Void
	{
		if(note.wasGoodHit) return;
		if(cpuControlled && note.ignoreNote) return;
		var lightHitVisuals = ClientPrefs.data.runOnLightVisual;

		var isSus:Bool = note.isSustainNote; //GET OUT OF MY HEAD, GET OUT OF MY HEAD, GET OUT OF MY HEAD
		var leData:Int = Math.round(Math.abs(note.noteData));
		var leType:String = note.noteType;

		var result:Dynamic = LuaUtils.Function_Continue;
		if (!skipDenseBotplayNoteScripts())
		{
			if (hasLuaNoteHook('goodNoteHitPre')) result = callOnLuas('goodNoteHitPre', [findNoteIndex(note), leData, leType, isSus]);
			if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll && hasHScriptNoteHook('goodNoteHitPre')) result = callOnHScript('goodNoteHitPre', [note]);
		}

		if(result == LuaUtils.Function_Stop) return;

		note.wasGoodHit = true;
		backend.Hitsound.playNote(note);

		#if windows
		if (ClientPrefs.data.changeWindowBorderColorWithNoteHit && !cpuControlled)
			WindowBorderPulse.hit(note);
		#end

		if(!note.hitCausesMiss) //Common notes
		{
			if(!note.noAnimation)
			{
				var animToPlay:String = singAnimations[Std.int(Math.abs(Math.min(singAnimations.length-1, note.noteData)))] + note.animSuffix;

				var char:Character = playerChar();
				var animCheck:String = 'hey';
				if(note.gfNote)
				{
					char = gf;
					animCheck = 'cheer';
				}

				if(char != null)
				{
					var canPlay:Bool = true;
					if(note.isSustainNote)
					{
						var holdAnim:String = animToPlay + '-hold';
						if(char.animation.exists(holdAnim)) animToPlay = holdAnim;
						if(char.getAnimationName() == holdAnim || char.getAnimationName() == holdAnim + '-loop') canPlay = false;
					}

					if(canPlay) char.playAnim(animToPlay, true);
					char.holdTimer = 0;

					if(note.noteType == 'Hey!')
					{
						if(char.hasAnimation(animCheck))
						{
							char.playAnim(animCheck, true);
							char.specialAnim = true;
							char.heyTimer = 0.6;
						}
					}
				}
			}

			if(!cpuControlled)
			{
				var spr = playerStrums.members[note.noteData];
				if(spr != null) spr.playAnim('confirm', true);
			}
			else strumPlayAnim(false, Std.int(Math.abs(note.noteData)), Conductor.stepCrochet * 1.25 / 1000 / playbackRate);
			vocals.volume = 1;

			if (!note.isSustainNote)
			{
				combo += noteDensityCount(note);
				if(combo > maxCombo) maxCombo = combo;
				popUpScore(note);
			}
			var gainHealth:Bool = true; // prevent health gain, *if* sustains are treated as a singular note
			if (guitarHeroSustains && note.isSustainNote) gainHealth = false;
			if (gainHealth) health += note.hitHealth * healthGain * noteDensityCount(note);

		}
		else //Notes that count as a miss if you hit them (Hurt notes for example)
		{
			if(!note.noMissAnimation)
			{
				switch(note.noteType)
				{
					case 'Hurt Note':
						if(playerChar().hasAnimation('hurt'))
						{
							playerChar().playAnim('hurt', true);
							playerChar().specialAnim = true;
						}
				}
			}

			noteMiss(note);
			if(!lightHitVisuals && !note.noteSplashData.disabled && !note.isSustainNote) spawnNoteSplashOnNote(note);
		}

		for (stage in stages) if (stage != null && stage.exists && stage.active) stage.goodNoteHit(note);
		if (!skipDenseBotplayNoteScripts())
		{
			var result:Dynamic = hasLuaNoteHook('goodNoteHit') ? callOnLuas('goodNoteHit', [findNoteIndex(note), leData, leType, isSus]) : LuaUtils.Function_Continue;
			if(result != LuaUtils.Function_Stop && result != LuaUtils.Function_StopHScript && result != LuaUtils.Function_StopAll && hasHScriptNoteHook('goodNoteHit')) callOnHScript('goodNoteHit', [note]);
		}
		spawnHoldSplashOnNote(note);
		if(!note.isSustainNote) invalidateNote(note);
	}

	public function spawnHoldSplashOnNote(note:Note):Void
	{
		if (note == null || note.isSustainNote || ClientPrefs.data.hideSustainSplash || ClientPrefs.data.lowQuality
			|| note.noteSplashData.disabled || note.tail == null || note.tail.length == 0)
			return;

		var strum:StrumNote = getStrumForNote(note);
		if (strum == null)
			return;

		var end:Note = note.tail[note.tail.length - 1];
		var splash:SustainSplash = grpHoldSplashes.recycle(SustainSplash);
		splash.setupSusSplash(strum, note, playbackRate);
		grpHoldSplashes.add(end.noteHoldSplash = splash);
	}

	public function invalidateNote(note:Note):Void {
		//if(!ClientPrefs.data.lowQuality || !cpuControlled) note.kill();
		// Keep reusable holes on dense charts. Splicing shifts every later member,
		// which is needlessly expensive when hundreds of notes expire together.
		notes.remove(note, !denseChartQueue);
		note.destroy();
		if (denseChartQueue) note.releaseDenseLinks();
	}

	public function spawnNoteSplashOnNote(note:Note) {
		NoteSplashHelper.spawnOnNote(this, note);
	}

	public function spawnNoteSplash(x:Float = 0, y:Float = 0, ?data:Int = 0, ?note:Note, ?strum:StrumNote) {
		NoteSplashHelper.spawn(this, x, y, data, note, strum);
	}

	public function reloadAllNotesSkin():Void
	{
		var newSkin:String = (SONG != null && SONG.arrowSkin != null && SONG.arrowSkin.length > 0)
			? SONG.arrowSkin
			: Note.getDefaultNoteSkinPath(isPixelStage);

		// A note type can give a note its own atlas through `note.texture`.
		// Reloading it with no argument silently replaces that atlas with SONG.arrowSkin.
		for (note in notes)
			if (note != null) note.reloadNote(note.texture);
		for (i in (denseChartQueue ? unspawnNoteCursor : 0)...unspawnNotes.length)
		{
			var note:Note = unspawnNotes[i];
			if (note != null) note.reloadNote(note.texture);
		}

		for (strum in strumLineNotes)
			if (strum != null) strum.texture = newSkin;

		NoteSplash.configs.clear();
		NoteSplash.clearCache();
		for (splash in grpNoteSplashes)
			if (splash != null) splash.loadSplash();
	}

	override function destroy() {
		Note.setDenseSkinLookupCache(false);
		#if cpp
		backend.MemoryUtil.enable();
		#end
		if (modchartDebugFrozen) {
			for (timer in debugFrozenTimers) if (timer != null && !timer.finished) timer.active = true;
			for (tween in debugFrozenTweens) if (tween != null && !tween.finished) tween.active = true;
			debugFrozenTimers.resize(0);
			debugFrozenTweens.resize(0);
			modchartDebugFrozen = false;
		}
		#if MODCHART_ALLOWED
		if (mcInitCb != null)
		{
			FlxG.signals.postUpdate.remove(mcInitCb);
			mcInitCb = null;
		}
		mcDebugOff();
		#end

		if (Main.fpsVar != null)
			Main.fpsVar.modAuthor = "";

		if (psychlua.backend.CustomSubstate.instance != null)
		{
			closeSubState();
			resetSubState();
		}

		#if LUA_ALLOWED
		var closingLuas = luaArray != null ? luaArray.copy() : [];
		for (lua in closingLuas)
		{
			if (lua == null) continue;
			lua.call('onDestroy', []);
		}
		for (lua in closingLuas)
		{
			if (lua == null) continue;
			lua.stop();
		}
		luaArray = null;
		FunkinLua.customFunctions.clear();
		#end

		#if HSCRIPT_ALLOWED
		var closingHScripts = hscriptArray != null ? hscriptArray.copy() : [];
		for (script in closingHScripts)
			if(script != null)
			{
				if(script.exists('onDestroy')) script.call('onDestroy');
			}
		for (script in closingHScripts)
			if(script != null)
			{
				script.destroy();
			}

		hscriptArray = null;
		#end
		#if MODCHART_ALLOWED
        modchart.zoros.ZoroRuntime.destroy(this);
		destroyModchartManager();
		#end
		#if WINDOWS_FUNCTIONS_ALLOWED
		psychlua.backend.WindowTweens.resetModSystemState();
		#end
		stagesFunc(function(stage:BaseStage) stage.destroy());

		#if VIDEOS_ALLOWED
		if(videoCutscene != null)
		{
			videoCutscene.destroy();
			videoCutscene = null;
		}
		#end
		#if LUA_ALLOWED
		psychlua.VideoFunctions.clearAll();
		#end

		if (breakTimerHud != null)
		{
			breakTimerHud.destroyFrom(this);
			breakTimerHud = null;
		}
		clearEndCountdown();

		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyPress);
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_UP, onKeyRelease);

		FlxG.camera.filters = [];

		#if FLX_PITCH if (FlxG.sound.music != null) FlxG.sound.music.pitch = 1; #end
		FlxG.animationTimeScale = 1;

		Note.globalRgbShaders = [];
		backend.NoteTypesConfig.clearNoteTypesData();

		NoteSplash.clearCache();
		instance = null;
		if (temporaryStageUI != null)
		{
			stageUI = temporaryStageUI;
			temporaryStageUI = null;
		}
		if (gameplayStateGuard != null)
		{
			gameplayStateGuard.restore();
			gameplayStateGuard = null;
		}
		if (gameplayViewport != null)
		{
			gameplayViewport.restore();
			gameplayViewport = null;
		}
		shutdownThread = true;
		resetSongStallSample();
		FlxG.signals.preUpdate.remove(checkForResync);
		if (denseMemoryGuardTripped) SONG = null;

		#if mobile
		MobileScaleMode.onGameSizeChanged.remove(relayoutHud);
		#end

		super.destroy();
	}

	#if MODCHART_ALLOWED
	function destroyModchartManager():Void
	{
		var manager:Manager = Manager.instance;
		if (manager == null)
			return;

		if (noteGroup != null)
			noteGroup.remove(manager, true);
		remove(manager, true);
		manager.destroy();
		if (Manager.instance == manager)
			Manager.instance = null;
	}
	#end

	var lastStepHit:Int = -1;
	override function stepHit()
	{
		super.stepHit();

		if(curStep == lastStepHit) {
			return;
		}

		lastStepHit = curStep;
		setOnScripts('curStep', curStep);
		callOnScripts('onStepHit');
	}

	var lastBeatHit:Int = -1;

	override function beatHit()
	{
		if(lastBeatHit >= curBeat) {
			return;
		}

		if (generatedMusic && (!denseChartQueue || !denseNotesSortedThisFrame))
		{
			notes.sort(sortNotesByY, ClientPrefs.data.downScroll ? FlxSort.ASCENDING : FlxSort.DESCENDING);
			if (denseChartQueue && Std.isOfType(notes, backend.DenseNoteGroup))
				cast(notes, backend.DenseNoteGroup).refreshIndices();
			if (denseChartQueue) denseNotesSortedThisFrame = true;
		}

		switch (ClientPrefs.data.iconBounceType)
		{
			case 'NF':
				iconP1.scale.set(iconP1.isAnimated ? iconP1.baseScale * 1.3 : 1.3, iconP1.isAnimated ? iconP1.baseScale * 1.3 : 1.3);
				iconP2.scale.set(iconP2.isAnimated ? iconP2.baseScale * 1.3 : 1.3, iconP2.isAnimated ? iconP2.baseScale * 1.3 : 1.3);
				if (iconGF != null) iconGF.scale.set(iconGF.isAnimated ? iconGF.baseScale * 1.3 : 1.3, iconGF.isAnimated ? iconGF.baseScale * 1.3 : 1.3);
				iconP1.updateHitbox();
				iconP2.updateHitbox();
				if (iconGF != null) iconGF.updateHitbox();

			case 'Old' | 'Kade':
				iconP1.setGraphicSize(Std.int(iconP1.width + 30));
				iconP2.setGraphicSize(Std.int(iconP2.width + 30));
				if (iconGF != null) iconGF.setGraphicSize(Std.int(iconGF.width + 30));
				iconP1.updateHitbox();
				iconP2.updateHitbox();
				if (iconGF != null) iconGF.updateHitbox();

			case 'D&B':
				bumpIconsDnb();

			case 'Codename':
                bumpIconsCodename();

			default:
				iconP1.scale.set(iconP1.isAnimated ? iconP1.baseScale * 1.2 : 1.2, iconP1.isAnimated ? iconP1.baseScale * 1.2 : 1.2);
				iconP2.scale.set(iconP2.isAnimated ? iconP2.baseScale * 1.2 : 1.2, iconP2.isAnimated ? iconP2.baseScale * 1.2 : 1.2);
				if (iconGF != null) iconGF.scale.set(iconGF.isAnimated ? iconGF.baseScale * 1.2 : 1.2, iconGF.isAnimated ? iconGF.baseScale * 1.2 : 1.2);
				iconP1.updateHitbox();
				iconP2.updateHitbox();
				if (iconGF != null) iconGF.updateHitbox();
		}

		characterBopper(curBeat);
		doTimeBump();

		if (versionText != null && (!denseChartQueue || !denseVersionBopThisFrame))
		{
			if (denseChartQueue) denseVersionBopThisFrame = true;
			if (verTween != null)
			verTween.cancel();

			versionText.scale.set(1.5, 1.5);
			verTween = FlxTween.tween(versionText.scale, {x: 1, y: 1}, 0.3 / playbackRate, {
				ease: FlxEase.expoOut,
				onComplete: function(twn:FlxTween) verTween = null
			});
		}

		super.beatHit();
		var bopEvery:Int = Math.round(cameraBopFrequency);
		if (bopEvery < 1)
			bopEvery = 1;
		if (cameraBopEnabled && ClientPrefs.data.camZooms && FlxG.camera.zoom < 1.35 * ClientPrefs.data.cameraGameZoom && curBeat % bopEvery == 0)
		{
			#if EXTRA_CONTENT
			if (curStage.endsWith('Erect') || curStage == 'sserafim')
				FlxG.camera.zoom = defaultCamZoom * ClientPrefs.data.cameraGameZoom * (1 + 0.015 * cameraBopIntensity);
			else
			#end
				FlxG.camera.zoom += 0.015 * cameraBopIntensity;
			camHUD.zoom += 0.03 * cameraBopIntensity;
			if (ClientPrefs.data.cameraOtherBumps) camOther.zoom += 0.03 * cameraBopIntensity;
		}
		lastBeatHit = curBeat;

		setOnScripts('curBeat', curBeat);
		callOnScripts('onBeatHit');
	}

	function bumpIconsDnb():Void
	{
		iconTurn = -iconTurn;
		for (icon in [iconP1, iconP2, iconGF])
		{
			// Lua proxy icons can follow an intentionally hidden native icon.
			// Keep its transform animated so the visible proxy receives the same
			// D&B bop rather than a permanently flat scale/angle.
			if (icon == null)
				continue;

			FlxTween.cancelTweensOf(icon);
			FlxTween.cancelTweensOf(icon.scale);
			icon.angle = iconTurn;
			final base:Float = icon.isAnimated ? icon.baseScale : 1;
			icon.scale.set(base * 1.2, base * 0.3);
			icon.updateHitbox();
			FlxTween.tween(icon, {angle: 0}, Conductor.crochet / 1000, {ease: FlxEase.circOut});
			FlxTween.tween(icon.scale, {x: base, y: base}, Conductor.crochet / 1000, {
				ease: FlxEase.circOut,
				onComplete: function(twn:FlxTween) icon.updateHitbox()
			});
		}
	}

	static inline final CODENAME_BOP_SCALE:Float = 1.2;
	function bumpIconsCodename():Void
	{
		for (icon in [iconP1, iconP2, iconGF])
		{
			if (icon == null) continue;
			final s:Float = icon.baseScale * CODENAME_BOP_SCALE;
			icon.scale.set(s, s);
			icon.updateHitbox();
		}
	}

	public function characterBopper(beat:Int):Void
	{
		if (gf != null && beat % Math.round(gfSpeed * gf.danceEveryNumBeats) == 0 && !gf.getAnimationName().startsWith('sing') && !gf.stunned)
			gf.dance();
		var pc:Character = playerChar();
		if (pc != null && beat % pc.danceEveryNumBeats == 0 && !pc.getAnimationName().startsWith('sing') && !pc.stunned)
			pc.dance();
		var oc:Character = opponentChar();
		if (oc != null && beat % oc.danceEveryNumBeats == 0 && !oc.getAnimationName().startsWith('sing') && !oc.stunned)
			oc.dance();
	}

	public function playerDance():Void
	{
		var pc:Character = playerChar();
		if (pc == null) return;
		var anim:String = pc.getAnimationName();
		if(pc.holdTimer > Conductor.stepCrochet * (0.0011 #if FLX_PITCH / (FlxG.sound.music != null ? FlxG.sound.music.pitch : 1) #end) * pc.singDuration
			&& anim.startsWith('sing') && !anim.endsWith('miss'))
			pc.dance();
	}

	override function sectionHit()
	{
		var section:Null<SwagSection> = currentSongSection();
		if (section != null)
		{
			if (generatedMusic && !endingSong && !isCameraOnForcedPos)
				moveCameraSection();

			if (camZooming #if EXTRA_CONTENT && !curStage.endsWith('Erect') && curStage != 'sserafim' #end && FlxG.camera.zoom < 1.35 * ClientPrefs.data.cameraGameZoom && ClientPrefs.data.camZooms)
			{
				FlxG.camera.zoom += 0.015 * camZoomingMult;
				camHUD.zoom += 0.03 * camZoomingMult;
				if (ClientPrefs.data.cameraOtherBumps) camOther.zoom += 0.03 * camZoomingMult;
			}

			if (section.changeBPM == true && !Conductor.preciseBPM(SONG))
			{
				Conductor.bpm = section.bpm;
				setOnScripts('curBpm', Conductor.bpm);
				setOnScripts('crochet', Conductor.crochet);
				setOnScripts('stepCrochet', Conductor.stepCrochet);
			}
			setOnScripts('mustHitSection', section.mustHitSection);
			setOnScripts('altAnim', section.altAnim);
			setOnScripts('gfSection', section.gfSection);
		}
		super.sectionHit();

		setOnScripts('curSection', curSection);
		callOnScripts('onSectionHit');
	}

	#if LUA_ALLOWED
	public function startLuasNamed(luaFile:String)
	{
		#if MODS_ALLOWED
		var luaToLoad:String = Paths.modFolders(luaFile);
		if(!FileSystem.exists(luaToLoad))
			luaToLoad = Paths.getSharedPath(luaFile);

		if(FileSystem.exists(luaToLoad))
		#elseif sys
		var luaToLoad:String = Paths.getSharedPath(luaFile);
		if(OpenFlAssets.exists(luaToLoad))
		#end
		{
			for (script in luaArray)
				if(script.scriptName == luaToLoad) return false;

			new FunkinLua(luaToLoad);
			return true;
		}
		return false;
	}
	#end

	#if HSCRIPT_ALLOWED
	public function startHScriptsNamed(scriptFile:String)
	{
		#if MODS_ALLOWED
		var scriptToLoad:String = Paths.modFolders(scriptFile);
		if(!FileSystem.exists(scriptToLoad))
			scriptToLoad = Paths.getSharedPath(scriptFile);
		#else
		var scriptToLoad:String = Paths.getSharedPath(scriptFile);
		#end

		if(FileSystem.exists(scriptToLoad))
		{
			if (Iris.instances.exists(scriptToLoad)) return false;

			initHScript(scriptToLoad);
			return true;
		}
		return false;
	}

	public function initHScript(file:String)
	{
		var newScript:HScript = null;
		try
		{
			newScript = new HScript(null, file);
			if (newScript.exists('onCreate')) newScript.call('onCreate');
			trace('initialized hscript interp successfully: $file');
			hscriptArray.push(newScript);
		}
		catch(e:IrisError)
		{
			reportHScriptLoadFailure(file, Printer.errorToString(e, false));
		}
		catch(e:Dynamic)
		{
			// Mod scripts must never take down the native game loop. Iris errors are
			// not the only values a scripted constructor/callback can throw.
			reportHScriptLoadFailure(file, Std.string(e));
		}
	}

	function reportHScriptLoadFailure(file:String, details:String):Void
	{
		var pos:HScriptInfos = cast {fileName: file, showLine: true};
		Iris.error('Failed to load PlayState HScript "$file": $details', pos);
		trace('[PlayState] Disabled failed HScript: $file :: $details');
		var failedScript:HScript = cast (Iris.instances.get(file), HScript);
		if (failedScript != null)
			failedScript.destroy();
	}
	#end

	public function callOnScripts(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		if (args == null) args = [];
		// MusicBeatState dispatches these lifecycle hooks for every state already.
		// Do not call the global script twice when PlayState forwards its own hook.
		var globalResult:Dynamic = LuaUtils.Function_Continue;
		if (funcToCall != 'onUpdate' && funcToCall != 'onStepHit' && funcToCall != 'onBeatHit' && funcToCall != 'onSectionHit')
			globalResult = MusicBeatState.callOnGlobalScript(funcToCall, args);
		if (!ignoreStops && (globalResult == LuaUtils.Function_Stop || globalResult == LuaUtils.Function_StopLua || globalResult == LuaUtils.Function_StopAll))
			return globalResult;

		var hasScripts:Bool = false;
		#if LUA_ALLOWED
		hasScripts = luaArray != null && luaArray.length > 0;
		#end
		#if HSCRIPT_ALLOWED
		hasScripts = hasScripts || (hscriptArray != null && hscriptArray.length > 0);
		#end
		if (!hasScripts) return globalResult;

		#if LUA_ALLOWED
		var previousRequest = luaVideoRequest;
		var previousDeduplication = deduplicateLuaVideo;
		deduplicateLuaVideo = funcToCall == 'onStartCountdown' || funcToCall == 'onEndSong';
		luaVideoRequest = null;
		#end
		var result:Dynamic = callOnLuas(funcToCall, args, ignoreStops, exclusions, excludeValues);
		#if LUA_ALLOWED
		luaVideoRequest = previousRequest;
		deduplicateLuaVideo = previousDeduplication;
		#end
		if(result == null || isScriptValueExcluded(result, excludeValues)) result = callOnHScript(funcToCall, args, ignoreStops, exclusions, excludeValues);
		return result == LuaUtils.Function_Continue ? globalResult : result;
	}

	private static inline function isScriptValueExcluded(value:Dynamic, exclusions:Array<Dynamic>):Bool
		return exclusions == null ? value == LuaUtils.Function_Continue : exclusions.contains(value);

	public function callOnLuas(funcToCall:String, args:Array<Dynamic> = null, ignoreStops = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;
		#if LUA_ALLOWED
		if(luaArray == null || luaArray.length == 0) return returnVal;
		if(args == null) args = [];

		var arr:Array<FunkinLua> = null;
		for (script in luaArray)
		{
			if(script.closed)
			{
				if(arr == null) arr = [];
				arr.push(script);
				continue;
			}

			if(exclusions != null && exclusions.contains(script.scriptName))
				continue;

			var myValue:Dynamic = script.call(funcToCall, args);
			if((myValue == LuaUtils.Function_StopLua || myValue == LuaUtils.Function_StopAll) && !isScriptValueExcluded(myValue, excludeValues) && !ignoreStops)
			{
				returnVal = myValue;
				break;
			}

			if(myValue != null && !isScriptValueExcluded(myValue, excludeValues))
				returnVal = myValue;

			if(script.closed)
			{
				if(arr == null) arr = [];
				arr.push(script);
			}
		}

		if(arr != null)
			for (script in arr)
				luaArray.remove(script);
		#end
		return returnVal;
	}

	public function callOnHScript(funcToCall:String, args:Array<Dynamic> = null, ?ignoreStops:Bool = false, exclusions:Array<String> = null, excludeValues:Array<Dynamic> = null):Dynamic {
		var returnVal:Dynamic = LuaUtils.Function_Continue;

		#if HSCRIPT_ALLOWED
		if (hscriptArray == null || hscriptArray.length == 0)
			return returnVal;

		for(script in hscriptArray)
		{
			@:privateAccess
			if(script == null || !script.exists(funcToCall) || (exclusions != null && exclusions.contains(script.origin)))
				continue;

			var callValue = script.call(funcToCall, args);
			if(callValue != null)
			{
				var myValue:Dynamic = callValue.returnValue;

				if((myValue == LuaUtils.Function_StopHScript || myValue == LuaUtils.Function_StopAll) && !isScriptValueExcluded(myValue, excludeValues) && !ignoreStops)
				{
					returnVal = myValue;
					break;
				}

				if(myValue != null && myValue != LuaUtils.Function_Continue && !isScriptValueExcluded(myValue, excludeValues))
					returnVal = myValue;
			}
		}
		#end

		return returnVal;
	}

	public function setOnScripts(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		setOnLuas(variable, arg, exclusions);
		setOnHScript(variable, arg, exclusions);
	}

	public function setOnLuas(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if LUA_ALLOWED
		for (script in luaArray) {
			if(exclusions != null && exclusions.contains(script.scriptName))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	public function setOnHScript(variable:String, arg:Dynamic, exclusions:Array<String> = null) {
		#if HSCRIPT_ALLOWED
		for (script in hscriptArray) {
			if(exclusions != null && exclusions.contains(script.origin))
				continue;

			script.set(variable, arg);
		}
		#end
	}

	function strumPlayAnim(isDad:Bool, id:Int, time:Float) {
		var spr:StrumNote = (isDad ? opponentStrums : playerStrums).members[id];
		if (spr != null) playStrumConfirm(spr, time);
	}

	private function playStrumConfirm(spr:StrumNote, time:Float):Void
	{
		if (denseChartQueue && time < 0.05)
		{
			time = 0.05;
			if (spr.resetAnim > 0 && spr.animation.curAnim != null && spr.animation.curAnim.name == 'confirm')
			{
				spr.resetAnim = time;
				return;
			}
		}
		spr.playAnim('confirm', true);
		spr.resetAnim = time;
	}

	public var ratingName:String = '?';
	public var ratingPercent:Float;
	public var ratingFC:String;
	var lastScoreRefreshTime:Float = -9999;

	inline function perfectBonusHit(name:String):Bool
		return ClientPrefs.data.usePeakRating ? name == 'peak' : name == 'sick';

	function lockAccuracyBonus():Void
	{
		if (bonusLocked)
			return;

		bonusLocked = true;
		bonusLimit = AccuracyTools.progress(totalPlayed, totalNotes);
	}

	public function RecalculateRating(badHit:Bool = false, scoreBop:Bool = true) {
		var refreshScore:Bool = true;

		if (refreshScore)
		{
			setOnScripts('score', songScore);
			setOnScripts('misses', songMisses);
			setOnScripts('hits', songHits);
			setOnScripts('combo', combo);
		}

		var ret:Dynamic = refreshScore ? callOnScripts('onRecalculateRating', null, true) : null;
		if(ret != LuaUtils.Function_Stop)
		{
			ratingName = '?';
			if(totalPlayed != 0) //Prevent divide by 0
			{
				// Rating Percent
				ratingPercent = AccuracyTools.withBonus(totalNotesHit / totalPlayed, totalPlayed, totalNotes, bonusLimit);

				// Rating Name
				var stuff = getRatingStuff();
				ratingName = stuff[stuff.length - 1][0];
				for (i in 0...stuff.length - 1)
					if (ratingPercent < stuff[i][1])
					{
						ratingName = stuff[i][0];
						break;
					}
			}
			fullComboFunction();
		}
		if (refreshScore)
		{
			if (judgementCounter != null) judgementCounter.setFullCombo(ratingFC);
			lastScoreRefreshTime = Conductor.songPosition;
			setOnScripts('rating', ratingPercent);
			setOnScripts('ratingName', ratingName);
			setOnScripts('ratingFC', ratingFC);
			setOnScripts('totalPlayed', totalPlayed);
			setOnScripts('totalNotesHit', totalNotesHit);
			updateScore(badHit, scoreBop); // score will only update after rating is calculated, if it's a badHit, it shouldn't bounce
		}
	}

	#if ACHIEVEMENTS_ALLOWED
	private function checkForAchievement(achievesToCheck:Array<String> = null)
	{
		if(chartingMode) return;

		var usedPractice:Bool = (ClientPrefs.getGameplaySetting('practice') || ClientPrefs.getGameplaySetting('botplay'));
		if(cpuControlled) return;

		for (name in achievesToCheck) {
			if(!Achievements.exists(name)) continue;

			var unlock:Bool = false;
			if (name != WeekData.getWeekFileName() + '_nomiss') // common achievements
			{
				switch(name)
				{
					case 'ur_bad':
						unlock = (ratingPercent < 0.2 && !practiceMode);

					case 'ur_good':
						unlock = (ratingPercent >= 1 && !usedPractice);

					case 'oversinging':
						unlock = (playerChar().holdTimer >= 10 && !usedPractice);

					case 'hype':
						unlock = (!boyfriendIdled && !usedPractice);

					case 'two_keys':
						unlock = (!usedPractice && keysPressed.length <= 2);

					case 'toastie':
						unlock = (!ClientPrefs.data.cacheOnGPU && !ClientPrefs.data.shaders && ClientPrefs.data.lowQuality && !ClientPrefs.data.antialiasing);

					#if BASE_GAME_FILES
					case 'debugger':
						unlock = (songName == 'test' && !usedPractice);
					#end
				}
			}
			else // any FC achievements, name should be "weekFileName_nomiss", e.g: "week3_nomiss";
			{
				if(isStoryMode && campaignMisses + songMisses < 1 && Difficulty.getString().toUpperCase() == 'HARD'
					&& storyPlaylist.length <= 1 && !changedDifficulty && !usedPractice)
					unlock = true;
			}

			if(unlock) Achievements.unlock(name);
		}
	}
	#end

	#if (!flash && sys)
	public var runtimeShaders:Map<String, Array<String>> = new Map<String, Array<String>>();
	#end
	public function createRuntimeShader(shaderName:String):ErrorHandledRuntimeShader
	{
		#if (!flash && sys)
		if(!ClientPrefs.data.shaders) return new ErrorHandledRuntimeShader(shaderName);

		if(!runtimeShaders.exists(shaderName) && !initLuaShader(shaderName))
		{
			FlxG.log.warn('Shader $shaderName is missing!');
			return new ErrorHandledRuntimeShader(shaderName);
		}

		var arr:Array<String> = runtimeShaders.get(shaderName);
		return new ErrorHandledRuntimeShader(shaderName, arr[0], arr[1]);
		#else
		FlxG.log.warn("Platform unsupported for Runtime Shaders!");
		return null;
		#end
	}

	public function initLuaShader(name:String, ?glslVersion:Int = 120)
	{
		if(!ClientPrefs.data.shaders) return false;

		#if (!flash && sys)
		if(runtimeShaders.exists(name))
		{
			FlxG.log.warn('Shader $name was already initialized!');
			return true;
		}

		for (folder in Mods.directoriesWithFile(Paths.getSharedPath(), 'shaders/'))
		{
			var frag:String = folder + name + '.frag';
			var vert:String = folder + name + '.vert';
			var found:Bool = false;
			if(FileSystem.exists(frag))
			{
				frag = File.getContent(frag);
				found = true;
			}
			else frag = null;

			if(FileSystem.exists(vert))
			{
				vert = File.getContent(vert);
				found = true;
			}
			else vert = null;

			if(found)
			{
				runtimeShaders.set(name, [frag, vert]);
				return true;
			}
		}
			#if (LUA_ALLOWED || HSCRIPT_ALLOWED)
			addTextToDebug(Language.getPhrase('errors.script_debug.states_playstate.missing_shader_value_frag_and_vert_files', "Missing shader {1} .frag AND .vert files!", [name]), FlxColor.RED);
			#else
			FlxG.log.warn('Missing shader $name .frag AND .vert files!');
			#end
		#else
		FlxG.log.warn('This platform doesn\'t support Runtime Shaders!');
		#end
		return false;
	}

	public function makeLuaTouchPad(DPadMode:String, ActionMode:String) {
		if(members.contains(luaTouchPad)) return;

		if(!variables.exists("luaTouchPad"))
			variables.set("luaTouchPad", luaTouchPad);

		luaTouchPad = new TouchPad(DPadMode, ActionMode, NONE);
		luaTouchPad.alpha = ClientPrefs.data.controlsAlpha;
	}

	public function addLuaTouchPad() {
		if(luaTouchPad == null || members.contains(luaTouchPad)) return;

		var target = LuaUtils.getTargetInstance();
		target.insert(target.members.length + 1, luaTouchPad);
	}

	public function addLuaTouchPadCamera() {
		if(luaTouchPad != null)
			luaTouchPad.cameras = [luaTpadCam];
	}

	public function removeLuaTouchPad() {
		if (luaTouchPad != null) {
			luaTouchPad.kill();
			luaTouchPad.destroy();
			remove(luaTouchPad);
			luaTouchPad = null;
		}
	}

	public function luaTouchPadPressed(button:Dynamic):Bool {
		if(luaTouchPad != null) {
			if(Std.isOfType(button, String))
				return luaTouchPad.buttonPressed(MobileInputID.fromString(button));
			else if(Std.isOfType(button, Array)){
				var FUCK:Array<String> = button; // haxe said "You Can't Iterate On A Dyanmic Value Please Specificy Iterator or Iterable *insert nerd emoji*" so that's the only i foud to fix
				var idArray:Array<MobileInputID> = [];
				for(strId in FUCK)
					idArray.push(MobileInputID.fromString(strId));
				return luaTouchPad.anyPressed(idArray);
			} else
				return false;
		}
		return false;
	}

	public function luaTouchPadJustPressed(button:Dynamic):Bool {
		if(luaTouchPad != null) {
			if(Std.isOfType(button, String))
				return luaTouchPad.buttonJustPressed(MobileInputID.fromString(button));
			else if(Std.isOfType(button, Array)){
				var FUCK:Array<String> = button;
				var idArray:Array<MobileInputID> = [];
				for(strId in FUCK)
					idArray.push(MobileInputID.fromString(strId));
				return luaTouchPad.anyJustPressed(idArray);
			} else
				return false;
		}
		return false;
	}

	public function luaTouchPadJustReleased(button:Dynamic):Bool {
		if(luaTouchPad != null) {
			if(Std.isOfType(button, String))
				return luaTouchPad.buttonJustReleased(MobileInputID.fromString(button));
			else if(Std.isOfType(button, Array)){
				var FUCK:Array<String> = button;
				var idArray:Array<MobileInputID> = [];
				for(strId in FUCK)
					idArray.push(MobileInputID.fromString(strId));
				return luaTouchPad.anyJustReleased(idArray);
			} else
				return false;
		}
		return false;
	}

	public function luaTouchPadReleased(button:Dynamic):Bool {
		if(luaTouchPad != null) {
			if(Std.isOfType(button, String))
				return luaTouchPad.buttonJustReleased(MobileInputID.fromString(button));
			else if(Std.isOfType(button, Array)){
				var FUCK:Array<String> = button;
				var idArray:Array<MobileInputID> = [];
				for(strId in FUCK)
					idArray.push(MobileInputID.fromString(strId));
				return luaTouchPad.anyReleased(idArray);
			} else
				return false;
		}
		return false;
	}

	function resetSongStallSample():Void
	{
		songSyncLastTime = -1;
		songSyncLastAudio = -1;
		songSyncLastChannel = null;
	}

	function checkForResync():Void
		recoverSongStall();

	function recoverSongStall():Bool
	{
		var music = FlxG.sound.music;
		if (!ClientPrefs.data.pauseOnLongStall || FlxG.state != this || shutdownThread || endingSong || paused || inCutscene || startingSong || FlxG.timeScale != 1
			|| !startedCountdown || !generatedMusic || !canPause || !canResync || music == null || !music.playing)
		{
			resetSongStallSample();
			return false;
		}

		@:privateAccess var channel = music._channel;
		if (channel == null)
		{
			resetSongStallSample();
			return false;
		}
		var now = haxe.Timer.stamp();
		var wallSeconds = now - songSyncLastTime;
		// Flixel updates music.time once per step. Query the live channel only
		// after a long gap, since preUpdate runs before Flixel refreshes it.
		var audioTime = songSyncLastTime >= 0 && wallSeconds >= backend.SongStallGuard.MIN_STALL_SECONDS
			? channel.position : music.time;
		var stalled = songSyncLastTime >= 0 && songSyncLastChannel == channel && backend.SongStallGuard.shouldRecover(wallSeconds,
			songSyncLastAudio, audioTime, Conductor.songPosition, Conductor.offset, playbackRate);
		songSyncLastTime = now;
		songSyncLastAudio = audioTime;
		songSyncLastChannel = channel;
		if (!stalled) return false;

		// Rewinding only the song would desynchronize an independently playing video.
		if (videoCutscene != null) return false;
		#if (LUA_ALLOWED && VIDEOS_ALLOWED)
		if (psychlua.VideoFunctions.hasPlayingVideo()) return false;
		#end
		var previousSongPosition = Conductor.songPosition;
		var result:Dynamic = callOnScripts('onPause', null, true);
		if (LuaUtils.isStop(result) || paused || endingSong || shutdownThread || !canPause || !canResync || FlxG.state != this
			|| Conductor.songPosition != previousSongPosition || FlxG.sound.music != music || !music.playing)
			return false;
		@:privateAccess if (music._channel != channel) return false;

		var targetTime = Math.max(0, previousSongPosition - Conductor.offset);
		music.pause();
		if (hasAudio(vocals)) vocals.pause();
		if (hasAudio(opponentVocals)) opponentVocals.pause();
		music.time = targetTime;
		if (hasAudio(vocals) && targetTime < vocals.length) vocals.time = targetTime;
		if (hasAudio(opponentVocals) && targetTime < opponentVocals.length) opponentVocals.time = targetTime;
		pausedAfterStall = true;
		resetSongStallSample();
		trace('[SongStallGuard] Paused after ' + Math.round(wallSeconds * 1000) + ' ms; resume from ' + Math.round(previousSongPosition) + ' ms.');
		openPauseMenu();
		return true;
	}

	/** Kept for scripts that called the old thread-based detector. */
	public function runSongSyncThread():Void
	{
		resetSongStallSample();
		if (!FlxG.signals.preUpdate.has(checkForResync))
			FlxG.signals.preUpdate.add(checkForResync);
	}
}
