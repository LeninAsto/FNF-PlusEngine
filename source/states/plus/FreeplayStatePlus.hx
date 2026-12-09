package states.plus;

import backend.StageData;
import backend.AssetLoader;
import backend.WeekData;
import backend.Highscore;
import backend.Song;
import backend.SongChecker;
import backend.SongChecker.SongCheckSeverity;
import backend.AccuracyTools;
import backend.Mods;
import objects.HealthIcon;
import objects.MusicPlayer;
import states.FreeplayStateSelector;
import states.MainMenuStateSelector;
import options.GameplayChangersSubstate;
import options.OptionsMenuTheme;
import substates.ResetScoreSubState;
import mobile.input.TouchScrollHandler;
import backend.ui.md3.MD3ShapeTools;
import backend.ui.md3.MaterialTextField;
import backend.ui.md3.MaterialProgressIndicator;
import backend.ui.md3.MaterialProgressIndicator.ProgressType;
import flixel.math.FlxMath;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxDestroyUtil;
import openfl.display.BitmapData;
import openfl.geom.Matrix;
import openfl.utils.AssetType;
import openfl.utils.Assets;
#if funkin.vis
import funkin.vis.dsp.SpectralAnalyzer;
#end
#if (target.threaded && sys)
import sys.thread.Mutex;
import backend.ThreadUtil;
#end
#if MODS_ALLOWED
import sys.FileSystem;
import sys.io.File;
import haxe.io.Path;
#end
#if (MODS_ALLOWED && sys && !mobile)
import objects.ModImportOverlay;
#end
#if mobile
import mobile.backend.StorageUtil;
#end
import haxe.Json;

class FreeplayStatePlus extends MusicBeatState
{
	public static var instance:FreeplayStatePlus;

	public var songs:Array<SongMetadata> = [];

	public var selector:FlxText;
	public var pendingSong:String = null;

	public static var curSelected:Int = 0;

	public var lerpSelected:Float = 0;
	public var curDifficulty:Int = -1;

	private static var lastDifficultyName:String = Difficulty.getDefault();

	public var lerpScore:Int = 0;
	public var lerpRating:Float = 0;
	public var intendedScore:Int = 0;
	public var intendedRating:Float = 0;

	private var grpSongs:FlxTypedGroup<FlxText>;
	private var songTextArray:Array<FlxText> = [];
	private var cardGroup:FlxTypedGroup<FlxSprite>;
	private var cardAccentGroup:FlxTypedGroup<FlxSprite>;
	private var iconGroup:FlxTypedGroup<HealthIcon>;
	private var modTextGroup:FlxTypedGroup<FlxText>;
	private var curPlaying:Bool = false;
	private var searchField:MaterialTextField;
	private var songSearchQuery:String = "";
	private var songInfoCardBg:FlxSprite;
	private var songInfoAlbumBg:FlxSprite;
	private var songInfoCardCover:FlxSprite;
	private var songInfoCardTitle:FlxText;
	private var songInfoCardStats:FlxText;
	private var songInfoCardDifficulty:FlxText;
	private var songInfoCardScores:FlxText;
	private var songInfoPlatformIcons:Array<FlxSprite> = [];
	private var songInfoLicenseIcons:Array<FlxSprite> = [];
	private var songInfoLicenseText:FlxText;
	private var songInfoCardLoadingLabel:FlxText;
	private var songInfoCardSpinner:MaterialProgressIndicator;
	private var songInfoAlbumSpinner:MaterialProgressIndicator;
	private var songInfoStatsIcon:FlxText;
	private var songInfoScoresIcon:FlxText;
	private var songInfoCardY:Float = 0;
	private var songInfoCardOffsetX:Float = 0;
	private var songInfoCardHiddenY:Float = 0;
	private var songInfoCardShownY:Float = 0;
	private var songInfoCardTween:FlxTween = null;
	private var songInfoCardLoadTimer:FlxTimer = null;
	private var songInfoCardLoadToken:Int = 0;

	private static var roundedImageCache:Map<String, FlxGraphic> = [];
	var sharedCardAccent:FlxGraphic;

	private var songInfoCardLoading:Bool = false;
	private var songInfoCardData:FreeplaySongCardData = null;
	private var songInfoPlatformLinks:Array<String> = [];
	private var songInfoCardCache:Map<String, FreeplaySongCardData> = new Map<String, FreeplaySongCardData>();
	var difficultyCache:Map<String, Array<String>> = [];
	var confirmedSongIndex:Int = -1;
	var browsedSongIndex:Int = -1;
	private var songInfoCardCacheOrder:Array<String> = [];

	private static var songMetaCache:Map<String, FreeplaySongMeta> = new Map<String, FreeplaySongMeta>();

	private var selectedSongDataTimer:FlxTimer = null;
	private var selectedSongDataLoadToken:Int = 0;

	private var iconArray:Array<HealthIcon> = [];

	public var bg:FlxSprite;
	public var bgTransition:FlxSprite;
	public var intendedColor:Int;

	var bgSwapTimer:FlxTimer = null;
	var bgFadeTweenIn:FlxTween = null;
	var bgFadeTweenOut:FlxTween = null;
	var currentBgSignature:String = null;
	var pendingBgSignature:String = null;

	static inline var BG_SWAP_DELAY:Float = 1.0;

	public var missingTextBG:FlxSprite;
	public var missingText:FlxText;
	public var missingTextTween:FlxTween = null;
	public var missingTextShownX:Float = 48;
	public var missingTextHiddenX:Float = -470;
	public var missingTextCardY:Float = 0;

	public var bottomString:String;
	public var bottomText:FlxText;

	public var player:MusicPlayer;

	var freeplayTouchInputBlockTime:Float = 0;
	var touchHandler:TouchScrollHandler = new TouchScrollHandler();

	public var inDifficultySelect:Bool = false;
	private var difficultySongIndex:Int = -1;
	public var difficultySelector:DifficultySelector;
	public var songsOffsetX:Float = 0;

	public var blackOverlay:FlxSprite;
	private var freeplayVinyl:FlxSprite;
	private var freeplayVinylRotation:Float = 0;
	private var freeplayHeaderPanel:FlxSprite;
	public var cardArray:Array<FlxSprite> = [];
	public var cardAccentArray:Array<FlxSprite> = [];
	public var modTextArray:Array<FlxText> = [];
	public var freeplayText:FlxText;
	private var songCountText:FlxText;
	private var songCountBg:FlxSprite;
	private var songCountIcon:FlxText;
	private var actionBarIcon:FlxText;
	private var actionBarBg:FlxSprite;
	public var lastThemeSignature:String = "";

	public var bgZoom:Float = 1;
	public var defaultBgZoom:Float = 1;

	// Full-width bottom spectral visualizer bars
	public var vizBarsGroup:FlxTypedGroup<FlxSprite>;

	#if funkin.vis
	public var _analyzer:SpectralAnalyzer = null;
	public var _analyzerLevels:Array<funkin.vis.dsp.SpectralAnalyzer.Bar> = null;
	public var _vizAnalyzerSource:lime.media.AudioSource = null;
	public var _needsAnalyzerInit:Bool = false;
	public var _vizMusicRef:FlxSound = null;
	public var _vizBeatPulse:Float = 0;
	#end
	#if (target.threaded && sys)
	public var _pendingInstSound:openfl.media.Sound = null;
	public var _pendingInstToken:Int = 0;
	public var _pendingInstIndex:Int = -1;
	public var _pendingInstBpm:Float = 102;
	public var _instLoadMutex:Mutex = new Mutex();
	public var _pendingSongCardData:FreeplaySongCardData = null;
	public var _pendingSongCardToken:Int = 0;
	public var _pendingSongCardIndex:Int = -1;
	public var _songCardMutex:Mutex = new Mutex();
	#end
	public var _prevInstSongName:String = null;
	var previewSoundCache:Map<String, openfl.media.Sound> = [];
	var previewSoundOrder:Array<String> = [];
	var previewSoundBytes:Map<String, Int> = [];
	var previewCacheBytes:Int = 0;
	static inline var PREVIEW_CACHE_LIMIT:Int = #if mobile 24 #else 96 #end * 1024 * 1024;
	static inline var PREVIEW_CACHE_COUNT:Int = 2;
	public var currentBPM:Float = 102;
	public var previewTimer:FlxTimer = null;
	public var previewLoadToken:Int = 0;
	public var previewLoadTimer:FlxTimer = null;

	private var currentPreviewStartMs:Float = 0;
	private var currentPreviewEndMs:Float = 0;

	static inline var SELECTED_DATA_LOAD_DELAY:Float = 1.0;
	static inline var PREVIEW_LOAD_DELAY:Float = 0.12;
	static inline var SONG_INFO_CARD_CACHE_LIMIT:Int = 32;
	static inline var SONG_INFO_CARD_WIDTH:Int = 402;
	static inline var SONG_INFO_ALBUM_SIZE:Int = 224;
	static inline var SONG_INFO_COVER_SIZE:Int = 184;
	static inline var SONG_INFO_CARD_GAP:Int = 16;
	static inline var SONG_INFO_DATA_HEIGHT:Int = 330;
	static inline var SONG_INFO_CARD_HEIGHT:Int = 570;
	static inline var SONG_INFO_SOCIAL_ICON_SIZE:Int = 24;
	static inline var SONG_INFO_LICENSE_ICON_SIZE:Int = 32;
	static final FREEPLAY_LINK_PLATFORMS:Array<String> = [
		'audius',
		'bandcamp',
		'bluesky',
		'buymeacoffe',
		'discord',
		'facebook',
		'instagram',
		'ko-fi',
		'newgrounds',
		'patreon',
		'soundcloud',
		'spotify',
		'tiktok',
		'x',
		'youtube',
		'yt-music'
	];
	public static var instSound:FlxSound = null;

	static inline var VIZ_BAR_COUNT:Int = 72;
	static inline var VIZ_VISIBLE_COUNT:Int = VIZ_BAR_COUNT - 9;

	public static inline var VIZ_BAR_MAX_H:Int = 150;
	public static inline var VIZ_BAR_FILL:Float = 0.62;
	public static inline var VIZ_MIN_H:Int = 2;
	public static inline var VIZ_SMOOTH_SPEED:Float = 18;
	public static inline var VIZ_UPDATE_INTERVAL:Float = 1 / 30;

	public var _curAccentColor:Int = 0xFFB566FF;
	public var _vizCurrentHeights:Array<Float> = [];
	public var _vizTargetHeights:Array<Float> = [];
	public var _vizUpdateAccum:Float = 0;
	var vizColorDirty:Bool = true;

	var _cardVisualSignatures:Array<String> = [];

	#if (MODS_ALLOWED && sys && !mobile)
	var modImportOverlay:ModImportOverlay = null;
	#end

	function getSelectedSongModFolder():String
	{
		if (songs == null || curSelected < 0 || curSelected >= songs.length || songs[curSelected] == null)
			return null;

		var modFolder:String = songs[curSelected].folder;
		if (modFolder == null || modFolder.length == 0)
			return null;
		return modFolder;
	}

	function getFreeplayBackgroundSignature(?songIndex:Int = -1):String
	{
		if (songIndex < 0)
			songIndex = curSelected;

		if (songs == null || songIndex < 0 || songIndex >= songs.length || songs[songIndex] == null)
			return 'default';

		var modFolder:String = songs[songIndex].folder;
		if (modFolder == null || modFolder.length == 0)
			return 'default';
		return modFolder;
	}

	function resolveFreeplayBackgroundGraphic(?songIndex:Int = -1):FlxGraphic
	{
		if (songIndex < 0)
			songIndex = curSelected;

		var bgGraphic:FlxGraphic = null;
		var signature = getFreeplayBackgroundSignature(songIndex);
		if (signature != 'default')
			bgGraphic = Paths.image('menuDesat', signature);
		if (bgGraphic == null)
			bgGraphic = Paths.image('menuDesat');
		return bgGraphic;
	}

	function applyFreeplayBackgroundGraphic(target:FlxSprite, bgGraphic:FlxGraphic):Void
	{
		if (target == null || bgGraphic == null)
			return;

		target.loadGraphic(bgGraphic);
		target.antialiasing = ClientPrefs.data.antialiasing;
		target.setGraphicSize(FlxG.width, FlxG.height);
		target.updateHitbox();
		target.origin.set(target.frameWidth * 0.5, target.frameHeight * 0.5);
		centerScaledFreeplayBackground(target);
	}

	inline function centerScaledFreeplayBackground(target:FlxSprite):Void
	{
		if (target == null || target.graphic == null)
			return;

		target.x = (FlxG.width - target.frameWidth) * 0.5;
		target.y = (FlxG.height - target.frameHeight) * 0.5;
	}

	function loadSelectedFreeplayBackground(?force:Bool = false):Void
	{
		if (bg == null)
			return;

		var signature = getFreeplayBackgroundSignature();
		if (!force && signature == currentBgSignature)
			return;

		var bgGraphic = resolveFreeplayBackgroundGraphic();
		if (bgGraphic == null)
			return;

		applyFreeplayBackgroundGraphic(bg, bgGraphic);
		bg.alpha = 1;
		bg.visible = true;
		if (bgTransition != null)
		{
			bgTransition.alpha = 0;
			bgTransition.visible = false;
		}
		currentBgSignature = signature;
		pendingBgSignature = null;
	}

	function queueSelectedFreeplayBackgroundSwap():Void
	{
		pendingBgSignature = getFreeplayBackgroundSignature();
		if (pendingBgSignature == currentBgSignature)
		{
			if (bgSwapTimer != null)
				bgSwapTimer.cancel();
			return;
		}

		if (bgSwapTimer != null)
			bgSwapTimer.cancel();

		if (bgSwapTimer == null)
			bgSwapTimer = new FlxTimer();
		bgSwapTimer.start(BG_SWAP_DELAY, function(_:FlxTimer)
		{
			performSelectedFreeplayBackgroundSwap();
		});
	}

	function performSelectedFreeplayBackgroundSwap():Void
	{
		if (bg == null || bgTransition == null)
			return;

		var signature = getFreeplayBackgroundSignature();
		if (signature == currentBgSignature || signature != pendingBgSignature)
			return;

		var bgGraphic = resolveFreeplayBackgroundGraphic();
		if (bgGraphic == null)
			return;

		applyFreeplayBackgroundGraphic(bgTransition, bgGraphic);
		bgTransition.color = intendedColor;
		bgTransition.alpha = 0;
		bgTransition.visible = true;

		if (bgFadeTweenIn != null)
			bgFadeTweenIn.cancel();
		if (bgFadeTweenOut != null)
			bgFadeTweenOut.cancel();

		bgFadeTweenOut = FlxTween.tween(bg, {alpha: 0}, 0.35, {ease: FlxEase.quadOut});
		bgFadeTweenIn = FlxTween.tween(bgTransition, {alpha: 1}, 0.35, {
			ease: FlxEase.quadOut,
			onComplete: function(_:FlxTween)
			{
				var previousBg = bg;
				bg = bgTransition;
				bgTransition = previousBg;
				bg.alpha = 1;
				bg.visible = true;
				bgTransition.alpha = 0;
				bgTransition.visible = false;
				currentBgSignature = signature;
				pendingBgSignature = null;
				bgFadeTweenIn = null;
				bgFadeTweenOut = null;
			}
		});
	}

	function refreshVizBarsLayout():Void
	{
		if (vizBarsGroup == null)
			return;

		var vizBarW:Float = FlxG.width / VIZ_VISIBLE_COUNT;
		var vizDrawW:Int = Std.int(Math.max(2, vizBarW - 10));
		var vizOffsetX:Float = (vizBarW - vizDrawW) * 0.5;

		for (i in 0...vizBarsGroup.members.length)
		{
			var vbar = vizBarsGroup.members[i];
			if (vbar == null)
				continue;

			vbar.x = i * vizBarW + vizOffsetX;
			vbar.scale.x = vizDrawW / vbar.frameWidth;
			vbar.y = FlxG.height - Math.max(VIZ_MIN_H, _vizCurrentHeights[i]);
			vbar.visible = true;
			vbar.alpha = 1.0;
		}
	}

	function ensureSongVisual(index:Int):Void
	{
		if (index < 0
			|| index >= songs.length
			|| songs[index] == null
			|| songs[index].songName == null
			|| songs[index].songName == "")
			return;
		if (index < songTextArray.length && songTextArray[index] != null)
			return;

		if (songTextArray.length < songs.length)
			songTextArray.resize(songs.length);
		if (iconArray.length < songs.length)
			iconArray.resize(songs.length);
		if (cardArray.length < songs.length)
			cardArray.resize(songs.length);
		if (cardAccentArray.length < songs.length)
			cardAccentArray.resize(songs.length);
		if (modTextArray.length < songs.length)
			modTextArray.resize(songs.length);
		if (_cardVisualSignatures.length < songs.length)
			_cardVisualSignatures.resize(songs.length);

		var card:FlxSprite = new FlxSprite();
		card.loadGraphic(Paths.image('ui/freeplay/song-card-normal'));
		card.setGraphicSize(470, 110);
		card.updateHitbox();
		_cardVisualSignatures[index] = 'surface:false';
		card.antialiasing = ClientPrefs.data.antialiasing;
		card.ID = index;
		card.visible = false;
		cardArray[index] = card;
		cardGroup.add(card);

		var accentBar:FlxSprite = new FlxSprite();
		if (sharedCardAccent == null)
		{
			MD3ShapeTools.fillRoundRect(accentBar, 10, 84, 5);
			sharedCardAccent = accentBar.graphic;
		}
		else
			accentBar.loadGraphic(sharedCardAccent);
		accentBar.origin.set(0, 0);
		accentBar.visible = false;
		cardAccentArray[index] = accentBar;
		cardAccentGroup.add(accentBar);

		var songText:FlxText = new FlxText(90, 320, 400, songs[index].songName, 32);
		songText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		songText.borderSize = 2;
		songText.ID = index;
		songText.visible = songText.active = false;
		songTextArray[index] = songText;
		grpSongs.add(songText);

		var previousModDirectory:String = Mods.currentModDirectory;
		Mods.currentModDirectory = songs[index].folder;

		var characterName = songs[index].songCharacter;
		if (characterName == null || characterName == "")
			characterName = "bf";

		var icon:HealthIcon = new HealthIcon(characterName);
		icon.scale.set(0.8, 0.8);
		icon.visible = icon.active = false;
		iconArray[index] = icon;
		iconGroup.add(icon);
		Mods.currentModDirectory = previousModDirectory;

		var modName:String = songs[index].folder;
		if (modName == null || modName == '')
			modName = "Friday Night Funkin";

		var modText:FlxText = new FlxText(0, 0, 430, modName, 16);
		modText.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		modText.borderSize = 1.5;
		modText.alpha = 0.7;
		modText.visible = false;
		modTextArray[index] = modText;
		modTextGroup.add(modText);
	}

	override function create()
	{
		// Paths.clearStoredMemory();
		// Paths.clearUnusedMemory();
		roundedImageCache = [];
		FlxG.mouse.visible = true;

		instance = this;
		freeplayMenuMusicActive = isFreeplayMenuMusicPlaying();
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
			MusicBeatState.switchState(backend.ScriptableState.tryCreate('ErrorState',
				new states.ErrorState(Language.getPhrase('freeplay.errors.no_weeks',
					'NO WEEKS ADDED FOR FREEPLAY\n\nPress {1} to go to the Week Editor Menu.\nPress {2} to return to Main Menu.', [accept, reject]),
					function() MusicBeatState.switchStateFactory(() -> new states.editors.WeekEditorState(), states.editors.WeekEditorState),
					function() MusicBeatState.switchState(MainMenuStateSelector.create()))));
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
				// Skip erect variant songs as they will be shown as difficulties
				var songName:String = song[0].toLowerCase();
				if (songName.endsWith('-erect'))
					continue;

				var colors:Array<Int> = song[2];
				if (colors == null || colors.length < 3)
				{
					colors = [146, 113, 253];
				}
				addSong(song[0], i, song[1], FlxColor.fromRGB(colors[0], colors[1], colors[2]));
			}
		}
		Mods.loadTopMod();

		bg = new FlxSprite();
		bgTransition = new FlxSprite();
		add(bg);
		add(bgTransition);
		loadSelectedFreeplayBackground(true);
		bgZoom = defaultBgZoom = 1;

		blackOverlay = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		blackOverlay.alpha = 0.1;
		add(blackOverlay);

		vizBarsGroup = new FlxTypedGroup<FlxSprite>();

		var vizBarW:Float = FlxG.width / VIZ_VISIBLE_COUNT;
		var vizDrawW:Int = Std.int(Math.max(2, vizBarW - 10));
		var vizOffsetX:Float = (vizBarW - vizDrawW) * 0.5;

		for (i in 0...VIZ_VISIBLE_COUNT)
		{
			var vbar:FlxSprite = new FlxSprite();
			vbar.makeGraphic(vizDrawW, 1, FlxColor.WHITE);
			vbar.origin.set(0, 0);
			vbar.x = i * vizBarW + vizOffsetX;
			vbar.y = FlxG.height - VIZ_MIN_H;
			vbar.alpha = 0.7;
			vbar.scale.y = VIZ_MIN_H;
			vbar.visible = true;

			vizBarsGroup.add(vbar);
		}
		_vizCurrentHeights.resize(VIZ_VISIBLE_COUNT);
		_vizTargetHeights.resize(VIZ_VISIBLE_COUNT);
		for (i in 0...VIZ_VISIBLE_COUNT)
		{
			_vizCurrentHeights[i] = VIZ_MIN_H;
			_vizTargetHeights[i] = VIZ_MIN_H;
		}

		freeplayVinyl = new FlxSprite(0, 0).loadGraphic(Paths.image('ui/freeplay/vinyl-decor'));
		freeplayVinyl.antialiasing = ClientPrefs.data.antialiasing;
		freeplayVinyl.setGraphicSize(0, FlxG.height);
		freeplayVinyl.updateHitbox();
		freeplayVinyl.x = -freeplayVinyl.width * 0.5;
		freeplayVinyl.y = 0;
		freeplayVinyl.alpha = 0.88;
		add(freeplayVinyl);
		add(vizBarsGroup);
		vizBarsGroup.visible = true;
		OptionsMenuTheme.syncAccent();
		lastThemeSignature = OptionsMenuTheme.signature();
		cardGroup = new FlxTypedGroup<FlxSprite>();
		add(cardGroup);
		cardAccentGroup = new FlxTypedGroup<FlxSprite>();
		add(cardAccentGroup);
		grpSongs = new FlxTypedGroup<FlxText>();
		add(grpSongs);
		modTextGroup = new FlxTypedGroup<FlxText>();
		add(modTextGroup);
		iconGroup = new FlxTypedGroup<HealthIcon>();
		add(iconGroup);
		songTextArray.resize(songs.length);
		iconArray.resize(songs.length);
		cardArray.resize(songs.length);
		cardAccentArray.resize(songs.length);
		modTextArray.resize(songs.length);
		_cardVisualSignatures.resize(songs.length);
		WeekData.setDirectoryFromWeek();

		// scoreText ya no se usa

		freeplayHeaderPanel = new FlxSprite(28, -12).loadGraphic(Paths.image('ui/freeplay/header-wave-panel'));
		freeplayHeaderPanel.setGraphicSize(540, 132);
		freeplayHeaderPanel.updateHitbox();
		freeplayHeaderPanel.alpha = 0.58;
		add(freeplayHeaderPanel);

		freeplayText = new FlxText(54, 22, 0, Language.getPhrase('freeplay.title', 'FREEPLAY'), 42);
		freeplayText.setFormat(Paths.font("vcr.ttf"), 42, FlxColor.WHITE, CENTER);
		freeplayText.borderSize = 0;
		freeplayText.updateHitbox();
		add(freeplayText);

		var songCountX:Float = freeplayText.x + freeplayText.width + 26;
		songCountBg = new FlxSprite(songCountX, 28);
		MD3ShapeTools.fillAndStrokeRoundRect(songCountBg, 178, 38, 19, 2, OptionsMenuTheme.cardFill(true), OptionsMenuTheme.cardStroke(false));
		songCountBg.alpha = 0.92;
		add(songCountBg);
		songCountIcon = new FlxText(songCountX + 14, 33, 24, '\uE8CD', 20);
		songCountIcon.setFormat(Paths.font('MaterialSymbolsRounded-Filled-Regular.ttf'), 20, FlxColor.WHITE, CENTER);
		add(songCountIcon);

		songCountText = new FlxText(songCountX + 38, 35, 126, '', 15);
		songCountText.setFormat(Paths.font('NotoSans-Medium.ttf'), 15, FlxColor.WHITE, CENTER);
		songCountText.alpha = 0.9;
		add(songCountText);

		searchField = new MaterialTextField(FlxG.width - 238, 12, 206,
			Language.getPhrase('freeplay.search.placeholder', Language.getPhrase('new_freeplay_search', 'Search...')));
		searchField.helperText = Language.getPhrase('freeplay.search.helper', 'Press B to focus, ESC to exit');
		searchField.onChange = function(value:String)
		{
			updateSongFilter(value);
		};
		add(searchField);
		createSongInfoCard();

		missingTextCardY = Math.max(90, (FlxG.height * 0.5) - 120);
		missingTextBG = new FlxSprite(missingTextHiddenX, missingTextCardY);
		MD3ShapeTools.fillAndStrokeRoundRect(missingTextBG, 430, 220, 24, 3, OptionsMenuTheme.cardFill(false), OptionsMenuTheme.cardStroke(true));
		missingTextBG.alpha = 0.96;
		missingTextBG.visible = false;
		add(missingTextBG);

		missingText = new FlxText(missingTextHiddenX + 20, missingTextCardY + 20, 390, '', 24);
		missingText.setFormat(Paths.font("vcr.ttf"), 24, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		missingText.borderSize = 2;
		missingText.scrollFactor.set();
		missingText.visible = false;
		add(missingText);

		if (curSelected >= songs.length)
			curSelected = 0;
		bg.color = songs[curSelected].color;
		intendedColor = bg.color;
		if (freeplayVinyl != null)
			freeplayVinyl.color = FlxColor.interpolate(intendedColor, FlxColor.WHITE, 0.28);
		tintSongInfoPanels(intendedColor);
		for (i in 0...vizBarsGroup.members.length)
		{
			var bar = vizBarsGroup.members[i];
			var lightBar = FlxColor.interpolate(intendedColor, FlxColor.WHITE, 0.3);
			if (bar != null)
				bar.color = lightBar;
		}
		lerpSelected = curSelected;

		curDifficulty = Math.round(Math.max(0, Difficulty.defaultList.indexOf(lastDifficultyName)));

		final space:String = (controls.mobileC) ? "X" : "SPACE";
		final control:String = (controls.mobileC) ? "C" : "CTRL";
		final reset:String = (controls.mobileC) ? "Y" : "RESET";

		var leText:String = Language.getPhrase('freeplay.actions',
			'{1} PLAY  •  {2} PREVIEW  •  {3} GAMEPLAY  •  {4} RESET SCORE  •  {5} BACK',
			[accept, space, control, reset, reject]);
		bottomString = leText;
		var size:Int = 14;
		bottomText = new FlxText(0, FlxG.height - 44, FlxG.width, leText, size);
		bottomText.setFormat(Paths.font('NotoSans-Medium.ttf'), size, FlxColor.WHITE, CENTER);
		bottomText.wordWrap = true;
		bottomText.alignment = CENTER;
		bottomText.scrollFactor.set();
		bottomText.y = FlxG.height - bottomText.height - 12;
		actionBarBg = new FlxSprite();
		MD3ShapeTools.fillAndStrokeRoundRect(actionBarBg, Std.int(Math.min(760, FlxG.width - 48)), Std.int(bottomText.height + 16), 20, 2,
			OptionsMenuTheme.cardFill(true), OptionsMenuTheme.cardStroke(false));
		actionBarBg.x = (FlxG.width - actionBarBg.width) * 0.5;
		actionBarBg.y = bottomText.y - 8;
		actionBarBg.alpha = 0.94;
		add(actionBarBg);
		actionBarIcon = new FlxText(actionBarBg.x + 16, actionBarBg.y + 7, 24, '\uE037', 22);
		actionBarIcon.setFormat(Paths.font('MaterialSymbolsRounded-Filled-Regular.ttf'), 22, FlxColor.WHITE, CENTER);
		actionBarIcon.alpha = 0.9;
		add(actionBarIcon);
		add(bottomText);

		player = new MusicPlayer(this);
		add(player);

		difficultySelector = new DifficultySelector();
		add(difficultySelector.cards);
		add(difficultySelector.items);
		add(difficultySelector.scoreTexts);

		#if funkin.vis
		_needsAnalyzerInit = true;
		#end
		Conductor.bpm = 102;

		songInfoCardOffsetX = FlxG.width + 64;
		changeSelection();
		refreshSongCount();
		updateTexts();

		super.create();

		#if (MODS_ALLOWED && sys && !mobile)
		FlxG.stage.window.onDropFile.add(onDropFile);
		#end

		addTouchPad('LEFT_FULL', 'A_B_C_X_Y_Z');
		addTouchPadCamera();
		if (touchPad != null)
		{
			touchPad.visible = true;
			touchPad.updateTrackedButtons();
		}
		freeplayTouchInputBlockTime = 0.12;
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
		{
			touchPad.visible = true;
			touchPad.updateTrackedButtons();
		}
		freeplayTouchInputBlockTime = 0.12;
	}

	inline function touchActionReleased(button:Dynamic):Bool
	{
		return freeplayTouchInputBlockTime <= 0 && button != null && button.justReleased;
	}

	function hideMissingCard(?instant:Bool = false):Void
	{
		if (missingTextTween != null)
		{
			missingTextTween.cancel();
			missingTextTween = null;
		}

		if (instant)
		{
			missingTextBG.x = missingTextHiddenX;
			missingText.x = missingTextHiddenX + 28;
			missingText.visible = false;
			missingTextBG.visible = false;
			return;
		}

		if (!missingText.visible && !missingTextBG.visible)
			return;

		missingTextTween = FlxTween.tween(missingTextBG, {x: missingTextHiddenX}, 0.22, {
			ease: FlxEase.expoIn,
			onUpdate: function(_)
			{
				missingText.x = missingTextBG.x + 28;
			},
			onComplete: function(_)
			{
				missingText.visible = false;
				missingTextBG.visible = false;
				missingText.x = missingTextHiddenX + 28;
				missingTextTween = null;
			}
		});
	}

	function updateMissingCardLayout(message:String):Void
	{
		final displayText = (message != null && message.length > 0) ? message :
			Language.getPhrase('freeplay.errors.no_chart', 'No chart is available for this difficulty.');
		missingText.text = displayText;
		missingText.wordWrap = true;
		missingText.fieldWidth = FlxG.width - 136;
		if (missingText.textField != null)
			missingText.textField.autoSize = openfl.text.TextFieldAutoSize.LEFT;

		final textField = missingText.textField;
		final textW:Int = Std.int(Math.ceil((textField != null ? textField.textWidth : missingText.width) + 1));
		final textH:Int = Std.int(Math.ceil((textField != null ? textField.textHeight : missingText.height) + 1));
		final padX:Int = 28;
		final padY:Int = 28;
		final cardW:Int = Std.int(Math.min(FlxG.width - 80, Math.max(360, textW + padX * 2)));
		final cardH:Int = Std.int(Math.max(120, textH + padY * 2));

		missingTextHiddenX = -cardW - 40;
		missingTextCardY = Math.max(90, (FlxG.height * 0.5) - (cardH * 0.5));
		missingTextBG.y = missingTextCardY;
		MD3ShapeTools.fillAndStrokeRoundRect(missingTextBG, cardW, cardH, 24, 3, OptionsMenuTheme.cardFill(false), OptionsMenuTheme.cardStroke(true));
		missingTextBG.x = missingTextHiddenX;
		missingTextBG.visible = true;
		missingText.visible = true;
		missingText.fieldWidth = cardW - padX * 2;
		missingText.x = missingTextBG.x + padX;
		missingText.y = missingTextCardY + padY - 2;
	}

	function showMissingCard(message:String):Void
	{
		if (missingTextTween != null)
		{
			missingTextTween.cancel();
			missingTextTween = null;
		}

		updateMissingCardLayout(message);

		missingTextTween = FlxTween.tween(missingTextBG, {x: missingTextShownX}, 0.28, {
			ease: FlxEase.expoOut,
			onUpdate: function(_)
			{
				missingText.x = missingTextBG.x + 28;
			},
			onComplete: function(_)
			{
				missingTextTween = null;
			}
		});
	}

	public function addSong(songName:String, weekNum:Int, songCharacter:String, color:Int)
	{
		songs.push(new SongMetadata(songName, weekNum, songCharacter, color));
	}

	function getChartPlayError(song:SwagSong):String
	{
		if (song == null)
			return Language.getPhrase('freeplay.errors.no_chart', 'No chart is available for this difficulty!');
		if (song.notes == null || song.notes.length == 0)
			return Language.getPhrase('freeplay.errors.no_chart', 'No chart is available for this difficulty!');
		if (!isValidBpm(song.bpm))
			return Language.getPhrase('freeplay.errors.invalid_bpm', 'This chart has an invalid BPM, so it cannot be played.');

		for (section in song.notes)
		{
			if (section == null)
				continue;
			if (section.changeBPM == true && !isValidBpm(section.bpm))
				return Language.getPhrase('freeplay.errors.invalid_bpm', 'This chart has an invalid BPM, so it cannot be played.');
		}
		return null;
	}

	inline function isValidBpm(value:Null<Float>):Bool
		return value != null && !Math.isNaN(value) && value > 0;

	function songMatchesFilter(song:SongMetadata, queryLower:String):Bool
	{
		if (song == null || queryLower == null || queryLower.length == 0)
			return true;

		var songName:String = song.songName != null ? song.songName.toLowerCase() : "";
		var folderName:String = song.folder != null ? song.folder.toLowerCase() : "";
		var characterName:String = song.songCharacter != null ? song.songCharacter.toLowerCase() : "";

		return songName.contains(queryLower) || folderName.contains(queryLower) || characterName.contains(queryLower);
	}

	function updateSongFilter(value:String):Void
	{
		songSearchQuery = StringTools.trim(value != null ? value : "");

		if (songSearchQuery.length > 0)
		{
			var query:String = songSearchQuery.toLowerCase();
			var matchedIndex:Int = -1;

			for (i in 0...songs.length)
			{
				if (songMatchesFilter(songs[i], query))
				{
					matchedIndex = i;
					break;
				}
			}

			if (matchedIndex != -1 && matchedIndex != curSelected)
			{
				curSelected = matchedIndex;
				lerpSelected = curSelected;
				changeSelection(0, false);
			}
		}

		refreshSongCount();
		updateTexts();
	}

	function refreshSongCount():Void
	{
		if (songCountText == null)
			return;

		var query:String = StringTools.trim(songSearchQuery != null ? songSearchQuery.toLowerCase() : '');
		var visibleCount:Int = 0;
		for (song in songs)
			if (songMatchesFilter(song, query))
				visibleCount++;

		songCountText.text = Language.getPhrase('freeplay.song_count', '{1} SONGS', [visibleCount]);
	}

	function updateCurrentBpmFromSelection():Void
	{
		if (songs == null || songs.length == 0 || curSelected < 0 || curSelected >= songs.length)
		{
			currentBPM = 102;
			Conductor.bpm = currentBPM;
			return;
		}

		var selectedSong:SongMetadata = songs[curSelected];
		var resolvedBpm:Float = 102;

		try
		{
			var diffName:String = Difficulty.list != null && curDifficulty >= 0 && curDifficulty < Difficulty.list.length
				? Difficulty.list[curDifficulty] : Difficulty.getDefault();
			var chartPath:String = resolveSongChartPath(selectedSong, curDifficulty, diffName);
			var chartBpm:Float = readChartHeaderBpm(chartPath);
			if (chartBpm > 0)
				resolvedBpm = chartBpm;
		}
		catch (e:Dynamic)
		{
			trace('[FreePlay] BPM resolve failed: $e');
		}

		currentBPM = resolvedBpm;
		Conductor.bpm = currentBPM;
	}

	function weekIsLocked(name:String):Bool
	{
		var leWeek:WeekData = WeekData.weeksLoaded.get(name);
		return (!leWeek.startUnlocked
			&& leWeek.weekBefore.length > 0
			&& (!StoryMenuState.weekCompleted.exists(leWeek.weekBefore) || !StoryMenuState.weekCompleted.get(leWeek.weekBefore)));
	}

	function isFreeplayMenuMusicPlaying():Bool
	{
		var menuSound:openfl.media.Sound = getFreeplayMenuMusicSound();
		return FlxG.sound.music != null
			&& FlxG.sound.music.playing
			&& menuSound != null
			&& @:privateAccess FlxG.sound.music._sound == menuSound;
	}

	function playFreeplayMenuMusic(volume:Float = 0, fadeDuration:Float = 0, targetVolume:Float = 0.7, forceRestart:Bool = false):Void
	{
		if (!forceRestart && isFreeplayMenuMusicPlaying())
		{
			freeplayMenuMusicActive = true;
			instSound = null;
			if (FlxG.sound.music != null && fadeDuration > 0)
				FlxG.sound.music.fadeIn(fadeDuration, FlxG.sound.music.volume, targetVolume);
			return;
		}

		FlxG.sound.playMusic(getFreeplayMenuMusicSound(), volume, true);
		freeplayMenuMusicActive = true;
		instSound = null;

		if (FlxG.sound.music != null && fadeDuration > 0)
			FlxG.sound.music.fadeIn(fadeDuration, volume, targetVolume);
	}

	static function getFreeplayMenuMusicSound():openfl.media.Sound
	{
		var sound:openfl.media.Sound = Paths.music(Mods.getMenuMusic(Mods.currentModDirectory));
		if (sound != null)
			freeplayMenuMusicSound = sound;
		return freeplayMenuMusicSound;
	}

	var instPlaying:Int = -1;
	var freeplayMenuMusicActive:Bool = false;
	static var freeplayMenuMusicSound:openfl.media.Sound = null;

	public static var vocals:FlxSound = null;
	public static var opponentVocals:FlxSound = null;

	var holdTime:Float = 0;

	var stopMusicPlay:Bool = false;

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		#if (MODS_ALLOWED && sys && !mobile)
		if (modImportOverlay != null)
		{
			updateModImport();
			return;
		}
		#end
		if (freeplayTouchInputBlockTime > 0)
			freeplayTouchInputBlockTime -= elapsed;

		var searchFocused:Bool = searchField != null && searchField.focused;
		var touchUp:Bool = touchPad != null && touchPad.buttonUp != null && touchPad.buttonUp.justPressed;
		var touchDown:Bool = touchPad != null && touchPad.buttonDown != null && touchPad.buttonDown.justPressed;
		var touchA:Bool = touchPad != null && touchPad.buttonA != null && touchPad.buttonA.justPressed;
		var touchB:Bool = touchPad != null && touchPad.buttonB != null && touchPad.buttonB.justPressed;
		var touchC:Bool = touchPad != null && touchPad.buttonC != null && touchPad.buttonC.justPressed;
		var touchX:Bool = touchPad != null && touchPad.buttonX != null && touchPad.buttonX.justPressed;
		var touchY:Bool = touchPad != null && touchPad.buttonY != null && touchPad.buttonY.justPressed;
		var touchZ:Bool = touchPad != null && touchPad.buttonZ != null && touchPad.buttonZ.justPressed;

		if (searchFocused && FlxG.keys.justPressed.ESCAPE)
		{
			searchField.blur();
			updateTexts(elapsed);
			return;
		}

		if (searchField != null && searchField.escapeConsumed)
		{
			searchField.escapeConsumed = false;
			updateTexts(elapsed);
			return;
		}

		if (handleSongInfoLinkMouse())
		{
			updateTexts(elapsed);
			return;
		}
		enforceSongPreviewWindow();

		#if (target.threaded && sys)
		// Dispatch a pending inst sound loaded by the background thread.
		// playMusic() and all OpenAL calls must happen on the main thread.
		_instLoadMutex.acquire();
		var pendingSound:openfl.media.Sound = _pendingInstSound;
		var pendingToken:Int = _pendingInstToken;
		var pendingIndex:Int = _pendingInstIndex;
		var pendingBpm:Float = _pendingInstBpm;
		if (pendingSound != null)
			_pendingInstSound = null;
		_instLoadMutex.release();

		if (pendingSound != null && pendingToken == previewLoadToken && pendingIndex == curSelected)
		{
			try
			{
				var cacheKey:String = getInstPreviewCacheKey(songs[pendingIndex]);
				if (cacheKey != null && cacheKey.length > 0)
					cachePreviewSound(cacheKey, pendingSound);

				freeplayMenuMusicActive = false;
				FlxG.sound.playMusic(pendingSound, 0, true);
				applySongPreviewStart(songs[pendingIndex]);
				FlxG.sound.music.fadeIn(1.0, 0, 0.7);
				instSound = FlxG.sound.music;
				instPlaying = pendingIndex;

				if (songInfoCardData != null && pendingIndex == curSelected && songInfoCardData.durationMs <= 0 && pendingSound.length > 0)
				{
					songInfoCardData.durationMs = pendingSound.length;
					if (songInfoCardStats != null)
						songInfoCardStats.text = formatSongInfoStats(songInfoCardData);
				}

				Conductor.bpm = pendingBpm;

				#if funkin.vis
				_analyzer = null;
				_analyzerLevels = null;
				_needsAnalyzerInit = true;
				#end
			}
			catch (e:Dynamic)
			{
				trace('[FreePlay] Error playing async-loaded inst: $e');
				playFreeplayMenuMusic(0.7);
			}
		}
		#end

		#if (target.threaded && sys)
		_songCardMutex.acquire();
		var pendingCard:FreeplaySongCardData = _pendingSongCardData;
		var pendingCardToken:Int = _pendingSongCardToken;
		var pendingCardIndex:Int = _pendingSongCardIndex;
		if (pendingCard != null)
			_pendingSongCardData = null;
		_songCardMutex.release();

		if (pendingCard != null && pendingCardToken == songInfoCardLoadToken && pendingCardIndex == curSelected)
		{
			applySongInfoCardData(pendingCard);
		}
		#end

		// Full-width bottom spectral visualizer bars — driven exclusively by SpectralAnalyzer.
		#if funkin.vis
		if (FlxG.sound.music != _vizMusicRef)
		{
			_vizMusicRef = FlxG.sound.music;
			_analyzer = null;
			_analyzerLevels = null;
			_vizAnalyzerSource = null;
			_needsAnalyzerInit = _vizMusicRef != null;
		}

		// Lazy-init: attach to FlxG.sound.music as soon as __audioSource is ready.
		// Both inst preview and freeplay bg music go through FlxG.sound.music now.
		if (_needsAnalyzerInit && FlxG.sound.music != null && FlxG.sound.music.playing)
		{
			@:privateAccess
			if (FlxG.sound.music._channel != null && FlxG.sound.music._channel.__audioSource != null)
			{
				_vizAnalyzerSource = backend.AssetLoader.analyzerSource(FlxG.sound.music._channel.__audioSource);
				if (_vizAnalyzerSource == null)
				{
					_needsAnalyzerInit = false;
				}
				else
				{
					_analyzer = new SpectralAnalyzer(_vizAnalyzerSource, VIZ_BAR_COUNT, 0.16, 25);
					_analyzer.minFreq = 40;
					_analyzer.maxFreq = 18000;
					_analyzer.minDb = -80;
					_analyzer.maxDb = -15;
					#if mobile
					_analyzer.fftN = 256;
					#elseif !web
					_analyzer.fftN = 512;
					#end
					_needsAnalyzerInit = false;
				}
			}
		}
		_vizUpdateAccum += elapsed;
		if (vizBarsGroup != null)
		{
			if (_vizUpdateAccum >= VIZ_UPDATE_INTERVAL)
			{
				_vizUpdateAccum %= VIZ_UPDATE_INTERVAL;
				if (_analyzer != null)
				{
					try
					{
						_analyzerLevels = _analyzer.getLevels(_analyzerLevels);
					}
					catch (_:Dynamic)
					{
						_analyzer = null;
						_vizAnalyzerSource = null;
						_analyzerLevels = [];
					}
					for (i in 0...vizBarsGroup.members.length)
					{
						var level:Float = (i < _analyzerLevels.length) ? _analyzerLevels[i].value : 0.0;
						var bandPos:Float = i / (VIZ_BAR_COUNT - 1);
						var lowBias:Float = 1.0 - bandPos;
						var highBias:Float = bandPos;
						var rhythmicPulse:Float = 0.72 + (0.28 * Math.abs(Math.sin((Conductor.songPosition * (0.004 + bandPos * 0.003)) + (i * 0.11))));
						var shapedLevel:Float = Math.pow(Math.max(0, level), 0.78);
						var spectralH:Float = shapedLevel * VIZ_BAR_MAX_H;
						var bandEmphasis:Float = (spectralH * (0.55 + lowBias * 0.30 + highBias * 0.15)) + (rhythmicPulse * (12 + highBias * 18));
						_vizTargetHeights[i] = Math.max(VIZ_MIN_H, bandEmphasis);
					}
				}
				else
				{
					_vizBeatPulse = Math.max(0, _vizBeatPulse - elapsed * 1.8);
					for (i in 0...vizBarsGroup.members.length)
					{
						var bandPos:Float = i / (VIZ_BAR_COUNT - 1);
						var wave:Float = Math.abs(Math.sin((Conductor.songPosition * (0.003 + bandPos * 0.0025)) + (i * 0.29)));
						var fallbackH:Float = VIZ_MIN_H + 6 + (wave * (18 + bandPos * 32)) + (_vizBeatPulse * (12 + bandPos * 10));
						_vizTargetHeights[i] = Math.max(VIZ_MIN_H, fallbackH);
					}
				}
			}

			var lerpFactor:Float = 1 - Math.exp(-elapsed * VIZ_SMOOTH_SPEED);
			for (i in 0...vizBarsGroup.members.length)
			{
				var vbar = vizBarsGroup.members[i];
				if (vbar == null)
					continue;

				var curH:Float = _vizCurrentHeights[i];
				var targetH:Float = _vizTargetHeights[i];
				curH = FlxMath.lerp(targetH, curH, 1 - lerpFactor);
				_vizCurrentHeights[i] = curH;

				vbar.scale.y = Math.max(1, curH);
				// vbar.x is set once at create() — vizBarW/vizOffsetX are constants
				vbar.y = FlxG.height - Math.max(VIZ_MIN_H, curH);
				vbar.alpha = 1.0;
				vbar.visible = true;
				if (vizColorDirty)
				{
					var colorMix:Float = 0.28 + (0.22 * (i / (VIZ_BAR_COUNT - 1)));
					vbar.color = FlxColor.interpolate(intendedColor, FlxColor.WHITE, colorMix);
				}
			}
			vizColorDirty = false;
		}
		#end

		if (songs.length < 1)
			return;

		if (FlxG.sound.music == null)
			playFreeplayMenuMusic(0.7);

		if (FlxG.sound.music == null)
			return;

		if (FlxG.sound.music.volume < 0.7)
			FlxG.sound.music.volume += 0.5 * elapsed;

		Conductor.songPosition = FlxG.sound.music.time;

		bgZoom = FlxMath.lerp(defaultBgZoom, bgZoom, Math.exp(-elapsed * 3.125));
		bg.scale.set(bgZoom, bgZoom);
		centerScaledFreeplayBackground(bg);
		if (freeplayVinyl != null)
		{
			freeplayVinylRotation = (freeplayVinylRotation + elapsed * Math.max(6, currentBPM * 0.12)) % 360;
			freeplayVinyl.angle = freeplayVinylRotation;
		}
		if (bgTransition != null)
		{
			bgTransition.scale.set(bgZoom, bgZoom);
			centerScaledFreeplayBackground(bgTransition);
		}

		lerpScore = Math.floor(FlxMath.lerp(intendedScore, lerpScore, Math.exp(-elapsed * 24)));
		lerpRating = FlxMath.lerp(intendedRating, lerpRating, Math.exp(-elapsed * 12));

		if (Math.abs(lerpScore - intendedScore) <= 10)
			lerpScore = intendedScore;
		if (Math.abs(lerpRating - intendedRating) <= 0.01)
			lerpRating = intendedRating;

		var shiftMult:Int = 1;
		if ((FlxG.keys.pressed.SHIFT || touchZ) && !player.playingMusic)
			shiftMult = 3;

		if (!searchFocused && !player.playingMusic)
		{
			if (!inDifficultySelect)
			{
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
					if (controls.UI_UP_P || touchUp)
					{
						changeSelection(-shiftMult);
						holdTime = 0;
					}
					if (controls.UI_DOWN_P || touchDown)
					{
						changeSelection(shiftMult);
						holdTime = 0;
					}

					if (controls.UI_DOWN || controls.UI_UP || touchDown || touchUp)
					{
						var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
						holdTime += elapsed;
						var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);
						if (holdTime > 0.5 && checkNewHold - checkLastHold > 0)
							changeSelection((checkNewHold - checkLastHold) * ((controls.UI_UP || touchUp) ? -shiftMult : shiftMult));
					}
					if (FlxG.mouse.wheel != 0)
					{
						FlxG.sound.play(Paths.sound('scrollMenu'), 0.2);
						changeSelection(-shiftMult * FlxG.mouse.wheel, false);
					}
				}
			}
			else
			{
				if (controls.UI_UP_P || touchUp)
					changeDifficultySelection(-1);
				if (controls.UI_DOWN_P || touchDown)
					changeDifficultySelection(1);
				if (FlxG.mouse.wheel != 0)
					changeDifficultySelection(-FlxG.mouse.wheel);
			}

		}

		if (!searchFocused && FlxG.keys.justPressed.B && !player.playingMusic && searchField != null)
		{
			searchField.focus();
		}

		if (!searchFocused && (controls.BACK || touchB #if android || FlxG.android.justReleased.BACK #end))
		{
			if (player.playingMusic)
			{
				var menuAlreadyPlaying:Bool = isFreeplayMenuMusicPlaying();
				if (!menuAlreadyPlaying && FlxG.sound.music != null)
					FlxG.sound.music.stop();
				destroyFreeplayVocals();
				if (!menuAlreadyPlaying && FlxG.sound.music != null)
					FlxG.sound.music.volume = 0;
				instPlaying = -1;

				player.playingMusic = false;
				player.switchPlayMusic();

				playFreeplayMenuMusic(0, 1, 1);
			}
			else if (inDifficultySelect)
			{
				exitDifficultySelect();
			}
			else
			{
				persistentUpdate = false;
				FlxG.sound.play(Paths.sound('cancelMenu'));
				stopInstPreview(false);
				destroyFreeplayVocals();
				Mods.loadTopMod();
				var menuAlreadyPlaying:Bool = isFreeplayMenuMusicPlaying();
				if (!menuAlreadyPlaying && FlxG.sound.music != null)
				{
					FlxG.sound.music.stop();
					freeplayMenuMusicActive = false;
				}
				playFreeplayMenuMusic(0.7);
				stopMusicPlay = true;
				MusicBeatState.switchState(MainMenuStateSelector.create());
			}
		}

		if (!searchFocused
			&& (FlxG.keys.justPressed.CONTROL || touchC)
			&& !player.playingMusic)
		{
			persistentUpdate = false;
			removeTouchPad();
			openSubState(backend.ScriptableSubstate.tryCreate('options.GameplayChangersSubstate', new GameplayChangersSubstate()));
		}
		if (!searchFocused && (FlxG.keys.justPressed.SPACE || touchX))
		{
			if (instPlaying != curSelected && !player.playingMusic)
			{
				destroyFreeplayVocals();
				FlxG.sound.music.volume = 0;

				Mods.currentModDirectory = songs[curSelected].folder;

				// Load all available difficulties for this song before loading the chart
				Difficulty.loadForSong(songs[curSelected].songName);

				// Make sure curDifficulty is within bounds
				if (curDifficulty >= Difficulty.list.length)
					curDifficulty = 0;

				var poop:String = Highscore.formatSong(songs[curSelected].songName.toLowerCase(), curDifficulty);
				Song.loadFromJson(poop, songs[curSelected].songName.toLowerCase());
				var chartError:String = getChartPlayError(PlayState.SONG);
				if (chartError != null)
				{
					showMissingCard(chartError);
					FlxG.sound.play(Paths.sound('cancelMenu'));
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
				freeplayMenuMusicActive = false;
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
		else if (!searchFocused
			&& (controls.ACCEPT || touchA)
			&& !player.playingMusic)
		{
			if (confirmedSongIndex != curSelected)
			{
				confirmSelectedSong();
			}
			else if (!inDifficultySelect)
			{
				enterDifficultySelect();
			}
			else if (difficultySongIndex != curSelected)
			{
				// Browsing does not dismiss the inline selector. Confirming a different
				// song is the explicit action that replaces it.
				enterDifficultySelect();
			}
			else
			{
				persistentUpdate = false;

				var songLowercase:String = Paths.formatToSongPath(songs[curSelected].songName);
				// The selector has its own cursor. Commit it before creating PlayState:
				// PlayState uses storyDifficulty for chart-dependent systems after the
				// loader has read the pending chart. Leaving it at Normal made a visibly
				// selected Hard/Easy session behave as Normal.
				var selectedDifficulty:Int = Std.int(FlxMath.bound(difficultySelector.curSelected, 0, Difficulty.list.length - 1));
				difficultySelector.curSelected = selectedDifficulty;
				curDifficulty = selectedDifficulty;
				PlayState.storyDifficulty = selectedDifficulty;
				lastDifficultyName = Difficulty.getString(selectedDifficulty, false);
				songs[curSelected].lastDifficulty = lastDifficultyName;
				var poop:String = Highscore.formatSong(songLowercase, selectedDifficulty);

				var report = SongChecker.inspectRequest(poop, songLowercase);
				if (!report.hasErrors)
				{
					try SongChecker.inspectSong(report, Song.loadFromJson(poop, songLowercase))
					catch (e:Dynamic)
						report.add(SongCheckSeverity.ERROR, 'chart-load-exception',
							Language.getPhrase('freeplay.errors.chart_load_exception', 'Unexpected error while loading the chart: {1}', [Std.string(e)]), report.chartPath);
				}
				if (report.hasErrors)
				{
					PlayState.SONG = null;
					persistentUpdate = true;
					showMissingCard(report.displayText());
					FlxG.sound.play(Paths.sound('cancelMenu'));
					trace(report.displayText(100));
					return;
				}
				if (report.issues.length > 0) trace(report.displayText(100));
				PlayState.isStoryMode = false;
				@:privateAccess
				if (PlayState._lastLoadedModDirectory != Mods.currentModDirectory)
				{
					trace('CHANGED MOD DIRECTORY, RELOADING STUFF');
					Paths.freeGraphicsFromMemory();
				}
				LoadingState.returnState = FreeplayStateSelector.create(); // Establecer estado de retorno
				LoadingState.prepareToSong();
				LoadingState.loadAndSwitchState(new PlayState());
				#if !SHOW_LOADING_SCREEN FlxG.sound.music.stop(); #end
				stopMusicPlay = true;
				destroyFreeplayVocals();
				#if (MODS_ALLOWED && DISCORD_ALLOWED)
				DiscordClient.loadModRPC();
				#end
			}
		}
		else if (!searchFocused && (controls.RESET || touchY) && !player.playingMusic)
		{
			persistentUpdate = false;
			removeTouchPad();
			openSubState(backend.ScriptableSubstate.tryCreate('ResetScoreSubState',
				new ResetScoreSubState(songs[curSelected].songName, curDifficulty, songs[curSelected].songCharacter)));
			FlxG.sound.play(Paths.sound('scrollMenu'));
		}

		#if (MODS_ALLOWED && sys && !mobile)
		if (!searchFocused && !player.playingMusic && FlxG.keys.justPressed.F5)
		{
			reloadModsFromFreeplay();
			return;
		}
		#end

		updateSongInfoCardLayout();
		updateTexts(elapsed);
	}

	function getVocalFromCharacter(char:String)
	{
		try
		{
			var path:String = Paths.getPath('characters/$char.json', TEXT);
			var rawText:String = AssetLoader.loadText(path);
			if (rawText == null || rawText.length == 0)
				return null;
			var character:Dynamic = Json.parse(rawText);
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

		hideMissingCard(true);
	}

	function enterDifficultySelect()
	{
		if (inDifficultySelect && difficultySongIndex == curSelected)
			return;

		inDifficultySelect = true;
		difficultySongIndex = curSelected;
		FlxG.sound.play(Paths.sound('scrollMenu'));
		difficultySelector.loadDifficulties();
		if (Difficulty.list == null || Difficulty.list.length == 0)
			Difficulty.list = ['Normal'];
		curDifficulty = Std.int(FlxMath.bound(curDifficulty, 0, Difficulty.list.length - 1));
		difficultySelector.curSelected = curDifficulty;
		difficultySelector.lerpSelected = curDifficulty;

		FlxTween.cancelTweensOf(this);
		FlxTween.cancelTweensOf(difficultySelector);
		hideSongInfoCard();
		difficultySelector.enterProgress = 0;
		FlxTween.tween(this, {songsOffsetX: -1000}, 0.3, {ease: FlxEase.expoOut});
		FlxTween.tween(blackOverlay, {alpha: 0.6}, 0.45, {ease: FlxEase.sineInOut});
		FlxTween.tween(difficultySelector, {enterProgress: 1}, 0.4, {ease: FlxEase.expoOut, startDelay: 0.1});
	}

	function exitDifficultySelect(?playSound:Bool = true)
	{
		if (!inDifficultySelect && difficultySelector.enterProgress <= 0)
			return;
		inDifficultySelect = false;
		difficultySongIndex = -1;
		if (playSound)
			FlxG.sound.play(Paths.sound('cancelMenu'));

		FlxTween.tween(difficultySelector, {enterProgress: 0}, 0.25, {
			ease: FlxEase.expoIn,
			onComplete: function(twn:FlxTween)
			{
				difficultySelector.items.clear();
				difficultySelector.cards.clear();
				difficultySelector.scoreTexts.clear();
			}
		});

		FlxTween.tween(this, {songsOffsetX: 0}, 0.3, {ease: FlxEase.expoOut});
		FlxTween.tween(blackOverlay, {alpha: 0.1}, 0.45, {ease: FlxEase.sineInOut});
		showSongInfoCard();
	}

	function changeDifficultySelection(change:Int = 0)
	{
		difficultySelector.changeSelection(change);
		// Keep the gameplay loader and the visible card on the same difficulty.
		// Without this assignment a selected Easy/Hard card could still load the
		// previously cached Normal chart.
		curDifficulty = difficultySelector.curSelected;
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);

		#if !switch
		intendedScore = Highscore.getScore(songs[curSelected].songName, difficultySelector.curSelected);
		intendedRating = Highscore.getRating(songs[curSelected].songName, difficultySelector.curSelected);
		#end

		difficultySelector.updateScoreTexts();
	}

	function getTouchSongAt(x:Float, y:Float):Int
	{
		// Cards and labels live in different groups. Use the stable song ID,
		// never a group's transient member position.
		for (card in cardArray)
		{
			if (card != null && card.visible && x >= card.x && x <= card.x + card.width && y >= card.y && y <= card.y + card.height)
				return card.ID;
		}
		for (item in grpSongs.members)
		{
			if (item == null || !item.visible)
				continue;
			if (x >= item.x && x <= item.x + item.width && y >= item.y && y <= item.y + item.height)
				return item.ID;
		}
		return TouchScrollHandler.NO_TARGET;
	}

	function selectTouchSong(index:Int):Void
	{
		if (index < 0 || index >= songs.length)
			return;
		if (index == curSelected)
		{
			if (confirmedSongIndex != curSelected)
				confirmSelectedSong();
			else if (!inDifficultySelect || difficultySongIndex != curSelected)
				enterDifficultySelect();
			return;
		}
		curSelected = index;
		// Resolve the visual carousel before the next tap, otherwise the user can
		// release over a card that moved to another logical index.
		lerpSelected = curSelected;
		changeSelection(0);
	}

	function getTouchDifficultyAt(x:Float, y:Float):Int
	{
		for (index => card in difficultySelector.cards.members)
			if (card != null && card.visible && x >= card.x && x <= card.x + card.width && y >= card.y && y <= card.y + card.height)
				return index;
		return TouchScrollHandler.NO_TARGET;
	}

	function changeSelection(change:Int = 0, playSound:Bool = true)
	{
		if (player.playingMusic)
			return;

		hideMissingCard();

		curSelected = FlxMath.wrap(curSelected + change, 0, songs.length - 1);
		if (playSound)
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		if (browsedSongIndex == curSelected)
			return;
		browsedSongIndex = curSelected;
		confirmedSongIndex = -1;
		selectedSongDataLoadToken++;
		songInfoCardLoadToken++;
		previewLoadToken++;
		if (selectedSongDataTimer != null) selectedSongDataTimer.cancel();
		if (songInfoCardLoadTimer != null) songInfoCardLoadTimer.cancel();
		if (previewTimer != null) previewTimer.cancel();
		if (previewLoadTimer != null) previewLoadTimer.cancel();
		if (bgSwapTimer != null) bgSwapTimer.cancel();
		if (songInfoCardTween != null) { songInfoCardTween.cancel(); songInfoCardTween = null; }
		songInfoCardOffsetX = FlxG.width + 64;
		setFreeplayLoadingUi(false);
	}

	function confirmSelectedSong():Void
	{
		if (curSelected < 0 || curSelected >= songs.length || songs[curSelected] == null)
			return;
		confirmedSongIndex = curSelected;
		FlxG.sound.play(Paths.sound('confirmMenu'), 0.4);
		ensureSongVisual(curSelected);
		var card = cardArray[curSelected];
		var song = songs[curSelected];
		var meta = loadSongMeta(song);
		var songKey = Paths.formatToSongPath(song.songName);
		var cardKey = meta != null && meta.cardKey != null ? meta.cardKey : 'albumRoll/cards/$songKey';
		var image = getOptionalSongImage(cardKey, song, false);
		if (loadRoundedGraphic(card, image, 470, 110, 22, 'listCard:$cardKey'))
			_cardVisualSignatures[curSelected] = 'custom:$cardKey';
		_lastListSelection = -1;

		queueSelectedFreeplayBackgroundSwap();

		var newColor:Int = songs[curSelected].color;
		if (newColor != intendedColor)
		{
			intendedColor = newColor;
			vizColorDirty = true;
			FlxTween.cancelTweensOf(bg);
			FlxTween.color(bg, 1, bg.color, intendedColor);
			if (freeplayVinyl != null)
			{
				FlxTween.cancelTweensOf(freeplayVinyl);
				FlxTween.color(freeplayVinyl, 0.45, freeplayVinyl.color, FlxColor.interpolate(intendedColor, FlxColor.WHITE, 0.28));
			}
			tintSongInfoPanels(intendedColor, 0.45);
			#if !funkin.vis
			for (bar in 0...vizBarsGroup.members.length)
			{
				var vizBar:FlxSprite = vizBarsGroup.members[bar];
				var lightBar = FlxColor.interpolate(intendedColor, FlxColor.WHITE, 0.3);
				if (vizBar == null)
					continue;
				FlxTween.cancelTweensOf(vizBar);
				if (vizBar != null)
					FlxTween.color(vizBar, 1, vizBar.color, lightBar);
			}
			#end
		}

		Mods.currentModDirectory = songs[curSelected].folder;

		PlayState.storyWeek = songs[curSelected].week;

		loadBaseDifficultiesForSelection();

		// Heavy difficulty detection runs after the selection settles.

		if (Difficulty.list == null || Difficulty.list.length == 0)
		{
			Difficulty.list = ['Normal'];
		}

		var savedDiff:String = songs[curSelected].lastDifficulty;

		var lastDiff:Int = Difficulty.list.indexOf(lastDifficultyName);

		if (savedDiff != null && Difficulty.list.contains(savedDiff))
			curDifficulty = Math.round(Math.max(0, Difficulty.list.indexOf(savedDiff)));
		else if (lastDiff > -1)
			curDifficulty = lastDiff;
		else if (Difficulty.list.contains(Difficulty.getDefault()))
			curDifficulty = Math.round(Math.max(0, Difficulty.list.indexOf(Difficulty.getDefault())));
		else
			curDifficulty = 0;

		changeDiff();
		_updateSongLastDifficulty();
		queueSelectedSongDataLoad(0);
		showSongInfoCard();
	}

	function loadBaseDifficultiesForSelection():Void
	{
		if (songs == null || songs.length == 0 || curSelected < 0 || curSelected >= songs.length || songs[curSelected] == null)
		{
			Difficulty.list = ['Normal'];
			return;
		}

		var song = songs[curSelected];
		var key = '${song.folder}:${song.week}:${song.songName}:${ClientPrefs.data.difficultySource}';
		var cached = difficultyCache.get(key);
		if (cached != null)
			Difficulty.list = cached.copy();
		else
		{
			Difficulty.loadForSong(song.songName);
			if (Difficulty.list != null && Difficulty.list.length > 0)
				difficultyCache.set(key, Difficulty.list.copy());
		}
		if (Difficulty.list == null || Difficulty.list.length == 0)
			Difficulty.list = [Difficulty.getDefault()];
	}

	function queueSelectedSongDataLoad(?delay:Float = SELECTED_DATA_LOAD_DELAY):Void
	{
		selectedSongDataLoadToken++;
		songInfoCardLoadToken++;
		previewLoadToken++;

		if (selectedSongDataTimer != null)
			selectedSongDataTimer.cancel();

		if (songInfoCardLoadTimer != null)
			songInfoCardLoadTimer.cancel();

		if (previewTimer != null)
			previewTimer.cancel();

		if (previewLoadTimer != null)
			previewLoadTimer.cancel();

		#if (target.threaded && sys)
		_instLoadMutex.acquire();
		_pendingInstSound = null;
		_instLoadMutex.release();

		_songCardMutex.acquire();
		_pendingSongCardData = null;
		_songCardMutex.release();
		#end

		if (instPlaying != -1 || instSound != null || _prevInstSongName != null)
			stopInstPreview(false);

		var selectedSong:SongMetadata = (songs != null && curSelected >= 0 && curSelected < songs.length) ? songs[curSelected] : null;
		if (selectedSong != null && !songInfoCardCache.exists(getSongInfoCardCacheKey(selectedSong)))
		{
			songInfoCardLoading = true;
			setFreeplayLoadingUi(true);
		}

		var requestToken:Int = selectedSongDataLoadToken;
		var requestIndex:Int = curSelected;
		if (selectedSongDataTimer == null)
			selectedSongDataTimer = new FlxTimer();
		selectedSongDataTimer.start(delay, function(_:FlxTimer)
		{
			if (requestToken != selectedSongDataLoadToken
				|| requestIndex != curSelected
				|| songs == null
				|| requestIndex < 0
				|| requestIndex >= songs.length)
				return;

			loadStableSelectedSongData(requestIndex);
		});
	}

	function loadStableSelectedSongData(requestIndex:Int):Void
	{
		if (songs == null || requestIndex < 0 || requestIndex >= songs.length || songs[requestIndex] == null)
			return;

		loadBaseDifficultiesForSelection();

		if (Difficulty.list == null || Difficulty.list.length == 0)
			Difficulty.list = ['Normal'];

		var savedDiff:String = songs[requestIndex].lastDifficulty;
		var savedDiffIndex:Int = (savedDiff != null && Difficulty.list.contains(savedDiff)) ? Difficulty.list.indexOf(savedDiff) : -1;
		var lastDiff:Int = Difficulty.list.indexOf(lastDifficultyName);

		if (savedDiffIndex > -1)
			curDifficulty = savedDiffIndex;
		else if (lastDiff > -1)
			curDifficulty = lastDiff;
		else if (Difficulty.list.contains(Difficulty.getDefault()))
			curDifficulty = Difficulty.list.indexOf(Difficulty.getDefault());
		else
			curDifficulty = 0;

		changeDiff();
		_updateSongLastDifficulty();
		updateCurrentBpmFromSelection();
		queueSongInfoCardLoad(0.05);

		if (previewTimer == null)
			previewTimer = new FlxTimer();
		previewTimer.start(0.5, function(_:FlxTimer)
		{
			playInstPreview();
		});
	}

	public function detectAndLoadAllDifficulties():Void
	{
		var songName:String = Paths.formatToSongPath(songs[curSelected].songName);
		var availableDiffs:Array<String> = [];

		// Check default difficulties
		for (diff in Difficulty.list)
		{
			availableDiffs.push(diff);
		}

		// Check for erect and nightmare difficulties
		var erectDiffs:Array<String> = ['Erect', 'Nightmare'];
		for (diff in erectDiffs)
		{
			if (!availableDiffs.contains(diff))
			{
				var checkPath:String = Paths.formatToSongPath(diff);
				var fullPath:String = Paths.json('$songName/$songName-$checkPath');
				if (AssetLoader.exists(fullPath, TEXT))
				{
					availableDiffs.push(diff);
				}
			}
		}

		// Update Difficulty.list with all available difficulties
		Difficulty.list = availableDiffs;
	}

	inline private function _updateSongLastDifficulty()
		songs[curSelected].lastDifficulty = Difficulty.getString(curDifficulty, false);

	function createSongInfoCard():Void
	{
		var cardW:Int = SONG_INFO_CARD_WIDTH;
		var cardH:Int = SONG_INFO_CARD_HEIGHT;
		songInfoCardShownY = Math.max(56, (FlxG.height - cardH) * 0.5);
		songInfoCardHiddenY = FlxG.height + 60;
		songInfoCardY = songInfoCardShownY;

		var cardX:Float = FlxG.width - cardW - 58;

		var albumX:Float = cardX + (cardW - SONG_INFO_ALBUM_SIZE) * 0.5;
		songInfoAlbumBg = new FlxSprite(albumX, songInfoCardY).loadGraphic(Paths.image('ui/freeplay/album-panel'));
		songInfoAlbumBg.setGraphicSize(SONG_INFO_ALBUM_SIZE, SONG_INFO_ALBUM_SIZE);
		songInfoAlbumBg.updateHitbox();
		songInfoAlbumBg.alpha = 0.94;
		add(songInfoAlbumBg);

		songInfoCardBg = new FlxSprite(cardX, songInfoCardY + SONG_INFO_ALBUM_SIZE + SONG_INFO_CARD_GAP)
			.loadGraphic(Paths.image('ui/freeplay/info-panel'));
		songInfoCardBg.setGraphicSize(cardW, SONG_INFO_DATA_HEIGHT);
		songInfoCardBg.updateHitbox();
		songInfoCardBg.alpha = 0.94;
		add(songInfoCardBg);

		songInfoCardCover = new FlxSprite(albumX + (SONG_INFO_ALBUM_SIZE - SONG_INFO_COVER_SIZE) * 0.5, songInfoCardY + 20);
		songInfoCardCover.antialiasing = ClientPrefs.data.antialiasing;
		var fallbackCover = Paths.image('albumRoll/example', null, false);
		if (!loadRoundedGraphic(songInfoCardCover, fallbackCover, SONG_INFO_COVER_SIZE, SONG_INFO_COVER_SIZE, 22, 'cover:fallback'))
			songInfoCardCover.makeGraphic(SONG_INFO_COVER_SIZE, SONG_INFO_COVER_SIZE, 0x00000000);
		songInfoCardCover.updateHitbox();
		add(songInfoCardCover);

		songInfoCardTitle = new FlxText(cardX + 20, songInfoCardY + SONG_INFO_ALBUM_SIZE + SONG_INFO_CARD_GAP + 18, cardW - 76, "", 24);
		songInfoCardTitle.setFormat(Paths.font('NotoSans-Medium.ttf'), 24, FlxColor.WHITE, LEFT);
		songInfoCardTitle.borderSize = 0;
		songInfoCardTitle.alpha = 0.95;
		add(songInfoCardTitle);

		songInfoCardStats = new FlxText(cardX + 20, songInfoCardY + SONG_INFO_ALBUM_SIZE + SONG_INFO_CARD_GAP + 58, cardW - 76, "", 15);
		songInfoCardStats.setFormat(Paths.font('NotoSans-Medium.ttf'), 15, FlxColor.WHITE, LEFT);
		songInfoCardStats.alpha = 0.9;
		add(songInfoCardStats);
		songInfoStatsIcon = new FlxText(cardX + 20, songInfoCardY + SONG_INFO_ALBUM_SIZE + SONG_INFO_CARD_GAP + 60, 20, '\uE425', 18);
		songInfoStatsIcon.setFormat(Paths.font('MaterialSymbolsRounded-Filled-Regular.ttf'), 18, FlxColor.WHITE, CENTER);
		songInfoStatsIcon.alpha = 0.8;
		add(songInfoStatsIcon);

		songInfoCardDifficulty = new FlxText(cardX + 20, songInfoCardY + SONG_INFO_ALBUM_SIZE + SONG_INFO_CARD_GAP + 128, cardW - 76, "", 13);
		songInfoCardDifficulty.setFormat(Paths.font('NotoSans-Medium.ttf'), 13, FlxColor.WHITE, LEFT);
		songInfoCardDifficulty.alpha = 0.88;
		songInfoCardDifficulty.visible = false;
		songInfoCardDifficulty.wordWrap = true;
		add(songInfoCardDifficulty);

		songInfoCardScores = new FlxText(cardX + 20, songInfoCardY + SONG_INFO_ALBUM_SIZE + SONG_INFO_CARD_GAP + 182, cardW - 76, "", 13);
		songInfoCardScores.setFormat(Paths.font('NotoSans-Medium.ttf'), 13, FlxColor.WHITE, LEFT);
		songInfoCardScores.alpha = 0.88;
		songInfoCardScores.wordWrap = true;
		add(songInfoCardScores);
		songInfoScoresIcon = new FlxText(cardX + 20, songInfoCardY + SONG_INFO_ALBUM_SIZE + SONG_INFO_CARD_GAP + 140, 20, '\uE8D2', 18);
		songInfoScoresIcon.setFormat(Paths.font('MaterialSymbolsRounded-Filled-Regular.ttf'), 18, FlxColor.WHITE, CENTER);
		songInfoScoresIcon.alpha = 0.8;
		add(songInfoScoresIcon);

		for (i in 0...FREEPLAY_LINK_PLATFORMS.length)
		{
			var icon = new FlxSprite();
			icon.antialiasing = ClientPrefs.data.antialiasing;
			icon.visible = false;
			songInfoPlatformIcons.push(icon);
			songInfoPlatformLinks.push(null);
			add(icon);
		}

		for (i in 0...6)
		{
			var icon = new FlxSprite();
			icon.antialiasing = ClientPrefs.data.antialiasing;
			icon.visible = false;
			songInfoLicenseIcons.push(icon);
			add(icon);
		}

		songInfoLicenseText = new FlxText(cardX + 20, songInfoCardY + SONG_INFO_ALBUM_SIZE + SONG_INFO_CARD_GAP + 284, cardW - 40, "", 12);
		songInfoLicenseText.setFormat(Paths.font('NotoSans-Medium.ttf'), 12, 0xFFE8EEF7, CENTER);
		songInfoLicenseText.alpha = 0.86;
		songInfoLicenseText.wordWrap = true;
		add(songInfoLicenseText);

		songInfoCardSpinner = new MaterialProgressIndicator(0, 0, ProgressType.CIRCULAR, 56);
		songInfoCardSpinner.indeterminate = true;
		songInfoCardSpinner.alpha = 0.9;
		songInfoCardSpinner.visible = songInfoCardSpinner.active = false;
		add(songInfoCardSpinner);
		songInfoAlbumSpinner = new MaterialProgressIndicator(0, 0, ProgressType.CIRCULAR, 44);
		songInfoAlbumSpinner.indeterminate = true;
		songInfoAlbumSpinner.alpha = 0.9;
		songInfoAlbumSpinner.visible = songInfoAlbumSpinner.active = false;
		add(songInfoAlbumSpinner);

		songInfoCardLoadingLabel = new FlxText(FlxG.width * 0.5 - 120, FlxG.height * 0.5 + 42, 240,
			Language.getPhrase('freeplay.song_info.loading', 'Loading...'), 14);
		songInfoCardLoadingLabel.setFormat(Paths.font('NotoSans-Medium.ttf'), 14, FlxColor.WHITE, CENTER);
		songInfoCardLoadingLabel.alpha = 0.8;
		songInfoCardLoadingLabel.visible = false;
		add(songInfoCardLoadingLabel);

		updateSongInfoCardLayout();
	}

	function hideSongInfoCard():Void
	{
		if (songInfoCardTween != null)
		{
			songInfoCardTween.cancel();
			songInfoCardTween = null;
		}

		songInfoCardTween = FlxTween.tween(this, {songInfoCardOffsetX: FlxG.width + 64}, 0.32, {
			ease: FlxEase.expoInOut,
			onComplete: function(_)
			{
				songInfoCardTween = null;
			}
		});
	}

	function tintSongInfoPanels(accent:Int, ?duration:Float = 0):Void
	{
		var tint:Int = FlxColor.interpolate(accent, FlxColor.WHITE, 0.35);
		for (panel in [songInfoAlbumBg, songInfoCardBg])
		{
			if (panel == null)
				continue;
			if (duration > 0)
			{
				FlxTween.cancelTweensOf(panel);
				FlxTween.color(panel, duration, panel.color, tint);
			}
			else
				panel.color = tint;
		}

		var titleColor:Int = OptionsMenuTheme.readableTextOn(tint);
		var metaColor:Int = OptionsMenuTheme.readableMetaTextOn(tint);
		for (text in [songInfoCardTitle, songInfoCardStats, songInfoCardDifficulty, songInfoCardScores, songInfoLicenseText])
			if (text != null)
				text.color = metaColor;
		if (songInfoCardTitle != null)
			songInfoCardTitle.color = titleColor;
		for (icon in [songInfoStatsIcon, songInfoScoresIcon])
			if (icon != null)
				icon.color = titleColor;
	}

	function showSongInfoCard():Void
	{
		if (songInfoCardTween != null)
		{
			songInfoCardTween.cancel();
			songInfoCardTween = null;
		}

		songInfoCardTween = FlxTween.tween(this, {songInfoCardOffsetX: 0}, 0.35, {
			ease: FlxEase.expoOut,
			onComplete: function(_)
			{
				songInfoCardTween = null;
			}
		});
	}

	function setFreeplayLoadingUi(active:Bool):Void
	{
		if (songInfoCardCover != null)
			songInfoCardCover.visible = !active;
		if (songInfoCardTitle != null)
			songInfoCardTitle.visible = !active;
		if (songInfoCardStats != null)
			songInfoCardStats.visible = !active;
		if (songInfoStatsIcon != null)
			songInfoStatsIcon.visible = !active;
		if (songInfoCardDifficulty != null)
			songInfoCardDifficulty.visible = false;
		if (songInfoCardScores != null)
			songInfoCardScores.visible = !active;
		if (songInfoScoresIcon != null)
			songInfoScoresIcon.visible = !active;
		for (icon in songInfoPlatformIcons)
			if (icon != null)
				icon.visible = !active && icon.exists;
		for (icon in songInfoLicenseIcons)
			if (icon != null)
				icon.visible = !active && icon.exists;
		if (songInfoLicenseText != null)
			songInfoLicenseText.visible = !active;
		if (songInfoCardSpinner != null)
			songInfoCardSpinner.visible = songInfoCardSpinner.active = active;
		if (songInfoAlbumSpinner != null)
			songInfoAlbumSpinner.visible = songInfoAlbumSpinner.active = active;
		if (songInfoCardLoadingLabel != null)
			songInfoCardLoadingLabel.visible = active;
	}

	inline function getSongInfoCardCacheKey(song:SongMetadata):String
	{
		return song == null ? '' : getSongInfoCardCacheKeyByName(song.songName, song.folder);
	}

	inline function getSongInfoCardCacheKeyByName(songName:String, folder:String):String
	{
		return (folder == null ? '' : folder) + ':' + Paths.formatToSongPath(songName == null ? '' : songName);
	}

	function queueSongInfoCardLoad(?delay:Float = 0.25):Void
	{
		if (songs == null || songs.length == 0 || curSelected < 0 || curSelected >= songs.length)
			return;

		songInfoCardLoadToken++;
		var requestToken:Int = songInfoCardLoadToken;
		var requestIndex:Int = curSelected;

		if (songInfoCardLoadTimer != null)
			songInfoCardLoadTimer.cancel();

		var song:SongMetadata = songs[requestIndex];
		var cacheKey:String = getSongInfoCardCacheKey(song);
		if (songInfoCardCache.exists(cacheKey))
		{
			applySongInfoCardData(songInfoCardCache.get(cacheKey));
			return;
		}

		songInfoCardLoading = true;
		setFreeplayLoadingUi(true);

		if (songInfoCardLoadTimer == null)
			songInfoCardLoadTimer = new FlxTimer();
		songInfoCardLoadTimer.start(delay, function(_:FlxTimer)
		{
			if (requestToken != songInfoCardLoadToken || requestIndex != curSelected)
				return;

			var diffNames:Array<String> = getSongDifficultyNames(song);
			var bpmSnapshot:Float = currentBPM;
			var diffIndexSnapshot:Int = curDifficulty;

			#if (target.threaded && sys)
			_songCardMutex.acquire();
			_pendingSongCardData = null;
			_songCardMutex.release();

			ThreadUtil.execAsync(function()
			{
				if (requestToken != songInfoCardLoadToken) return;
				try
				{
					var cardData:FreeplaySongCardData = buildSongInfoCardData(song, diffNames, bpmSnapshot, diffIndexSnapshot);
					_songCardMutex.acquire();
					if (requestToken == songInfoCardLoadToken)
					{
						_pendingSongCardData = cardData;
						_pendingSongCardToken = requestToken;
						_pendingSongCardIndex = requestIndex;
					}
					_songCardMutex.release();
				}
				catch (e:Dynamic)
				{
					trace('[FreePlay] Song card load failed: $e');
					_songCardMutex.acquire();
					if (requestToken == songInfoCardLoadToken)
					{
						_pendingSongCardData = {
							songName: song.songName,
							folder: song.folder,
							coverKey: 'albumRoll/${Paths.formatToSongPath(song.songName)}',
							cardKey: 'albumRoll/cards/${Paths.formatToSongPath(song.songName)}',
							cardMode: 'background',
							author: null,
							links: null,
							licenses: ['no-licenses'],
							licenseText: null,
							bpm: bpmSnapshot > 0 ? bpmSnapshot : 102,
							durationMs: 0,
							noteCount: 0,
							difficultyNames: diffNames != null ? diffNames.copy() : []
						};
						_pendingSongCardToken = requestToken;
						_pendingSongCardIndex = requestIndex;
					}
					_songCardMutex.release();
				}
			});
			#else
			applySongInfoCardData(buildSongInfoCardData(song, diffNames, bpmSnapshot, diffIndexSnapshot));
			#end
		});
	}

	function applySongInfoCardData(data:FreeplaySongCardData):Void
	{
		if (data == null)
			return;

		songInfoCardData = data;
		var cacheKey:String = getSongInfoCardCacheKeyByName(data.songName, data.folder);
		if (!songInfoCardCache.exists(cacheKey))
		{
			songInfoCardCacheOrder.push(cacheKey);
			while (songInfoCardCacheOrder.length > SONG_INFO_CARD_CACHE_LIMIT)
				songInfoCardCache.remove(songInfoCardCacheOrder.shift());
		}
		songInfoCardCache.set(cacheKey, data);
		songInfoCardLoading = false;
		setFreeplayLoadingUi(false);

		if (songInfoCardTitle != null)
			songInfoCardTitle.text = data.songName;

		if (songInfoCardStats != null)
			songInfoCardStats.text = formatSongInfoStats(data);

		if (songInfoCardDifficulty != null)
			songInfoCardDifficulty.text = '';

		if (songInfoCardScores != null)
		{
			var diffList:Array<String> = data.difficultyNames != null ? data.difficultyNames.copy() : [];
			if (diffList.length == 0)
				diffList.push('Normal');

			var scoreLines:Array<String> = [];
			for (i in 0...diffList.length)
			{
				var diffName:String = diffList[i];
				var score:Int = Highscore.getScore(data.songName, i);
				var accuracy:Float = Highscore.getRating(data.songName, i);
				scoreLines.push('${diffName}: ${score} (${AccuracyTools.format(accuracy)})');
			}
			songInfoCardScores.text = Language.getPhrase('freeplay.song_info.scores', 'Diff and Scores:\n{1}', [scoreLines.join('\n')]);
		}

		var coverGraphic:FlxGraphic = getOptionalImageInFolder(data.coverKey, data.folder, false);
		if (coverGraphic == null)
			coverGraphic = Paths.image('albumRoll/example', null, false);
		if (songInfoCardCover != null)
		{
			if (!loadRoundedGraphic(songInfoCardCover, coverGraphic, SONG_INFO_COVER_SIZE, SONG_INFO_COVER_SIZE, 22, 'cover:${data.coverKey}'))
				songInfoCardCover.makeGraphic(SONG_INFO_COVER_SIZE, SONG_INFO_COVER_SIZE, 0x00000000);
			songInfoCardCover.updateHitbox();
		}

		updateSongInfoPlatformIcons(data.links);
		updateSongInfoLicenses(data.licenses, data.licenseText);

		if (!inDifficultySelect)
			showSongInfoCard();
	}

	function formatSongInfoStats(data:FreeplaySongCardData):String
	{
		var statsLines:Array<String> = [
			Language.getPhrase('freeplay.song_info.time',
				Language.getPhrase('new_freeplay_song_time', 'Time: {1}', [formatDuration(data.durationMs)]), [formatDuration(data.durationMs)]),
			Language.getPhrase('freeplay.song_info.bpm', 'BPM: {1}', [formatFloat(data.bpm)])
		];
		if (data.author != null && data.author.length > 0)
			statsLines.push(Language.getPhrase('freeplay.song_info.author', 'By: {1}', [data.author]));
		return statsLines.join('\n');
	}

	function getOptionalImage(key:String, ?allowGPU:Bool = true):FlxGraphic
	{
		if (key == null || key.length == 0)
			return null;

		var imagePath:String = Paths.getPath('images/$key.png', IMAGE, null, true);
		if (!AssetLoader.exists(imagePath, IMAGE))
			return null;

		return Paths.image(key, null, allowGPU);
	}

	function getOptionalSongImage(key:String, song:SongMetadata, ?allowGPU:Bool = true):FlxGraphic
	{
		return getOptionalImageInFolder(key, song != null ? song.folder : null, allowGPU);
	}

	function getOptionalImageInFolder(key:String, folder:String, ?allowGPU:Bool = true):FlxGraphic
	{
		if (key == null || key.length == 0)
			return null;

		var previousModDirectory:String = Mods.currentModDirectory;
		if (folder != null)
			Mods.currentModDirectory = folder;

		var graphic:FlxGraphic = getOptionalImage(key, allowGPU);
		Mods.currentModDirectory = previousModDirectory;
		return graphic;
	}

	function getLicenseImage(id:String):FlxGraphic
	{
		if (id == null || id.length == 0)
			return null;

		var graphic:FlxGraphic = getOptionalImage('albumRoll/licenses/$id');
		if (graphic == null)
			graphic = getOptionalImage('albumRoll/licences/$id');
		return graphic;
	}

	function updateSongInfoLicenses(licenses:Array<String>, ?licenseText:String):Void
	{
		var list:Array<String> = licenses != null && licenses.length > 0 ? licenses.copy() : ['no-licenses'];
		if (list.length == 0)
			list.push('no-licenses');

		for (i in 0...songInfoLicenseIcons.length)
		{
			var icon = songInfoLicenseIcons[i];
			if (icon == null)
				continue;

			icon.exists = false;
			icon.visible = false;
			if (i >= list.length)
				continue;

			var id:String = list[i];
			var graphic:FlxGraphic = getLicenseImage(id);
			if (graphic == null)
				continue;

			icon.loadGraphic(graphic);
			icon.setGraphicSize(SONG_INFO_LICENSE_ICON_SIZE, SONG_INFO_LICENSE_ICON_SIZE);
			icon.updateHitbox();
			icon.alpha = 0.88;
			icon.exists = true;
			icon.visible = !songInfoCardLoading;
		}

		if (songInfoLicenseText != null)
		{
			songInfoLicenseText.text = licenseText != null
				&& licenseText.length > 0 ? licenseText : list.map(formatLicenseLabel).join('  +  ');
			songInfoLicenseText.visible = !songInfoCardLoading;
		}

		updateSongInfoCardLayout();
	}

	function formatLicenseLabel(id:String):String
	{
		var fallback:String = switch (id)
		{
			case 'no-licenses': 'No License';
			case 'creative-commons': 'Creative Commons';
			case 'cc-by': 'CC BY';
			case 'cc-by-sa': 'CC BY-SA';
			case 'cc-by-nd': 'CC BY-ND';
			case 'cc-by-nc': 'CC BY-NC';
			case 'cc-by-nc-sa': 'CC BY-NC-SA';
			case 'cc-by-nc-nd': 'CC BY-NC-ND';
			case 'public-domain': 'Public Domain';
			case 'royalty-free': 'Royalty Free';
			case 'copyright': 'Copyright';
			case 'permission-required': 'Permission Required';
			case 'comercial-use': 'Commercial Use';
			case 'no-comercial': 'Non-Commercial';
			case 'no-derivatives': 'No Derivatives';
			case 'share-alike': 'Share Alike';
			case 'atribution-required': 'Attribution Required';
			case 'redistribution-allow': 'Redistribution Allowed';
			case 'modify-allow': 'Modification Allowed';
			case 'streaming-allow': 'Streaming Allowed';
			case 'public-access': 'Public Access';
			case 'public-execution': 'Public Performance';
			case 'sync': 'Sync';
			default: id.split('-').map((part) -> part.length > 0 ? part.charAt(0).toUpperCase() + part.substr(1) : part).join(' ');
		};
		return Language.getPhrase('freeplay.licenses.$id', fallback);
	}

	function loadRoundedGraphic(target:FlxSprite, graphic:FlxGraphic, width:Int, height:Int, radius:Float, cacheTag:String):Bool
	{
		if (target == null || graphic == null || graphic.bitmap == null || graphic.bitmap.width <= 0 || graphic.bitmap.height <= 0 || width <= 0 || height <= 0)
			return false;

		var rounded:FlxGraphic = getRoundedImage(graphic, width, height, radius, cacheTag);
		if (rounded == null || rounded.bitmap == null)
			return false;

		try
		{
			target.loadGraphic(rounded);
			return true;
		}
		catch (e:Dynamic)
		{
			trace('[FreePlay] Failed to load rounded graphic "$cacheTag": $e');
		}

		try
		{
			target.loadGraphic(rounded.bitmap);
			return true;
		}
		catch (e:Dynamic)
		{
			trace('[FreePlay] Failed to load rounded bitmap fallback "$cacheTag": $e');
		}

		return false;
	}

	function getRoundedImage(graphic:FlxGraphic, width:Int, height:Int, radius:Float, cacheTag:String):FlxGraphic
	{
		if (graphic == null || graphic.bitmap == null || graphic.bitmap.width <= 0 || graphic.bitmap.height <= 0 || width <= 0 || height <= 0)
			return null;

		var sourceKey:String = graphic.key != null ? graphic.key : Std.string(graphic);
		var cacheKey:String = 'freeplayRounded:${cacheTag}:${width}x${height}:${radius}:${sourceKey}';
		if (roundedImageCache.exists(cacheKey))
		{
			var cached:FlxGraphic = roundedImageCache.get(cacheKey);
			if (cached != null && cached.bitmap != null && cached.bitmap.width > 0 && cached.bitmap.height > 0)
				return cached;
			roundedImageCache.remove(cacheKey);
		}

		var source:BitmapData = graphic.bitmap;
		var output:BitmapData = new BitmapData(width, height, true, 0x00000000);
		var scale:Float = Math.max(width / source.width, height / source.height);
		var matrix:Matrix = new Matrix();
		matrix.scale(scale, scale);
		matrix.translate((width - source.width * scale) * 0.5, (height - source.height * scale) * 0.5);
		try
		{
			output.draw(source, matrix, null, null, null, true);
		}
		catch (e:Dynamic)
		{
			trace('[FreePlay] Failed to draw rounded image "$cacheTag": $e');
			output.dispose();
			return null;
		}

		var feather:Float = 1.25;
		var maxX:Float = width - 1;
		var maxY:Float = height - 1;
		var r:Float = Math.max(0, Math.min(radius, Math.min(width, height) * 0.5));
		for (py in 0...height)
		{
			for (px in 0...width)
			{
				var cx:Float = px < r ? r : (px > maxX - r ? maxX - r : px);
				var cy:Float = py < r ? r : (py > maxY - r ? maxY - r : py);
				var dx:Float = px - cx;
				var dy:Float = py - cy;
				var distance:Float = Math.sqrt(dx * dx + dy * dy);
				if (distance >= r)
				{
					output.setPixel32(px, py, 0x00000000);
				}
				else if (distance > r - feather)
				{
					var pixel:Int = output.getPixel32(px, py);
					var alpha:Int = (pixel >>> 24) & 0xFF;
					var edgeAlpha:Float = (r - distance) / feather;
					output.setPixel32(px, py, (Std.int(alpha * edgeAlpha) << 24) | (pixel & 0x00FFFFFF));
				}
			}
		}

		var roundedGraphic:FlxGraphic = FlxGraphic.fromBitmapData(output, false, cacheKey);
		roundedGraphic.persist = true;
		roundedImageCache.set(cacheKey, roundedGraphic);
		return roundedGraphic;
	}

	function updateSongInfoPlatformIcons(links:Dynamic):Void
	{
		for (i in 0...songInfoPlatformIcons.length)
		{
			var icon = songInfoPlatformIcons[i];
			if (icon == null)
				continue;

			if (i < songInfoPlatformLinks.length)
				songInfoPlatformLinks[i] = null;
			icon.exists = false;
			icon.visible = false;
			if (i >= FREEPLAY_LINK_PLATFORMS.length || links == null)
				continue;

			var platform:String = FREEPLAY_LINK_PLATFORMS[i];
			var link:String = stringOrNull(getLinkValue(links, platform));
			if (link == null)
				continue;

			var graphic:FlxGraphic = getOptionalImage('albumRoll/platformIcons/${platform}');
			if (graphic == null)
				continue;

			icon.loadGraphic(graphic);
			icon.setGraphicSize(SONG_INFO_SOCIAL_ICON_SIZE, SONG_INFO_SOCIAL_ICON_SIZE);
			icon.updateHitbox();
			icon.alpha = 0.88;
			icon.exists = true;
			icon.visible = !songInfoCardLoading;
			if (i < songInfoPlatformLinks.length)
				songInfoPlatformLinks[i] = link;
		}

		updateSongInfoCardLayout();
	}

	function handleSongInfoLinkMouse():Bool
	{
		if (songInfoCardLoading || songInfoPlatformIcons == null || songInfoPlatformLinks == null)
			return false;

		var clicked:Bool = FlxG.mouse.justReleased;
		var hovered:Bool = false;
		for (i in 0...songInfoPlatformIcons.length)
		{
			var icon = songInfoPlatformIcons[i];
			if (icon == null || !icon.exists || !icon.visible)
				continue;

			var link:String = i < songInfoPlatformLinks.length ? songInfoPlatformLinks[i] : null;
			if (link == null || link.length == 0)
				continue;

			if (FlxG.mouse.overlaps(icon))
			{
				hovered = true;
				icon.alpha = 1.0;
				if (clicked)
				{
					FlxG.sound.play(Paths.sound('scrollMenu'), 0.2);
					FlxG.openURL(normalizeExternalLink(link));
					return true;
				}
			}
			else
			{
				icon.alpha = 0.88;
			}
		}

		if (hovered)
			FlxG.mouse.visible = true;
		return false;
	}

	function normalizeExternalLink(link:String):String
	{
		var trimmed:String = StringTools.trim(link);
		if (trimmed.length == 0)
			return trimmed;
		var lower:String = trimmed.toLowerCase();
		if (lower.startsWith('http://') || lower.startsWith('https://') || lower.startsWith('mailto:') || lower.indexOf('://') > 0)
			return trimmed;
		return 'https://$trimmed';
	}

	function getLinkValue(links:Dynamic, platform:String):Dynamic
	{
		var aliases:Array<String> = switch (platform)
		{
			case 'youtube': ['youtube', 'yt'];
			case 'youtube-music': ['youtubeMusic', 'youtube-music', 'ytMusic', 'yt-music'];
			case 'instagram': ['instagram', 'ig'];
			case 'x': ['x', 'twitter'];
			case 'newgrounds': ['newgrounds', 'ng'];
			case 'facebook': ['facebook', 'fb'];
			default: [platform];
		}

		for (alias in aliases)
		{
			if (Reflect.hasField(links, alias))
				return Reflect.field(links, alias);
		}
		return null;
	}

	function layoutSongInfoPlatformIcons(x:Float, y:Float, height:Float):Void
	{
		var count:Int = 0;
		for (icon in songInfoPlatformIcons)
			if (icon != null && icon.exists)
				count++;

		if (count == 0)
			return;

		var gap:Float = 10;
		var iconSize:Float = SONG_INFO_SOCIAL_ICON_SIZE;
		var totalHeight:Float = count * iconSize + (count - 1) * gap;
		var startY:Float = y + Math.max(0, (height - totalHeight) * 0.5);
		var i:Int = 0;
		for (icon in songInfoPlatformIcons)
		{
			if (icon == null || !icon.exists) continue;
			icon.x = x;
			icon.y = startY + i++ * (iconSize + gap);
		}
	}

	function layoutSongInfoLicenseIcons(cardX:Float, dataY:Float, cardW:Float, dataH:Float):Void
	{
		var count:Int = 0;
		for (icon in songInfoLicenseIcons)
			if (icon != null && icon.exists)
				count++;

		var iconY:Float = dataY + dataH - SONG_INFO_LICENSE_ICON_SIZE - 26;
		var labelY:Float = iconY + SONG_INFO_LICENSE_ICON_SIZE + 4;
		if (songInfoLicenseText != null)
		{
			songInfoLicenseText.x = cardX + 24;
			songInfoLicenseText.y = labelY;
			songInfoLicenseText.fieldWidth = cardW - 48;
		}

		if (count == 0)
			return;

		var gap:Float = 6;
		var iconSize:Float = SONG_INFO_LICENSE_ICON_SIZE;
		var totalWidth:Float = count * iconSize + (count - 1) * gap;
		var startX:Float = cardX + (cardW - totalWidth) * 0.5;
		var i:Int = 0;
		for (icon in songInfoLicenseIcons)
		{
			if (icon == null || !icon.exists) continue;
			icon.x = startX + i++ * (iconSize + gap);
			icon.y = iconY;
		}
	}

	function updateSongInfoCardLayout():Void
	{
		if (songInfoCardBg == null)
			return;

		var cardW:Int = SONG_INFO_CARD_WIDTH;
		var cardH:Int = SONG_INFO_CARD_HEIGHT;
		var albumSize:Int = SONG_INFO_ALBUM_SIZE;
		var coverSize:Int = SONG_INFO_COVER_SIZE;
		var gap:Int = SONG_INFO_CARD_GAP;
		var dataH:Int = SONG_INFO_DATA_HEIGHT;
		var dataY:Float = songInfoCardY + albumSize + gap;
		var cardX:Float = FlxG.width - cardW - 58 + songInfoCardOffsetX;
		var albumX:Float = cardX + (cardW - albumSize) * 0.5;
		var baseY:Float = songInfoCardY;
		var padX:Float = 20;
		var iconColumnW:Float = 44;
		var textW:Float = cardW - (padX * 2) - iconColumnW;

		if (songInfoAlbumBg != null)
		{
			songInfoAlbumBg.x = albumX;
			songInfoAlbumBg.y = baseY;
			songInfoAlbumBg.alpha = 0.94;
		}

		songInfoCardBg.x = cardX;
		songInfoCardBg.y = dataY;
		songInfoCardBg.alpha = 0.94;

		songInfoCardCover.x = albumX + (albumSize - coverSize) * 0.5;
		songInfoCardCover.y = baseY + (albumSize - coverSize) * 0.5;
		songInfoCardTitle.x = cardX + padX;
		songInfoCardTitle.y = dataY + 18;
		songInfoCardTitle.fieldWidth = textW;
		songInfoCardStats.x = cardX + padX + 28;
		songInfoCardStats.y = dataY + 62;
		songInfoCardStats.fieldWidth = textW - 28;
		if (songInfoStatsIcon != null)
		{
			songInfoStatsIcon.x = cardX + padX;
			songInfoStatsIcon.y = dataY + 62;
		}
		songInfoCardDifficulty.x = cardX + padX;
		songInfoCardDifficulty.y = dataY + 132;
		songInfoCardDifficulty.fieldWidth = textW;
		songInfoCardDifficulty.visible = false;
		songInfoCardScores.x = cardX + padX + 28;
		songInfoCardScores.y = dataY + 138;
		songInfoCardScores.fieldWidth = textW - 28;
		if (songInfoScoresIcon != null)
		{
			songInfoScoresIcon.x = cardX + padX;
			songInfoScoresIcon.y = dataY + 138;
		}
		layoutSongInfoPlatformIcons(cardX + cardW - padX - SONG_INFO_SOCIAL_ICON_SIZE, dataY + 22, dataH - 44);
		layoutSongInfoLicenseIcons(cardX, dataY, cardW, dataH);
		if (songInfoCardSpinner != null)
		{
			if (songInfoCardLoading)
			{
				songInfoCardSpinner.x = cardX + (cardW - songInfoCardSpinner.barWidth) * 0.5;
				songInfoCardSpinner.y = dataY + 158;
			}
			else
			{
				songInfoCardSpinner.x = cardX + 170;
				songInfoCardSpinner.y = baseY + 86;
			}
		}
		if (songInfoCardLoadingLabel != null)
		{
			if (songInfoCardLoading)
			{
				songInfoCardLoadingLabel.x = cardX + (cardW * 0.5) - 120;
				songInfoCardLoadingLabel.y = dataY + 218;
			}
			else
			{
				songInfoCardLoadingLabel.x = cardX + 126;
				songInfoCardLoadingLabel.y = baseY + 146;
			}
		}
		if (songInfoAlbumSpinner != null)
		{
			songInfoAlbumSpinner.x = albumX + (albumSize - songInfoAlbumSpinner.barWidth) * 0.5;
			songInfoAlbumSpinner.y = baseY + (albumSize - songInfoAlbumSpinner.barWidth) * 0.5;
		}
	}

	function getSongDifficultyNames(song:SongMetadata):Array<String>
	{
		if (song == null)
			return [];

		if (Difficulty.list != null && Difficulty.list.length > 0)
			return Difficulty.list.copy();

		return [Difficulty.getDefault()];
	}

	function buildSongInfoCardData(song:SongMetadata, diffNames:Array<String>, capturedBpm:Float, diffIndex:Int):FreeplaySongCardData
	{
		var longestDuration:Float = 0;
		var songKey:String = Paths.formatToSongPath(song.songName);

		var meta:FreeplaySongMeta = loadSongMeta(song);
		var metaDurationMs:Float = meta != null
			&& meta.durationSeconds != null
			&& meta.durationSeconds > 0 ? meta.durationSeconds * 1000 : 0;
		if (metaDurationMs > 0)
			longestDuration = metaDurationMs;

		if (capturedBpm <= 0 && diffNames != null && diffNames.length > 0)
		{
			diffIndex = Std.int(FlxMath.bound(diffIndex, 0, diffNames.length - 1));
			capturedBpm = readChartHeaderBpm(resolveSongChartPath(song, diffIndex, diffNames[diffIndex]));
		}

		return {
			songName: song.songName,
			folder: song.folder,
			coverKey: meta != null && meta.coverKey != null ? meta.coverKey : 'albumRoll/$songKey',
			cardKey: meta != null && meta.cardKey != null ? meta.cardKey : 'albumRoll/cards/$songKey',
			cardMode: meta != null && meta.cardMode != null ? meta.cardMode : 'background',
			author: meta != null ? meta.author : null,
			links: meta != null ? meta.links : null,
			licenses: meta != null && meta.licenses != null && meta.licenses.length > 0 ? meta.licenses.copy() : ['no-licenses'],
			licenseText: meta != null ? meta.licenseText : null,
			bpm: capturedBpm > 0 ? capturedBpm : 102,
			durationMs: longestDuration,
			noteCount: 0,
			difficultyNames: diffNames != null ? diffNames.copy() : []
		};
	}

	function loadSongMeta(song:SongMetadata):FreeplaySongMeta
	{
		if (song == null)
			return null;

		var songKey:String = Paths.formatToSongPath(song.songName);
		var cacheKey:String = '${song.folder == null ? "" : song.folder}:$songKey';
		if (songMetaCache.exists(cacheKey))
			return songMetaCache.get(cacheKey);

		var rawMeta:String = cleanJsonText(loadSongMetaText(song, songKey));
		if (rawMeta == null || rawMeta.length == 0)
			return null;

		try
		{
			var parsed:Dynamic = Json.parse(rawMeta);
			var coverValue:Dynamic = firstMetaValue(parsed, ['cover', 'coverAlbum', 'albumId', 'coverImage', 'albumCover']);
			var cardValue:Dynamic = firstMetaValue(parsed, ['card', 'cardImage', 'cardKey', 'infoCard']);
			var authorValue:Dynamic = firstMetaValue(parsed, ['songAuthor', 'songAutor', 'author', 'artist', 'composer', 'musicArtist']);
			var cardModeValue:Dynamic = firstMetaValue(parsed, ['cardMode']);
			var linksValue:Dynamic = firstMetaValue(parsed, ['links', 'artistLinks', 'platformLinks', 'socials']);
			var durationValue:Dynamic = firstMetaValue(parsed, ['freeplaySongLength', 'songLength', 'length', 'duration', 'durationSeconds']);
			var licensesValue:Dynamic = firstMetaValue(parsed, ['licenses', 'licences', 'musicLicenses', 'musicLicences', 'license', 'licence']);
			var licenseTextValue:Dynamic = firstMetaValue(parsed, ['licenseText', 'licenceText', 'musicLicenseText', 'musicLicenceText']);
			var previewStartValue:Dynamic = firstMetaValue(parsed, ['freeplayPrevStart', 'previewStart', 'songPreviewStart']);
			var previewEndValue:Dynamic = firstMetaValue(parsed, ['freeplayPrevEnd', 'previewEnd', 'songPreviewEnd']);

			var meta:FreeplaySongMeta = {
				coverKey: normalizeAlbumRollKey(coverValue, 'albumRoll/$songKey'),
				cardKey: normalizeAlbumRollKey(cardValue, 'albumRoll/cards/$songKey', 'cards'),
				cardMode: stringOrNull(cardModeValue),
				author: stringOrNull(authorValue),
				links: linksValue,
				durationSeconds: positiveFloatOrNull(durationValue),
				licenses: normalizeLicenseList(licensesValue),
				licenseText: stringOrNull(licenseTextValue),
				previewStartSeconds: nonNegativeFloatOrNull(previewStartValue),
				previewEndSeconds: nonNegativeFloatOrNull(previewEndValue)
			};
			songMetaCache.set(cacheKey, meta);
			return meta;
		}
		catch (e:Dynamic)
		{
			trace('[FreePlay] Invalid song_meta.json for ${song.songName}: $e');
		}

		return null;
	}

	function loadSongMetaText(song:SongMetadata, songKey:String):String
	{
		#if MODS_ALLOWED
		if (song != null && song.folder != null && song.folder.length > 0)
		{
			var modMetaPath:String = Mods.resolveModPath(song.folder, 'data/$songKey/song_meta.json');
			if (modMetaPath != null && FileSystem.exists(modMetaPath))
				return File.getContent(modMetaPath);
		}
		#end

		return AssetLoader.loadText(Paths.json('$songKey/song_meta'));
	}

	function firstMetaValue(meta:Dynamic, names:Array<String>):Dynamic
	{
		if (meta == null || names == null)
			return null;

		for (name in names)
		{
			if (Reflect.hasField(meta, name))
				return Reflect.field(meta, name);
		}
		return null;
	}

	function cleanJsonText(raw:String):String
	{
		if (raw == null)
			return null;
		var text:String = StringTools.trim(raw);
		if (text.length > 0 && text.charCodeAt(0) == 0xFEFF)
			text = text.substr(1);
		return text;
	}

	function stringOrNull(value:Dynamic):String
	{
		if (value == null)
			return null;
		var text:String = Std.string(value).trim();
		return text.length > 0 ? text : null;
	}

	function positiveFloatOrNull(value:Dynamic):Null<Float>
	{
		if (value == null)
			return null;
		var parsed:Float = Std.parseFloat(Std.string(value));
		return !Math.isNaN(parsed) && parsed > 0 ? parsed : null;
	}

	function nonNegativeFloatOrNull(value:Dynamic):Null<Float>
	{
		if (value == null)
			return null;
		var parsed:Float = Std.parseFloat(Std.string(value));
		return !Math.isNaN(parsed) && parsed >= 0 ? parsed : null;
	}

	function normalizeLicenseList(value:Dynamic):Array<String>
	{
		var licenses:Array<String> = [];
		if (value != null)
		{
			if (Std.isOfType(value, Array))
			{
				for (item in (value : Array<Dynamic>))
					addNormalizedLicense(licenses, item);
			}
			else
			{
				var raw:String = Std.string(value);
				for (part in raw.split(','))
					addNormalizedLicense(licenses, part);
			}
		}

		if (licenses.length == 0)
			licenses.push('no-licenses');
		return licenses;
	}

	function addNormalizedLicense(licenses:Array<String>, value:Dynamic):Void
	{
		var text:String = stringOrNull(value);
		if (text == null)
			return;

		text = Paths.formatToSongPath(text);
		text = StringTools.replace(text, '_', '-');
		if (text == 'cc')
			text = 'creative-commons';
		if (!licenses.contains(text))
			licenses.push(text);
	}

	function normalizeAlbumRollKey(value:Dynamic, defaultKey:String, ?subFolder:String):String
	{
		var text:String = stringOrNull(value);
		if (text == null)
			return defaultKey;

		text = StringTools.replace(text, '\\', '/');
		if (text.endsWith('.png'))
			text = text.substr(0, text.length - 4);
		if (text.startsWith('images/'))
			text = text.substr('images/'.length);
		if (text.startsWith('albumRoll/'))
			return text;
		if (text.indexOf('/') >= 0)
			return text;
		return subFolder != null && subFolder.length > 0 ? 'albumRoll/$subFolder/$text' : 'albumRoll/$text';
	}

	function resolveSongChartPath(song:SongMetadata, diffIndex:Int, diffName:String):String
	{
		if (song == null)
			return null;

		var songKey:String = Paths.formatToSongPath(song.songName);
		var diffKey:String = Paths.formatToSongPath(diffName);
		var chartPath:String = Paths.json('$songKey/${songKey}-$diffKey');
		if (AssetLoader.exists(chartPath, TEXT))
			return chartPath;

		if (diffKey == Paths.formatToSongPath(Difficulty.getDefault()))
		{
			var normalFallback:String = Paths.json('$songKey/$songKey');
			if (AssetLoader.exists(normalFallback, TEXT))
				return normalFallback;
		}

		return chartPath;
	}

	function readChartHeaderBpm(chartPath:String):Float
	{
		if (chartPath == null || chartPath.length == 0)
			return 0;
		var header:String = null;
		try
		{
			#if sys
			if (FileSystem.exists(chartPath) && !FileSystem.isDirectory(chartPath))
			{
				var input = File.read(chartPath, false);
				var count:Int = Std.int(Math.min(65536, FileSystem.stat(chartPath).size));
				header = input.readString(count);
				input.close();
			}
			#end
			if (header == null)
				header = AssetLoader.loadText(chartPath);
		}
		catch (e:Dynamic)
		{
			return 0;
		}
		if (header == null)
			return 0;

		var key:Int = header.indexOf('"bpm"');
		if (key < 0)
			return 0;
		var start:Int = header.indexOf(':', key + 5) + 1;
		if (start <= 0)
			return 0;
		while (start < header.length && header.charCodeAt(start) <= 32)
			start++;
		var end:Int = start;
		while (end < header.length)
		{
			var code:Int = header.charCodeAt(end);
			if (!((code >= 48 && code <= 57) || code == 43 || code == 45 || code == 46 || code == 69 || code == 101))
				break;
			end++;
		}
		var bpm:Float = Std.parseFloat(header.substring(start, end));
		return Math.isNaN(bpm) ? 0 : bpm;
	}

	inline function formatFloat(value:Float):String
	{
		if (Math.isNaN(value) || value <= 0)
			return '0';
		var rounded:Float = CoolUtil.floorDecimal(value, 2);
		return Std.string(rounded);
	}

	inline function formatDuration(durationMs:Float):String
	{
		if (Math.isNaN(durationMs) || durationMs <= 0)
			return '???';

		var totalSeconds:Int = Std.int(durationMs / 1000);
		var minutes:Int = Std.int(totalSeconds / 60);
		var seconds:Int = totalSeconds % 60;
		return StringTools.lpad(Std.string(minutes), '0', 1) + ':' + StringTools.lpad(Std.string(seconds), '0', 2);
	}

	function applySongPreviewStart(song:SongMetadata):Void
	{
		currentPreviewStartMs = 0;
		currentPreviewEndMs = 0;
		if (song == null || FlxG.sound.music == null)
			return;

		var meta:FreeplaySongMeta = loadSongMeta(song);
		if (meta == null)
			return;

		var startSeconds:Null<Float> = meta.previewStartSeconds;
		var endSeconds:Null<Float> = meta.previewEndSeconds;
		var startMs:Float = startSeconds != null ? startSeconds * 1000 : 0;
		var endMs:Float = endSeconds != null ? endSeconds * 1000 : 0;
		if (!Math.isNaN(startMs) && FlxG.sound.music.length > 0)
		{
			currentPreviewStartMs = Math.min(startMs, Math.max(0, FlxG.sound.music.length - 100));
			currentPreviewEndMs = (!Math.isNaN(endMs) && endMs > currentPreviewStartMs) ? Math.min(endMs, FlxG.sound.music.length) : 0;
			FlxG.sound.music.time = currentPreviewStartMs;
		}
	}

	function enforceSongPreviewWindow():Void
	{
		if (instPlaying < 0 || FlxG.sound.music == null || currentPreviewEndMs <= currentPreviewStartMs)
			return;

		if (FlxG.sound.music.time >= currentPreviewEndMs)
			FlxG.sound.music.time = currentPreviewStartMs;
	}

	function playInstPreview():Void
	{
		if (songs.length == 0 || curSelected >= songs.length)
			return;

		previewLoadToken++;
		var requestToken:Int = previewLoadToken;
		var requestedIndex:Int = curSelected;
		var requestedSong:SongMetadata = songs[requestedIndex];
		var songName:String = getInstPreviewCacheKey(requestedSong);
		if (songName == null || songName.length == 0)
		{
			trace('[FreePlay] Missing inst preview path for ${requestedSong != null ? requestedSong.songName : Std.string(requestedIndex)}.');
			return;
		}

		if (previewLoadTimer != null)
			previewLoadTimer.cancel();

		if (previewLoadTimer == null)
			previewLoadTimer = new FlxTimer();
		previewLoadTimer.start(PREVIEW_LOAD_DELAY, function(_:FlxTimer)
		{
			if (requestToken != previewLoadToken || songs.length == 0 || requestedIndex != curSelected)
				return;

			_prevInstSongName = songName;

			#if (target.threaded && sys)
			// Resolve the file path on the main thread (safe, read-only) to avoid
			// touching shared Paths data from inside the worker thread.
			var filePath:String = getInstPreviewFilePath(songs[requestedIndex]);
			if (filePath == null || filePath.length == 0)
				return;
			var capturedBpm:Float = currentBPM;
			var capturedToken:Int = requestToken;
			var capturedIndex:Int = requestedIndex;
			var cachedSound = previewSoundCache.get(songName);

			// Cancel any stale pending result so update() ignores it.
			_instLoadMutex.acquire();
			_pendingInstSound = null;
			_instLoadMutex.release();
			if (cachedSound != null)
			{
				previewSoundOrder.remove(songName);
				previewSoundOrder.push(songName);
				_instLoadMutex.acquire();
				_pendingInstSound = cachedSound;
				_pendingInstToken = capturedToken;
				_pendingInstIndex = capturedIndex;
				_pendingInstBpm = capturedBpm;
				_instLoadMutex.release();
				return;
			}

			ThreadUtil.execAsync(function()
			{
				if (capturedToken != previewLoadToken) return;
				var loadedSound:openfl.media.Sound = null;
				try
				{
					// Sound.fromFile() is the slow, blocking part (disk read + OGG decode).
					// It is safe to call from a non-main thread on native C++ targets because
					// OpenAL buffer upload only happens on the first play() call.
					loadedSound = AssetLoader.loadSound(filePath);
				}
				catch (e:Dynamic)
				{
					trace('[FreePlay] Thread error loading inst "$songName": $e');
				}

				// Hand off to the main thread via mutex-protected fields.
				// update() will pick this up and call playMusic() safely.
				_instLoadMutex.acquire();
				if (capturedToken == previewLoadToken)
				{
					_pendingInstSound = loadedSound;
					_pendingInstToken = capturedToken;
					_pendingInstIndex = capturedIndex;
					_pendingInstBpm = capturedBpm;
				}
				_instLoadMutex.release();
			});
			#else
			// Fallback for single-threaded targets (web, etc.): load synchronously.
			try
			{
				freeplayMenuMusicActive = false;
				FlxG.sound.playMusic(Paths.inst(Paths.formatToSongPath(songs[requestedIndex].songName)), 0, true);
				applySongPreviewStart(songs[requestedIndex]);
				FlxG.sound.music.fadeIn(1.0, 0, 0.7);
				instSound = FlxG.sound.music;
				instPlaying = requestedIndex;

				Conductor.bpm = currentBPM;

				#if funkin.vis
				_analyzer = null;
				_analyzerLevels = null;
				_needsAnalyzerInit = true;
				#end
			}
			catch (e:Dynamic)
			{
				trace('Error loading inst for $songName: $e');
				playFreeplayMenuMusic(0.7);
			}
			#end
		});
	}

	function getInstPreviewCacheKey(song:SongMetadata):String
	{
		if (song == null)
			return null;
		return Paths.getPath(Language.getFileTranslation('${Paths.formatToSongPath(song.songName)}/Inst') + '.${Paths.SOUND_EXT}', SOUND, 'songs', true);
	}

	function getInstPreviewFilePath(song:SongMetadata):String
	{
		if (song == null)
			return null;
		return Paths.getPath(Language.getFileTranslation('${Paths.formatToSongPath(song.songName)}/Inst') + '.${Paths.SOUND_EXT}', SOUND, 'songs', true);
	}

	/**
	 * Stop instrumental preview and return to freakyMenu.
	 */
	function stopInstPreview(?restoreMenuMusic:Bool = true):Void
	{
		previewLoadToken++;
		if (previewLoadTimer != null)
			previewLoadTimer.cancel();

		instPlaying = -1;
		instSound = null;

		if (restoreMenuMusic)
		{
			// Restore freeplay menu music — playMusic creates a fresh stream so
			// the SpectralAnalyzer can re-attach to it on the next frame.
			playFreeplayMenuMusic(0, 0.5, 0.7);
		}

		#if funkin.vis
		_analyzer = null;
		_analyzerLevels = null;
		_needsAnalyzerInit = true;
		#end

		Conductor.bpm = 102;
		currentBPM = 102;
	}

	function cachePreviewSound(key:String, sound:openfl.media.Sound):Void
	{
		if (previewSoundCache.exists(key))
			return;
		@:privateAccess var buffer = sound.__buffer;
		var bytes:Int = buffer != null && buffer.data != null ? buffer.data.length : 0;
		if (bytes <= 0 || bytes > PREVIEW_CACHE_LIMIT)
			return;
		while (previewSoundOrder.length >= PREVIEW_CACHE_COUNT || previewCacheBytes + bytes > PREVIEW_CACHE_LIMIT)
		{
			var oldest = previewSoundOrder.shift();
			previewCacheBytes -= previewSoundBytes.get(oldest);
			previewSoundBytes.remove(oldest);
			previewSoundCache.remove(oldest);
		}
		previewSoundCache.set(key, sound);
		previewSoundBytes.set(key, bytes);
		previewSoundOrder.push(key);
		previewCacheBytes += bytes;
	}

	var _lastVisibles:Array<Int> = [];
	var _lastListSelection:Int = -1;
	var _lastListPosition:Float = Math.NaN;
	var _lastListOffset:Float = Math.NaN;
	var _lastListHeight:Int = -1;
	var _lastListQuery:String = null;
	var _lastListDifficulty:Bool = false;

	public function updateTexts(elapsed:Float = 0.0)
	{
		var themeSignature = OptionsMenuTheme.signature();
		if (themeSignature != lastThemeSignature)
		{
			lastThemeSignature = themeSignature;
			_cardVisualSignatures = [];
		}

		lerpSelected = FlxMath.lerp(curSelected, lerpSelected, Math.exp(-elapsed * 9.6));
		if (Math.abs(lerpSelected - curSelected) < 0.001)
			lerpSelected = curSelected;
		var query:String = StringTools.trim(songSearchQuery != null ? songSearchQuery.toLowerCase() : "");
		if (_lastListSelection == curSelected && _lastListPosition == lerpSelected && _lastListOffset == songsOffsetX
			&& _lastListHeight == FlxG.height && _lastListQuery == query && _lastListDifficulty == inDifficultySelect
			&& _cardVisualSignatures.length > 0)
		{
			updateDifficultyVisuals(elapsed);
			return;
		}
		_lastListSelection = curSelected;
		_lastListPosition = lerpSelected;
		_lastListOffset = songsOffsetX;
		_lastListHeight = FlxG.height;
		_lastListQuery = query;
		_lastListDifficulty = inDifficultySelect;
		var min:Int = Std.int(Math.max(0, Math.floor(lerpSelected + (-110 - 310) / 120)));
		var max:Int = Std.int(Math.min(songs.length, Math.ceil(lerpSelected + (FlxG.height - 310) / 120)));
		for (i in _lastVisibles)
		{
			if (i >= min && i < max && songs[i] != null && (query.length == 0 || songMatchesFilter(songs[i], query)))
				continue;
			if (i >= 0 && i < songTextArray.length && songTextArray[i] != null)
				songTextArray[i].visible = songTextArray[i].active = false;
			if (i >= 0 && i < iconArray.length && iconArray[i] != null)
				iconArray[i].visible = iconArray[i].active = false;
			if (i >= 0 && i < cardArray.length && cardArray[i] != null)
				cardArray[i].visible = false;
			if (i >= 0 && i < cardAccentArray.length && cardAccentArray[i] != null)
				cardAccentArray[i].visible = false;
			if (i >= 0 && i < modTextArray.length && modTextArray[i] != null)
				modTextArray[i].visible = false;
		}
		_lastVisibles.resize(0);

		for (i in min...max)
		{
			if (i < 0 || i >= songs.length || songs[i] == null)
				continue;
			if (query.length > 0 && !songMatchesFilter(songs[i], query))
				continue;

			ensureSongVisual(i);
			var item:FlxText = songTextArray[i];
			if (item == null)
				continue;
			item.visible = item.active = true;

			var difference:Float = item.ID - lerpSelected;
			var isSelected = (i == curSelected) && !inDifficultySelect;
			var cardScale:Float = 1;
			var rowAlpha:Float = i == curSelected ? 1 : 0.6;
			var curveOffset:Float = Math.abs(difference) * Math.abs(difference) * 60;
			var itemOffset:Float = songsOffsetX;
			if (inDifficultySelect && item.ID == curSelected)
				itemOffset = 0;
			var baseX:Float = 90 - curveOffset + itemOffset;
			var icon:HealthIcon = iconArray[i];
			if (icon == null)
				continue;

			icon.visible = icon.active = true;
			item.alpha = rowAlpha;
			icon.alpha = rowAlpha;

			var card:FlxSprite = cardArray[i];
			if (card == null)
				continue;
			card.visible = true;
			card.scale.set(cardScale, cardScale);
			card.x = baseX + 80;
			card.y = 310 + (difference * 120);
			card.alpha = rowAlpha;
			var cardColor = songs[i].color;
			var cardFillColor = OptionsMenuTheme.difficultyCardFill(cardColor, isSelected);
			if (i >= _cardVisualSignatures.length)
				_cardVisualSignatures.resize(i + 1);
			var usesCustomListCard:Bool = _cardVisualSignatures[i] != null && _cardVisualSignatures[i].startsWith('custom:');
			if (!usesCustomListCard)
			{
				var cardSignature:String = 'surface:' + cardColor + ':' + isSelected;
				if (_cardVisualSignatures[i] != cardSignature)
				{
					card.loadGraphic(Paths.image(isSelected ? 'ui/freeplay/song-card-selected' : 'ui/freeplay/song-card-normal'));
					card.setGraphicSize(470, 110);
					card.updateHitbox();
					card.color = cardFillColor;
					_cardVisualSignatures[i] = cardSignature;
				}
			}

			var accentBar:FlxSprite = cardAccentArray[i];
			if (accentBar != null)
			{
				if (Std.int(accentBar.frameWidth) != 10 || Std.int(accentBar.frameHeight) != 84)
					MD3ShapeTools.fillRoundRect(accentBar, 10, 84, 5);
				accentBar.visible = true;
				accentBar.scale.set(cardScale, cardScale);
				accentBar.x = card.x + 12 * cardScale;
				accentBar.y = card.y + (card.height - (84 * cardScale)) * 0.5;
				accentBar.color = OptionsMenuTheme.cardAccent(isSelected);
				accentBar.alpha = isSelected ? 1.0 : rowAlpha * 0.72;
			}

			var iconScale:Float = (icon.isAnimated ? icon.baseScale : 1) * 0.8 * cardScale;
			icon.scale.set(iconScale, iconScale);
			icon.x = card.x + 340;
			icon.y = card.y + (card.height - icon.height) * 0.5;
			item.x = card.x + 48 * cardScale;
			item.fieldWidth = card.width - (190 * cardScale);
			item.alignment = LEFT;
			item.color = usesCustomListCard ? FlxColor.WHITE : OptionsMenuTheme.readableTextOn(cardFillColor);

			var modText:FlxText = modTextArray[i];
			if (modText == null)
				continue;
			var textBlockHeight:Float = item.height + 2 + modText.height;
			var textStartY:Float = card.y + Math.max(8, (card.height - textBlockHeight) * 0.5);
			item.y = textStartY;
			modText.visible = true;
			modText.x = item.x;
			modText.fieldWidth = item.fieldWidth;
			modText.alignment = LEFT;
			modText.y = item.y + item.height + 2;
			modText.alpha = rowAlpha * 0.82;
			modText.color = usesCustomListCard ? 0xFFD8DEE9 : OptionsMenuTheme.readableMetaTextOn(cardFillColor);

			_lastVisibles.push(i);
		}

		updateDifficultyVisuals(elapsed);
	}

	function updateDifficultyVisuals(elapsed:Float):Void
	{
		if (inDifficultySelect || difficultySelector.enterProgress > 0)
		{
			difficultySelector.setVisible(true);
			difficultySelector.update(elapsed);
		}
		else
		{
			for (scoreText in difficultySelector.scoreTexts.members)
			{
				if (scoreText != null)
					scoreText.alpha = 0;
			}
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

		var targetPath:String = Paths.mods(folderName);
		modImportOverlay = new ModImportOverlay(path, targetPath, folderName);
		add(modImportOverlay);
	}

	function onDropFile(path:String):Void
	{
		if (modImportOverlay != null || (player != null && player.playingMusic))
			return;
		importDroppedModFolder(path);
	}
	#end

	override public function beatHit():Void
	{
		super.beatHit();
		bgZoom = 1.06;
		#if funkin.vis
		_vizBeatPulse = 1;
		if (vizBarsGroup != null)
			vizBarsGroup.visible = true;
		#end
	}

	override function destroy():Void
	{
		#if (MODS_ALLOWED && sys && !mobile)
		FlxG.stage.window.onDropFile.remove(onDropFile);
		#end

		if (songInfoCardLoadTimer != null)
		{
			songInfoCardLoadTimer.cancel();
			songInfoCardLoadTimer = null;
		}
		if (selectedSongDataTimer != null)
		{
			selectedSongDataTimer.cancel();
			selectedSongDataTimer = null;
		}
		if (previewTimer != null)
		{
			previewTimer.cancel();
			previewTimer = null;
		}
		if (previewLoadTimer != null)
		{
			previewLoadTimer.cancel();
			previewLoadTimer = null;
		}
		if (bgSwapTimer != null)
		{
			bgSwapTimer.cancel();
			bgSwapTimer = null;
		}
		if (bgFadeTweenIn != null)
		{
			bgFadeTweenIn.cancel();
			bgFadeTweenIn = null;
		}
		if (bgFadeTweenOut != null)
		{
			bgFadeTweenOut.cancel();
			bgFadeTweenOut = null;
		}
		if (songInfoCardTween != null)
		{
			songInfoCardTween.cancel();
			songInfoCardTween = null;
		}
		songInfoCardData = null;
		previewSoundCache.clear();
		previewSoundBytes.clear();
		previewSoundOrder.resize(0);
		previewCacheBytes = 0;

		if (vizBarsGroup != null)
		{
			vizBarsGroup.destroy();
			vizBarsGroup = null;
		}

		#if funkin.vis
		_analyzer = null;
		_analyzerLevels = null;
		#end

		Conductor.bpm = 102;
		FlxG.mouse.visible = false;

		super.destroy();

		FlxG.autoPause = ClientPrefs.data.autoPause;
		if (!stopMusicPlay && (FlxG.sound.music == null || !FlxG.sound.music.playing))
			playFreeplayMenuMusic(1);
	}
}

class SongMetadata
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

typedef FreeplaySongCardData =
{
	var songName:String;
	var folder:String;
	var coverKey:String;
	var cardKey:String;
	var cardMode:String;
	var author:String;
	var links:Dynamic;
	var licenses:Array<String>;
	var licenseText:String;
	var bpm:Float;
	var durationMs:Float;
	var noteCount:Int;
	var difficultyNames:Array<String>;
}

typedef FreeplaySongMeta =
{
	var ?coverKey:String;
	var ?cardKey:String;
	var ?cardMode:String;
	var ?author:String;
	var ?links:Dynamic;
	var ?durationSeconds:Float;
	var ?licenses:Array<String>;
	var ?licenseText:String;
	var ?previewStartSeconds:Float;
	var ?previewEndSeconds:Float;
}

class DifficultySelector
{
	public var items:FlxTypedGroup<FlxText>;
	public var cards:FlxTypedGroup<FlxSprite>;
	public var scoreTexts:FlxTypedGroup<FlxText>; // Textos de score/accuracy
	public var curSelected:Int = 0;
	public var lerpSelected:Float = 0;
	public var enterProgress:Float = 0;

	private var inlineAnchorX:Float = 118;
	private var inlineAnchorY:Float = 420;
	private var inlineAnchorWidth:Float = 500;
	private var inlineBottomY:Float = 640;
	private var baseXOffset:Float = 300;
	private var slideDistance:Float = 500;
	private var lastVisualSelection:Int = -1;
	private var selectionTween:FlxTween;

	public function new()
	{
		items = new FlxTypedGroup<FlxText>();
		cards = new FlxTypedGroup<FlxSprite>();
		scoreTexts = new FlxTypedGroup<FlxText>();
	}

	public function loadDifficulties():Void
	{
		items.clear();
		cards.clear();
		scoreTexts.clear();
		lastVisualSelection = -1;

		if (FreeplayStatePlus.instance != null && FreeplayStatePlus.instance.songs[FreeplayStatePlus.curSelected] != null)
		{
			Difficulty.loadForSong(FreeplayStatePlus.instance.songs[FreeplayStatePlus.curSelected].songName);
		}

		for (i in 0...Difficulty.list.length)
		{
			var diffText:FlxText = new FlxText(0, 0, 470, Difficulty.getString(i), 28);
			diffText.setFormat(Paths.font('vcr.ttf'), 28, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			diffText.borderSize = 2;
			diffText.ID = i;
			diffText.alpha = 0;
			items.add(diffText);

			var card:FlxSprite = new FlxSprite().loadGraphic(Paths.image('ui/freeplay/song-card-normal'));
			card.setGraphicSize(470, 110);
			card.updateHitbox();
			card.antialiasing = ClientPrefs.data.antialiasing;
			card.alpha = 0;
			cards.add(card);

			var scoreInfoText:FlxText = new FlxText(0, 0, 470, "", 15);
			scoreInfoText.setFormat(Paths.font('vcr.ttf'), 15, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			scoreInfoText.borderSize = 1;
			scoreInfoText.ID = i;
			scoreInfoText.alpha = 0;
			scoreTexts.add(scoreInfoText);
		}

		updateScoreTexts();
	}

	public function updateScoreTexts():Void
	{
		if (FreeplayStatePlus.instance == null)
			return;

		for (i in 0...scoreTexts.members.length)
		{
			var scoreText:FlxText = scoreTexts.members[i];
			if (scoreText == null)
				continue;

			var diffIndex:Int = scoreText.ID;
			var song:SongMetadata = FreeplayStatePlus.instance.songs[FreeplayStatePlus.curSelected];
			var songName:String = song.songName;

			#if !switch
			var score:Int = 0;
			var accuracy:Float = 0;
			score = Highscore.getScore(songName, diffIndex);
			accuracy = Highscore.getRating(songName, diffIndex);

			if (score > 0)
			{
				scoreText.text = Language.getPhrase('freeplay.score.details', 'Score: {1}\nAccuracy: {2}',
					[score, AccuracyTools.format(accuracy)]);
			}
			else
			{
				scoreText.text = Language.getPhrase('freeplay.score.none', Language.getPhrase('new_no_score', 'No score yet'));
			}
			#else
			scoreText.text = '';
			#end
		}
	}

	private function getDifficultyColor(diffName:String):Int
	{
		var lowerName = diffName.toLowerCase();

		var normalizedName = normalizeDifficultyName(lowerName);

		// Colores pastel correspondientes a cada dificultad
		if (normalizedName == 'easy')
			return 0x8FD9A8; // Verde pastel
		else if (normalizedName == 'normal')
			return 0xFFE69C; // Amarillo pastel
		else if (normalizedName == 'hard')
			return 0xFFB3BA; // Rojo pastel
		else if (normalizedName == 'erect')
			return 0xFFB5E8; // Rosa/magenta pastel
		else if (normalizedName == 'nightmare')
			return 0xC7A3FF; // Púrpura pastel
		else
		{
			var pastelColors:Array<Int> = [
				0xA78BFA, // Lavanda pastel
				0xFBB6CE, // Rosa claro pastel
				0x99E9F2, // Cyan pastel
				0xB8E994, // Verde lima pastel
				0xFFD8A8, // Naranja pastel
				0xE0BBE4, // Lila pastel
				0xBAE1FF, // Azul cielo pastel
				0xFFDAB9 // Durazno pastel
			];
			var hash = 0;
			for (i in 0...diffName.length)
				hash = hash * 31 + diffName.charCodeAt(i);
			var index = (hash < 0 ? -hash : hash) % pastelColors.length;
			return pastelColors[index];
		}
	}

	private function normalizeDifficultyName(diffName:String):String
	{
		var lower = diffName.toLowerCase();

		var easyTranslated = Language.getPhrase('difficulty_Easy', 'Easy').toLowerCase();
		var normalTranslated = Language.getPhrase('difficulty_Normal', 'Normal').toLowerCase();
		var hardTranslated = Language.getPhrase('difficulty_Hard', 'Hard').toLowerCase();
		var erectTranslated = Language.getPhrase('difficulty_Erect', 'Erect').toLowerCase();
		var nightmareTranslated = Language.getPhrase('difficulty_Nightmare', 'Nightmare').toLowerCase();

		if (lower == easyTranslated || lower == 'easy')
			return 'easy';

		if (lower == normalTranslated || lower == 'normal')
			return 'normal';

		if (lower == hardTranslated || lower == 'hard')
			return 'hard';

		if (lower == erectTranslated || lower == 'erect')
			return 'erect';

		if (lower == nightmareTranslated || lower == 'nightmare')
			return 'nightmare';

		return lower;
	}

	public function changeSelection(change:Int = 0):Void
	{
		curSelected = FlxMath.wrap(curSelected + change, 0, Difficulty.list.length - 1);

		if (selectionTween != null)
			selectionTween.cancel();

		selectionTween = FlxTween.tween(this, {lerpSelected: curSelected}, 0.25, {
			ease: FlxEase.expoOut,
			onComplete: function(twn:FlxTween)
			{
				selectionTween = null;
			}
		});
	}

	public function getInlineHeight():Float
	{
		var total:Int = cards.members.length;
		return total > 0 ? (total * 80) + ((total - 1) * 8) : 0;
	}

	public function setInlineAnchor(x:Float, y:Float, width:Float, bottomY:Float):Void
	{
		inlineAnchorX = x;
		inlineAnchorY = y;
		inlineAnchorWidth = width;
		inlineBottomY = bottomY;
	}

	public function setVisible(visible:Bool):Void
	{
		for (card in cards.members)
			if (card != null)
				card.visible = visible;
		for (item in items.members)
			if (item != null)
				item.visible = visible;
		for (scoreText in scoreTexts.members)
			if (scoreText != null)
				scoreText.visible = visible;
	}

	public function update(elapsed:Float):Void
	{
		var total:Int = cards.members.length;
		if (total == 0)
			return;

		var visualSelectionChanged:Bool = lastVisualSelection != curSelected;
		for (i in 0...items.members.length)
		{
			var item:FlxText = items.members[i];
			var card:FlxSprite = cards.members[i];
			if (item == null || card == null)
				continue;
			var difficultyColor:Int = getDifficultyColor(item.text);
			var isSelected:Bool = i == curSelected;
			var difference:Float = item.ID - lerpSelected;
			if (visualSelectionChanged)
				card.loadGraphic(Paths.image(isSelected ? 'ui/freeplay/song-card-selected' : 'ui/freeplay/song-card-normal'));
			card.color = OptionsMenuTheme.difficultyCardFill(difficultyColor, isSelected);
			var baseX:Float = (FlxG.width * 0.5) - (card.width * 0.5) + baseXOffset;
			card.x = FlxMath.lerp(baseX + slideDistance, baseX, enterProgress);
			card.y = (difference * 120) + (FlxG.height * 0.5) - 75;
			card.visible = true;

			item.x = card.x;
			item.y = card.y + 15;
			item.fieldWidth = card.width;
			item.alignment = CENTER;
			item.color = OptionsMenuTheme.difficultyTitleColor(difficultyColor, isSelected);
			item.visible = true;

			if (i < scoreTexts.members.length)
			{
				var scoreText:FlxText = scoreTexts.members[i];
				if (scoreText != null)
				{
					scoreText.color = OptionsMenuTheme.difficultyMetaColor(difficultyColor, isSelected);
					scoreText.x = card.x;
					scoreText.y = item.y + item.height + 1;
					scoreText.fieldWidth = card.width;
					scoreText.alignment = CENTER;

					scoreText.alpha = (isSelected ? 1 : 0.48) * enterProgress;
					scoreText.visible = true;
				}
			}

			item.alpha = (isSelected ? 1 : 0.56) * enterProgress;
			card.alpha = (isSelected ? 1 : 0.56) * enterProgress;
		}
		lastVisualSelection = curSelected;
	}
}

