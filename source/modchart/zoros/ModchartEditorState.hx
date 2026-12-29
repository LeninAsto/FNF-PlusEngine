package modchart.zoros;


import lime.utils.Assets;
import flixel.graphics.frames.FlxFramesCollection;
import flixel.util.FlxAxes;
import flixel.math.FlxPoint;
import flixel.tweens.FlxEase;
import haxe.Json;
import openfl.net.FileReference;
import openfl.events.Event;
import openfl.events.IOErrorEvent;
import flixel.graphics.FlxGraphic;
import flixel.addons.display.FlxBackdrop;
import flixel.tweens.FlxTween;
import flixel.text.FlxText;
import openfl.geom.Rectangle;
import openfl.display.BitmapData;
import flixel.util.FlxColor;
import flixel.math.FlxMath;
import flixel.FlxSprite;
import flixel.util.FlxSort;
#if (flixel < "5.3.0")
import flixel.system.FlxSound;
#else
import flixel.sound.FlxSound;
#end
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.FlxCamera;
import flixel.FlxG;
import backend.ui.PsychUIBox;
import backend.ui.PsychUIButton;
import backend.ui.PsychUICheckBox;
import backend.ui.PsychUIInputText;
import backend.ui.PsychUINumericStepper;
import backend.ui.PsychUIDropDownMenu;
import backend.ui.PsychUISlider;
import modchart.zoros.editor.SongCharts;
import flixel.group.FlxSpriteGroup;
import flixel.util.FlxDestroyUtil;
import flixel.addons.transition.FlxTransitionableState;


#if LEATHER
import states.PlayState;
import game.Song;
import game.Section.SwagSection;
import game.Note;

import game.Conductor;
import utilities.CoolUtil;
import game.StrumNote;
import utilities.NoteVariables;
import states.LoadingState;
import states.MusicBeatState;
import substates.MusicBeatSubstate;
#elseif (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")

import backend.Song.SwagSection;
import backend.MusicBeatSubstate;
import objects.Note;
import objects.StrumNote;
import backend.Song;
#else
import Section.SwagSection;
import Song;
import MusicBeatSubstate;
#end

import modchart.zoros.*;
import modchart.zoros.PlayfieldRenderer.StrumNoteType;
import modchart.zoros.Modifier;
import modchart.zoros.ModchartFile;
using StringTools;

class ModchartEditorEvent extends FlxSprite
{
    #if (PLUS_ZORO_PSYCH || LEATHER)
    public var data:Array<Dynamic>;
    public function new (data:Array<Dynamic>)
    {
        this.data = data;
        super(-300, 0);
        #if LEATHER 
        frames = Paths.getSparrowAtlas("ui skins/" + utilities.Options.getData("uiSkin") + "/arrows/default", 'shared');
        animation.addByPrefix('note', 'left0');
        #else
        frames = Paths.getSparrowAtlas('eventArrowModchart', 'shared');
        animation.addByPrefix('note', 'idle0');
        #end
        //makeGraphic(48, 48);
        
        
        animation.play('note');
        setGraphicSize(ModchartEditorState.gridSize, ModchartEditorState.gridSize);
        updateHitbox();
        antialiasing = true;
    }
    public function getBeatTime():Float { return data[ModchartFile.EVENT_DATA][ModchartFile.EVENT_TIME]; }
    #end
}
#if (PLUS_ZORO_PSYCH || LEATHER)
class ModchartEditorState extends #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7") backend.MusicBeatState #else MusicBeatState #end implements backend.ui.PsychUIEventHandler.PsychUIEvent
{
    var hasUnsavedChanges:Bool = false;
    var editorMessage:String = '';
    public var playfieldRenderer:PlayfieldRenderer;
    var previewGame:states.PlayState;
    override function closeSubState() 
    {
		persistentUpdate = true;
		super.closeSubState();
	}
    #if LEATHER 
    private var curDecStep:Float = 0;
	private var curDecBeat:Float = 0;
    override private function updateBeat():Void
    {
        curBeat = Math.floor(curStep / Conductor.timeScale[1]);
        curDecBeat = curDecStep/Conductor.timeScale[1];
    }

    override private function updateCurStep():Void
    {
        var lastChange:BPMChangeEvent = {
            stepTime: 0,
            songTime: 0,
            bpm: 0
        }
		for(i in 0...Conductor.bpmChangeMap.length)
        {
            if (Conductor.songPosition >= Conductor.bpmChangeMap[i].songTime)
                lastChange = Conductor.bpmChangeMap[i];
        }

        var dumb:TimeScaleChangeEvent = {
            stepTime: 0,
            songTime: 0,
            timeScale: [4,4]
        };

        var lastTimeChange:TimeScaleChangeEvent = dumb;

        for(i in 0...Conductor.timeScaleChangeMap.length)
        {
            if (Conductor.songPosition >= Conductor.timeScaleChangeMap[i].songTime)
                lastTimeChange = Conductor.timeScaleChangeMap[i];
        }

        if(lastTimeChange != dumb)
            Conductor.timeScale = lastTimeChange.timeScale;

        var multi:Float = 1;

        if(FlxG.state == PlayState.instance)
            multi = PlayState.songMultiplier;

        Conductor.recalculateStuff(multi);

        var shit = (Conductor.songPosition - lastChange.songTime) / Conductor.stepCrochet;
        curStep = lastChange.stepTime + Math.floor(shit);
        curDecStep = lastChange.stepTime + shit;

        updateBeat();
    }
    public var ui_settings:Array<String>;
	public var mania_size:Array<String>;
	public var mania_offset:Array<String>;
	public var mania_gap:Array<String>;
	public var types:Array<String>;

	public var arrow_Configs:Map<String, Array<String>> = new Map<String, Array<String>>();
	public var type_Configs:Map<String, Array<String>> = new Map<String, Array<String>>();
    public var arrow_Type_Sprites:Map<String, FlxFramesCollection> = [];
    #end

    public static function getBPMFromSeconds(time:Float){
        #if PLUS_ZORO_PSYCH 
        return Conductor.getBPMFromSeconds(time);
        #else 
        var lastChange:BPMChangeEvent = {
			stepTime: 0,
			songTime: 0,
			bpm: Conductor.bpm,
		}
		for (i in 0...Conductor.bpmChangeMap.length)
		{
			if (time >= Conductor.bpmChangeMap[i].songTime)
				lastChange = Conductor.bpmChangeMap[i];
		}

		return lastChange;
        #end

	}

  
    

   //pain
    //tried using a macro but idk how to use them lol
    public static var modifierList:Array<Class<Modifier>> = [
        //Basic Modifiers with no curpos math
        XModifier, YModifier, YDModifier, ZModifier, 
        ConfusionModifier, MiniModifier,
        ScaleModifier, ScaleXModifier, ScaleYModifier, 
        SkewModifier, SkewXModifier, SkewYModifier,
        //Modifiers with curpos math!!!
        //Drunk Modifiers
        DrunkXModifier, DrunkYModifier, DrunkZModifier, DrunkAngleModifier,
        TanDrunkXModifier, TanDrunkYModifier, TanDrunkZModifier, TanDrunkAngleModifier,
        CosecantXModifier, CosecantYModifier, CosecantZModifier,
        //Tipsy Modifiers
        TipsyXModifier, TipsyYModifier, TipsyZModifier,
        //Wave Modifiers
        WaveXModifier, WaveYModifier, WaveZModifier, WaveAngleModifier,
        TanWaveXModifier, TanWaveYModifier, TanWaveZModifier, TanWaveAngleModifier,
        //Scroll Modifiers
        ReverseModifier, CrossModifier, SplitModifier, AlternateModifier,
        SpeedModifier, BoostModifier, BrakeModifier, BoomerangModifier, WaveingModifier,
        TwirlModifier, RollModifier,
        //Stealth Modifiers
        StealthModifier, NoteStealthModifier, LaneStealthModifier,
        SuddenModifier, HiddenModifier, VanishModifier, BlinkModifier,
        //Path Modifiers
        IncomingAngleModifier, InvertSineModifier, DizzyModifier, TordnadoModifier,
        EaseCurveModifier, EaseCurveXModifier, EaseCurveYModifier, EaseCurveZModifier, EaseCurveAngleModifier,
        BounceXModifier, BounceYModifier, BounceZModifier, BumpyModifier, BeatXModifier, BeatYModifier, BeatZModifier, 
        ShrinkModifier,
        //Target Modifiers
        RotateModifier, StrumLineRotateModifier, JumpTargetModifier,
        LanesModifier,
        //Notes Modifiers
        TimeStopModifier, JumpNotesModifier,
        NotesModifier,
        //Misc Modifiers
        StrumsModifier, InvertModifier, FlipModifier, JumpModifier,
        StrumAngleModifier, EaseXModifier, EaseYModifier, EaseZModifier,
        ShakyNotesModifier,
        ArrowPath
    ];
    public static var easeList:Array<String> = [
        "backIn",
        "backInOut",
        "backOut",
        "bounceIn",
        "bounceInOut",
        "bounceOut",
        "circIn",
        "circInOut",
        "circOut",
        "cubeIn",
        "cubeInOut",
        "cubeOut",
        "elasticIn",
        "elasticInOut",
        "elasticOut",
        "expoIn",
        "expoInOut",
        "expoOut",
        "linear",
        "quadIn",
        "quadInOut",
        "quadOut",
        "quartIn",
        "quartInOut",
        "quartOut",
        "quintIn",
        "quintInOut",
        "quintOut",
        "sineIn",
        "sineInOut",
        "sineOut",
        "smoothStepIn",
        "smoothStepInOut",
        "smoothStepOut",
        "smootherStepIn",
        "smootherStepInOut",
        "smootherStepOut",
    ];
    
    //used for indexing
    public static var MOD_NAME = ModchartFile.MOD_NAME; //the modifier name
    public static var MOD_CLASS = ModchartFile.MOD_CLASS; //the class/custom mod it uses
    public static var MOD_TYPE = ModchartFile.MOD_TYPE; //the type, which changes if its for the player, opponent, a specific lane or all
    public static var MOD_PF = ModchartFile.MOD_PF; //the playfield that mod uses
    public static var MOD_LANE = ModchartFile.MOD_LANE; //the lane the mod uses

    public static var EVENT_TYPE = ModchartFile.EVENT_TYPE; //event type (set or ease)
    public static var EVENT_DATA = ModchartFile.EVENT_DATA; //event data
    public static var EVENT_REPEAT = ModchartFile.EVENT_REPEAT; //event repeat data

    public static var EVENT_TIME = ModchartFile.EVENT_TIME; //event time (in beats)
    public static var EVENT_SETDATA = ModchartFile.EVENT_SETDATA; //event data (for sets)
    public static var EVENT_EASETIME = ModchartFile.EVENT_EASETIME; //event ease time
    public static var EVENT_EASE = ModchartFile.EVENT_EASE; //event ease
    public static var EVENT_EASEDATA = ModchartFile.EVENT_EASEDATA; //event data (for eases)

    public static var EVENT_REPEATBOOL = ModchartFile.EVENT_REPEATBOOL; //if event should repeat
    public static var EVENT_REPEATCOUNT = ModchartFile.EVENT_REPEATCOUNT; //how many times it repeats
    public static var EVENT_REPEATBEATGAP = ModchartFile.EVENT_REPEATBEATGAP; //how many beats in between each repeat

    public var camHUD:FlxCamera;
	public var camGame:FlxCamera;
    public var notes:FlxTypedGroup<Note>;
    private var strumLine:FlxSprite;
    public var strumLineNotes:FlxTypedGroup<StrumNoteType>;
	public var opponentStrums:FlxTypedGroup<StrumNoteType>;
	public var playerStrums:FlxTypedGroup<StrumNoteType>;
	public var unspawnNotes:Array<Note> = [];
    public var loadedNotes:Array<Note> = []; //stored notes from the chart that unspawnNotes can copy from
    public var vocals:FlxSound;
    #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
    public var opponentVocals:FlxSound;
    #end
    var generatedMusic:Bool = false;
    

    private var grid:FlxBackdrop;
    private var line:FlxSprite;
    var beatTexts:Array<FlxText> = [];
    public var eventSprites:FlxTypedGroup<ModchartEditorEvent>;
    public static var gridSize:Int = 64;
    public var highlight:FlxSprite;
    public var debugText:FlxText;
    var highlightedEvent:Array<Dynamic> = null;
    var stackedHighlightedEvents:Array<Array<Dynamic>> = [];

    var UI_box:PsychUIBox;

    var scrollBlockers:Array<PsychUIDropDownMenu> = [];

    var playbackSpeed:Float = 1;

    var activeModifiersText:FlxText;
    var selectedEventBox:FlxSprite;

    var inst:FlxSound;

    public var opponentMode:Bool = false;

    #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.1")
    var backupGpu:Bool;
    #end

    override public function new()
    {
        super();
    }
    override public function create()
    {
        trace('[Zoro editor] Opening editor');
	#if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.1")
	backupGpu = ClientPrefs.data.cacheOnGPU;
	ClientPrefs.data.cacheOnGPU = false;
	#end
	#if PLUS_ZORO_PSYCH
	Paths.clearStoredMemory();
	Paths.clearUnusedMemory();
	#end
        #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
        camGame = initPsychCamera();
		camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;

		FlxG.cameras.add(camHUD, false);
        #else
        camGame = new FlxCamera();
        camHUD = new FlxCamera();
		camHUD.bgColor.alpha = 0;

        FlxG.cameras.reset(camGame);
		FlxG.cameras.add(camHUD, false);

        FlxG.cameras.setDefaultDrawTarget(camGame, true);
        #end

		persistentUpdate = true;
		persistentDraw = true;

        var bg:FlxSprite = new FlxSprite(0, 0).loadGraphic(Paths.image('menuDesat'));
        bg.setGraphicSize(Std.int(FlxG.width), Std.int(FlxG.height));
        add(bg);

        #if PLUS_ZORO_PSYCH
        if (PlayState.isPixelStage) //Skew Kills Pixel Notes (How are you going to stretch already pixelated bit by bit notes?)
        {
            modifierList.remove(SkewModifier);
            modifierList.remove(SkewXModifier);
            modifierList.remove(SkewYModifier);
        }
        #end

        if (PlayState.SONG == null) PlayState.SONG = Song.loadFromJson('tutorial');
        if (PlayState.SONG == null) {
            trace('[Zoro editor] Unable to load the tutorial chart.');
            MusicBeatState.switchStateFactory(() -> new states.editors.MasterEditorMenu(), states.editors.MasterEditorMenu);
            return;
        }
        states.editors.content.ChartEditorTiming.ensureSongBasics(PlayState.SONG);
		Conductor.mapBPMChanges(PlayState.SONG);
        #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")
		Conductor.bpm = PlayState.SONG.bpm;
        #else
        Conductor.changeBPM(PlayState.SONG.bpm);
        #end

	if(FlxG.sound.music != null)
		FlxG.sound.music.stop();

        FlxG.mouse.visible = true;

        #if LEATHER 
        var SONG = PlayState.SONG;
        if(Std.string(SONG.ui_Skin) == "null")
			SONG.ui_Skin = SONG.stage == "school" || SONG.stage == "school-mad" || SONG.stage == "evil-school" ? "pixel" : "default";

		// yo poggars
		if(SONG.ui_Skin == "default")
			SONG.ui_Skin = utilities.Options.getData("uiSkin");

		ui_settings = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/config"));
		mania_size = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/maniasize"));
		mania_offset = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/maniaoffset"));

		if(Assets.exists(Paths.txt("ui skins/" + SONG.ui_Skin + "/maniagap")))
			mania_gap = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/maniagap"));
		else
			mania_gap = CoolUtil.coolTextFile(Paths.txt("ui skins/default/maniagap"));

		types = CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/types"));

		arrow_Configs.set("default", CoolUtil.coolTextFile(Paths.txt("ui skins/" + SONG.ui_Skin + "/default")));
		type_Configs.set("default", CoolUtil.coolTextFile(Paths.txt("arrow types/default")));

		arrow_Type_Sprites.set("default", Paths.getSparrowAtlas('ui skins/' + SONG.ui_Skin + "/arrows/default", 'shared'));

        #end

        #if (PLUS_ZORO_PSYCH)
        strumLine = new FlxSprite(#if !(PLUS_ZORO_VERSION >= "0.7") ClientPrefs.middleScroll #else ClientPrefs.data.middleScroll #end ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X, 50).makeGraphic(FlxG.width, 10);
        if(ClientPrefs.data.downScroll) strumLine.y = FlxG.height - 150;
        #else
        strumLine = new FlxSprite(0, 100).makeGraphic(FlxG.width, 10);
        #if LEATHER
        if(ClientPrefs.data.downScroll) strumLine.y = FlxG.height - 100;
        #end
        #end
		
		strumLine.scrollFactor.set();

        strumLineNotes = new FlxTypedGroup<StrumNoteType>();
		add(strumLineNotes);

		opponentStrums = new FlxTypedGroup<StrumNoteType>();
		playerStrums = new FlxTypedGroup<StrumNoteType>();

        previewGame = new states.PlayState();
        PlayState.instance = previewGame;
        previewGame.songSpeed = PlayState.SONG.speed;
        generateSong(PlayState.SONG);

        previewGame.strumLineNotes = strumLineNotes;
        previewGame.opponentStrums = opponentStrums;
        previewGame.playerStrums = playerStrums;
        previewGame.notes = notes;
        previewGame.camHUD = camHUD;
        previewGame.songSpeed = PlayState.SONG.speed;
        playfieldRenderer = new PlayfieldRenderer(strumLineNotes, notes, previewGame);
		playfieldRenderer.cameras = [camHUD];
        playfieldRenderer.inEditor = true;
        normalizeEvents();
		add(playfieldRenderer);

        //strumLineNotes.cameras = [camHUD];
		//notes.cameras = [camHUD];

        #if ("flixel-addons" >= "3.0.0")
        grid = new FlxBackdrop(FlxGraphic.fromBitmapData(createGrid(gridSize, gridSize, FlxG.width, gridSize)), FlxAxes.X, 0, 0);
        #else 
        grid = new FlxBackdrop(FlxGraphic.fromBitmapData(createGrid(gridSize, gridSize, FlxG.width, gridSize)), 0, 0, true, false);
        #end

        // #if ("flixel-addons" >= "3.0.0")
        // grid = new FlxBackdrop(FlxGraphic.fromBitmapData(createGrid(gridSize, gridSize, Std.int(gridSize*48), gridSize)), FlxAxes.X, 0, 0);
        // #else 
        // grid = new FlxBackdrop(FlxGraphic.fromBitmapData(createGrid(gridSize, gridSize, Std.int(gridSize*48), gridSize)), 0, 0, true, false);
        // #end
        
        add(grid);
        
        for (i in 0...12)
        {
            var beatText = new FlxText(-50, gridSize, 0, i+"", 32);
            add(beatText);
            beatTexts.push(beatText);
        }

        eventSprites = new FlxTypedGroup<ModchartEditorEvent>();
        add(eventSprites);

        highlight = new FlxSprite().makeGraphic(gridSize,gridSize);
        highlight.alpha = 0.5;
        add(highlight);

        selectedEventBox = new FlxSprite().makeGraphic(32,32);
        selectedEventBox.y = gridSize*0.5;
        selectedEventBox.visible = false;
        add(selectedEventBox);

        updateEventSprites();

        line = new FlxSprite().makeGraphic(10, gridSize);
        line.color = FlxColor.BLACK;
        add(line);

        generateStaticArrows(0);
        generateStaticArrows(1);
        playfieldRenderer.onStrumsReady();

        //gridGap = FlxMath.remapToRange(Conductor.stepCrochet, 0, Conductor.stepCrochet, 0, gridSize); //idk why i even thought this was how i do it
        //trace(gridGap);

        debugText = new FlxText(0, gridSize*2, 0, "", 16);
        debugText.alignment = FlxTextAlign.LEFT;
        

        UI_box = new PsychUIBox(100, gridSize * 2, FlxG.width - 200, 550,
            ['Editor', 'Modifiers', 'Events', 'Playfields']);
        UI_box.canMove = false;
        UI_box.canMinimize = false;
        UI_box.scrollFactor.set();
        add(UI_box);

        add(debugText);

        super.create(); //do here because tooltips be dumb

        setupEditorUI();
        setupModifierUI();
        setupEventUI();
        setupPlayfieldUI();

        var hideNotes:PsychUIButton = new PsychUIButton(0, FlxG.height, 'Show/Hide Notes', function ()
        {
            //camHUD.visible = !camHUD.visible;
            playfieldRenderer.visible = !playfieldRenderer.visible;
        });
        hideNotes.resize(145, 28);
        hideNotes.y -= hideNotes.height;
        add(hideNotes);
        
        var hidenHud:Bool = false;
        var hideUI:PsychUIButton = new PsychUIButton(FlxG.width, FlxG.height, 'Show/Hide UI', function ()
        {
            hidenHud = !hidenHud;
            if (hidenHud){
                PsychUIInputText.focusOn = null;
                UI_box.visible = false;
                UI_box.active = false;
                debugText.alpha = 0; 
            }else{
                UI_box.visible = true;
                UI_box.active = true;
                debugText.alpha = 1;
            }
            //camGame.visible = !camGame.visible;
        });
        hideUI.resize(110, 28);
        hideUI.y -= hideUI.height;
        hideUI.x -= hideUI.width;
        add(hideUI);
        trace('[Zoro editor] Ready: ' + PlayState.SONG.song + ', ' + loadedNotes.length + ' notes');
    }
    #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.1")
    override public function destroy() {
        ClientPrefs.data.cacheOnGPU = backupGpu;
        PsychUIInputText.focusOn = null;
        ClientPrefs.toggleVolumeKeys(true);
        if (playfieldRenderer != null) {
            remove(playfieldRenderer, true);
            playfieldRenderer.destroy();
            playfieldRenderer = null;
        }
        for (sound in [inst, vocals, opponentVocals]) {
            if (sound == null) continue;
            sound.stop();
            FlxG.sound.list.remove(sound, true);
            sound.destroy();
        }
        if (notes != null) notes.clear();
        for (note in loadedNotes) if (note != null) note.destroy();
        loadedNotes = [];
        unspawnNotes = [];
        super.destroy();
        ZoroRuntime.releaseSelection(previewGame);
        if (PlayState.instance == previewGame) PlayState.instance = null;
        previewGame = null;
    }
    #end
    var dirtyUpdateNotes:Bool = false;
    var dirtyUpdateEvents:Bool = false;
    var dirtyUpdateModifiers:Bool = false;
    var totalElapsed:Float = 0;
    var lastSelectedTab:String;
    override public function update(elapsed:Float)
    {
        totalElapsed += elapsed;
        highlight.alpha = 0.8+FlxMath.fastSin(totalElapsed*5)*0.15;
        super.update(elapsed);
        if (UI_box != null && UI_box.selectedName != lastSelectedTab) {
            PsychUIInputText.focusOn = null;
            lastSelectedTab = UI_box.selectedName;
        }
        if(inst.time < 0) {
			inst.pause();
			inst.time = 0;
		}
		else if(inst.time > inst.length) {
			inst.pause();
			inst.time = 0;
		}
        Conductor.songPosition = inst.time;
        if (songSlider != null && !songSlider.movingHandle) songSlider.value = inst.time;
        if (sliderRate != null && !sliderRate.movingHandle) sliderRate.value = playbackSpeed;

        var songPosPixelPos = (((Conductor.songPosition/Conductor.stepCrochet)%4)*gridSize);
        grid.x = -curDecStep*gridSize;
        line.x = gridSize*4;

        for (i in 0...beatTexts.length)
        {
            beatTexts[i].x = -songPosPixelPos + (gridSize*4*(i+1)) - 16;
            beatTexts[i].text = ""+ (Math.floor(Conductor.songPosition/Conductor.crochet)+i);
        }
        var eventIsSelected:Bool = false;
        for (i in 0...eventSprites.members.length)
        {
            var pos = grid.x + (eventSprites.members[i].getBeatTime()*gridSize*4)+(gridSize*4);
            //var dec = eventSprites.members[i].beatTime-Math.floor(eventSprites.members[i].beatTime);
            eventSprites.members[i].x = pos; //+ (dec*4*gridSize);
            if (highlightedEvent != null)
                if (eventSprites.members[i].data == highlightedEvent)
                {
                    eventIsSelected = true;
                    selectedEventBox.x = pos;
                }
                    
        }
        selectedEventBox.visible = eventIsSelected;

        var blockInput = PsychUIInputText.focusOn != null;
        if (blockInput) ClientPrefs.toggleVolumeKeys(false);
        for (i in scrollBlockers)
            if (i.dropdownVisible)
                blockInput = true;
        

        if (!blockInput)
        {
            #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")
                ClientPrefs.toggleVolumeKeys(true);
            #elseif (PLUS_ZORO_PSYCH && !(PLUS_ZORO_VERSION >= "0.7"))
                FlxG.sound.muteKeys = TitleState.muteKeys;
			    FlxG.sound.volumeDownKeys = TitleState.volumeDownKeys;
			    FlxG.sound.volumeUpKeys = TitleState.volumeUpKeys;
            #end
            if (FlxG.keys.justPressed.SPACE)
            {
                if (inst.playing)
                {
                    inst.pause();
                    if(vocals != null) vocals.pause();
                    #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
                    if(opponentVocals != null) opponentVocals.pause();
                    #end
                    playfieldRenderer.editorPaused = true;
                }
                else
                {
                    if(vocals != null) {
                        vocals.play();
                        vocals.pause();
                        vocals.time = inst.time;
                        vocals.play();
                    }
                    #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
                    if (opponentVocals != null)
                    {
                        opponentVocals.play();
                        opponentVocals.pause();
                        opponentVocals.time = inst.time;
                        opponentVocals.play();
                    }
                    #end
                    inst.play();
                    playfieldRenderer.editorPaused = false;
                    dirtyUpdateNotes = true;
                    dirtyUpdateEvents = true;
                }
            }
            var shiftThing:Int = 1;
            if (FlxG.keys.pressed.SHIFT)
                shiftThing = 4;
            if (FlxG.mouse.wheel != 0)
            {
                inst.pause();
                if(vocals != null) vocals.pause();
                #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3") if(opponentVocals != null) opponentVocals.pause(); #end
                inst.time += (FlxG.mouse.wheel * Conductor.stepCrochet*0.8*shiftThing);
                if(vocals != null) {
                    vocals.pause();
                    vocals.time = inst.time;
                }
                #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
                if (opponentVocals != null)
                {
                    opponentVocals.pause();
                    opponentVocals.time = inst.time;
                }
                #end
                playfieldRenderer.editorPaused = true;
                dirtyUpdateNotes = true;
                dirtyUpdateEvents = true;
            }
    
            if (FlxG.keys.justPressed.D || FlxG.keys.justPressed.RIGHT)
            {
                inst.pause();
                if(vocals != null) vocals.pause();
                #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3") if(opponentVocals != null) opponentVocals.pause(); #end
                inst.time += (Conductor.crochet*4*shiftThing);
                dirtyUpdateNotes = true;
                dirtyUpdateEvents = true;
            }
            if (FlxG.keys.justPressed.A || FlxG.keys.justPressed.LEFT) 
            {
                inst.pause();
                if(vocals != null) vocals.pause();
                #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3") if(opponentVocals != null) opponentVocals.pause(); #end
                inst.time -= (Conductor.crochet*4*shiftThing);
                dirtyUpdateNotes = true;
                dirtyUpdateEvents = true;
            }
            var holdingShift = FlxG.keys.pressed.SHIFT;
            var holdingLB = FlxG.keys.pressed.LBRACKET;
            var holdingRB = FlxG.keys.pressed.RBRACKET;
            var pressedLB = FlxG.keys.justPressed.LBRACKET;
            var pressedRB = FlxG.keys.justPressed.RBRACKET;

            var curSpeed = playbackSpeed;
    
            if (!holdingShift && pressedLB || holdingShift && holdingLB)
                playbackSpeed -= 0.01;
            if (!holdingShift && pressedRB || holdingShift && holdingRB)
                playbackSpeed += 0.01;
            if (FlxG.keys.pressed.ALT && (pressedLB || pressedRB || holdingLB || holdingRB))
                playbackSpeed = 1;
            //
            if (curSpeed != playbackSpeed)
                dirtyUpdateEvents = true;
        }
            
        if (playbackSpeed <= 0.5)
            playbackSpeed = 0.5;
        if (playbackSpeed >= 3)
            playbackSpeed = 3;

        playfieldRenderer.speed = playbackSpeed; //adjust the speed of tweens
        #if FLX_PITCH
        inst.pitch = playbackSpeed;
        vocals.pitch = playbackSpeed;
        #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
        if (opponentVocals != null) opponentVocals.pitch = playbackSpeed;
        #end
        #end
        

        if (unspawnNotes[0] != null)
        {
            var time:Float = 2000;
            if(PlayState.SONG.speed < 1) time /= PlayState.SONG.speed;

            while (unspawnNotes.length > 0 && unspawnNotes[0].strumTime - Conductor.songPosition < time)
            {
                var dunceNote:Note = unspawnNotes[0];
                dunceNote.active = true;
                dunceNote.visible = true;
                notes.insert(0, dunceNote);
                #if PLUS_ZORO_PSYCH 
                dunceNote.spawned=true;
                #end
                var index:Int = unspawnNotes.indexOf(dunceNote);
                unspawnNotes.splice(index, 1);
            }
        }

        var noteKillOffset = 350 / PlayState.SONG.speed;

        notes.forEachAlive(function(daNote:Note) {
            if (Conductor.songPosition >= daNote.strumTime)
            {
                daNote.wasGoodHit = true;
                #if PLUS_ZORO_PSYCH
                #if (PLUS_ZORO_VERSION >= "0.7")
                var spr:StrumNoteType = null;
                if(!daNote.mustPress) {
                    spr = opponentStrums.members[daNote.noteData];
                } else {
                    spr = playerStrums.members[daNote.noteData];
                }
                spr.playAnim("confirm", true);
                spr.resetAnim = Conductor.stepCrochet * 1.25 / 1000 / playbackSpeed;
                #else
                var strum = strumLineNotes.members[daNote.noteData+(daNote.mustPress ? NoteMovement.keyCount : 0)];
                strum.playAnim("confirm", true);
                strum.resetAnim = 0.15;
                if(daNote.isSustainNote && !daNote.animation.curAnim.name.endsWith('end')) {
                    strum.resetAnim = 0.3;
                }
                #end
                #else
                var strum = strumLineNotes.members[daNote.noteData+(daNote.mustPress ? NoteMovement.keyCount : 0)];
                strum.playAnim("confirm", true);
                #end
                if (!daNote.isSustainNote)
                {
                    //daNote.kill();
                    notes.remove(daNote, true);
                    //daNote.destroy();
                }
            }

            if (Conductor.songPosition > noteKillOffset + daNote.strumTime)
            {
                daNote.active = false;
                daNote.visible = false;

                //daNote.kill();
                notes.remove(daNote, true);
                //daNote.destroy();
            }
        });

        if (FlxG.mouse.y < grid.y+grid.height && FlxG.mouse.y > grid.y) //not using overlap because the grid would go out of world bounds
        {
            if (FlxG.keys.pressed.SHIFT)
                highlight.x = FlxG.mouse.x;
            else
                highlight.x = (Math.floor((FlxG.mouse.x-(grid.x%gridSize))/gridSize)*gridSize)+(grid.x%gridSize);
            if (FlxG.mouse.overlaps(eventSprites))
            {
                if (FlxG.mouse.justPressed)
                {
                    stackedHighlightedEvents = []; //reset stacked events
                }
                eventSprites.forEachAlive(function(event:ModchartEditorEvent)
                {
                    if (FlxG.mouse.overlaps(event))
                    {
                        if (FlxG.mouse.justPressed)
                        {
                            highlightedEvent = event.data;
                            stackedHighlightedEvents.push(event.data);
                            onSelectEvent();
                            //trace(stackedHighlightedEvents);
                        }   
                        if (FlxG.keys.justPressed.BACKSPACE)
                            deleteEvent();
                    }
                });
                if (FlxG.mouse.justPressed)
                {
                    updateStackedEventDataStepper();
                }
            }
            else 
            {
                if (FlxG.mouse.justPressed)
                {
                    var timeFromMouse = ((highlight.x-grid.x)/gridSize/4)-1;
                    //trace(timeFromMouse);
                    var event = addNewEvent(timeFromMouse);
                    highlightedEvent = event;
                    onSelectEvent();
                    updateEventSprites();
                    dirtyUpdateEvents = true;
                }
            }
        }

        if (dirtyUpdateNotes)
        {
            // Rebuild the visible window from the original note objects when seeking.
            notes.clear();
            unspawnNotes = loadedNotes.copy();
            for (note in unspawnNotes) {
                note.active = true;
                note.visible = true;
                note.wasGoodHit = note.strumTime < Conductor.songPosition;
            }
            clearNotesBefore(Conductor.songPosition);
            dirtyUpdateNotes = false;
        }
        if (dirtyUpdateModifiers)
        {
            playfieldRenderer.modifierTable.clear();
            playfieldRenderer.modchart.loadModifiers();
            dirtyUpdateEvents = true;
            dirtyUpdateModifiers = false;
        }
        if (dirtyUpdateEvents)
        {
            playfieldRenderer.tweenManager.completeAll();
            playfieldRenderer.eventManager.clearEvents();
            playfieldRenderer.modifierTable.resetMods();
            playfieldRenderer.modchart.loadEvents();
            dirtyUpdateEvents = false;
            playfieldRenderer.update(0);
            updateEventSprites();
        }

        if (playfieldRenderer.modchart.data.playfields != playfieldCountStepper.value)
        {
            playfieldRenderer.modchart.data.playfields = Std.int(playfieldCountStepper.value);
            playfieldRenderer.modchart.loadPlayfields();
            playfieldRenderer.modifierTable.reconstructTable();
            hasUnsavedChanges = true;
        }


        if (FlxG.keys.justPressed.ESCAPE)
        {
            var exitFunc = function()
            {
		#if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")
                ClientPrefs.toggleVolumeKeys(true);
	        #elseif (PLUS_ZORO_PSYCH && !(PLUS_ZORO_VERSION >= "0.7"))
		FlxG.sound.muteKeys = TitleState.muteKeys;
		FlxG.sound.volumeDownKeys = TitleState.volumeDownKeys;
		FlxG.sound.volumeUpKeys = TitleState.volumeUpKeys;
	        #end
                FlxG.mouse.visible = false;
                inst.stop();
                if(vocals != null) vocals.stop();
                #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3") if(opponentVocals != null) opponentVocals.stop();  #end

                #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")
                    backend.StageData.loadDirectory(PlayState.SONG);
                #elseif (PLUS_ZORO_PSYCH && !(PLUS_ZORO_VERSION >= "0.7"))
                    StageData.loadDirectory(PlayState.SONG);
                #end
                MusicBeatState.switchStateFactory(() -> new states.editors.MasterEditorMenu(), states.editors.MasterEditorMenu);
            };
            if (hasUnsavedChanges)
            {
                persistentUpdate = false;
                openSubState(new ModchartEditorExitSubstate(exitFunc));
            }
            else 
                exitFunc();

        }

        var curBpmChange = getBPMFromSeconds(Conductor.songPosition);
        if (curBpmChange.songTime <= 0)
        {
            curBpmChange.bpm = PlayState.SONG.bpm; //start bpm
        }
        if (curBpmChange.bpm != Conductor.bpm)
        {
            //trace('changed bpm to ' + curBpmChange.bpm);
            #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")
            Conductor.bpm = curBpmChange.bpm;
            #else
            Conductor.changeBPM(curBpmChange.bpm);
            #end
        }

        debugText.text = Std.string(FlxMath.roundDecimal(Conductor.songPosition / 1000, 2)) + " / " + Std.string(FlxMath.roundDecimal(inst.length / 1000, 2)) +
		"\nBeat: " + Std.string(curDecBeat).substring(0,4) +
		"\nStep: " + curStep + "\n" + (editorMessage.length > 0 ? editorMessage + "\n" : "");

        var leText = "Active Modifiers: \n";
        for (modName => mod in playfieldRenderer.modifierTable.modifiers)
        {
            if (mod.currentValue != mod.baseValue)
            {
                leText += modName + ": " + FlxMath.roundDecimal(mod.currentValue, 2);
                for (subModName => subMod in mod.subValues)
                {
                    leText += "    " + subModName + ": " + FlxMath.roundDecimal(subMod.value, 2);
                }
                leText += "\n";
            }
        }

        activeModifiersText.text = leText;
    }

    function addNewEvent(time:Float)
    {
        var event:Array<Dynamic> = ['ease', [time, 1, 'cubeInOut', ','], [false, 1, 1]];
        if (highlightedEvent != null) //copy over current event data (without acting as a reference)
        {
            event[EVENT_TYPE] = highlightedEvent[EVENT_TYPE];
            if (event[EVENT_TYPE] == 'ease')
            {
                event[EVENT_DATA][EVENT_EASETIME] = highlightedEvent[EVENT_DATA][EVENT_EASETIME];
                event[EVENT_DATA][EVENT_EASE] = highlightedEvent[EVENT_DATA][EVENT_EASE];
                event[EVENT_DATA][EVENT_EASEDATA] = highlightedEvent[EVENT_DATA][EVENT_EASEDATA];
            }
            else 
            {
                event[EVENT_DATA][EVENT_SETDATA] = highlightedEvent[EVENT_DATA][EVENT_SETDATA];
            }
            event[EVENT_REPEAT][EVENT_REPEATBOOL] = highlightedEvent[EVENT_REPEAT][EVENT_REPEATBOOL];
            event[EVENT_REPEAT][EVENT_REPEATCOUNT] = highlightedEvent[EVENT_REPEAT][EVENT_REPEATCOUNT];
            event[EVENT_REPEAT][EVENT_REPEATBEATGAP] = highlightedEvent[EVENT_REPEAT][EVENT_REPEATBEATGAP];
        
        }
        playfieldRenderer.modchart.data.events.push(event);
        hasUnsavedChanges = true;
        return event;
    }

    function updateEventSprites()
    {
        // var i = eventSprites.length - 1;
        // while (i >= 0) {
        //     var daEvent:ModchartEditorEvent = eventSprites.members[i];
        //     var beat:Float = playfieldRenderer.modchart.data.events[i][1][0];
        //     if(curBeat < beat-4 && curBeat > beat+16)
        //     {
        //         daEvent.active = false;
        //         daEvent.visible = false;
        //         daEvent.alpha = 0;
        //         eventSprites.remove(daEvent, true);
        //         trace(daEvent.getBeatTime());
        //         trace("removed event sprite "+ daEvent.getBeatTime());
        //     }
        //     --i;
        // }
        for (sprite in eventSprites.members) if (sprite != null) sprite.destroy();
        eventSprites.clear();
        for (i in 0...playfieldRenderer.modchart.data.events.length)
        {
            var entry = playfieldRenderer.modchart.data.events[i];
            if (entry == null || entry.length < 2 || entry[1] == null || (entry[0] != 'set' && entry[0] != 'ease')) continue;
            var beat:Float = entry[1][0];
            if (curBeat > beat-5  && curBeat < beat+5)
            {
                var daEvent:ModchartEditorEvent = new ModchartEditorEvent(playfieldRenderer.modchart.data.events[i]);
                eventSprites.add(daEvent);
                //trace("added event sprite "+beat);
            }
        }
    }

    function deleteEvent()
    {
        if (highlightedEvent == null)
            return;
        for (i in 0...playfieldRenderer.modchart.data.events.length)
        {
            if (highlightedEvent == playfieldRenderer.modchart.data.events[i])
            {
                playfieldRenderer.modchart.data.events.remove(playfieldRenderer.modchart.data.events[i]);
                dirtyUpdateEvents = true;
                hasUnsavedChanges = true;
                break;
            }
        }
        updateEventSprites();
    }

    override public function beatHit()
    {
        updateEventSprites();
        //trace("beat hit");
        super.beatHit();
    }

    override public function draw()
    {

        super.draw();
    }

    public function clearNotesBefore(time:Float)
    {
        var i:Int = unspawnNotes.length - 1;
        while (i >= 0) {
            var daNote:Note = unspawnNotes[i];
            if(daNote.strumTime+350 < time)
            {
                daNote.active = false;
                daNote.visible = false;
                //daNote.ignoreNote = true;

                //daNote.kill();
                unspawnNotes.remove(daNote);
                //daNote.destroy();
            }
            --i;
        }

        i = notes.length - 1;
        while (i >= 0) {
            var daNote:Note = notes.members[i];
            if(daNote.strumTime+350 < time)
            {
                daNote.active = false;
                daNote.visible = false;
                //daNote.ignoreNote = true;

                //daNote.kill();
                notes.remove(daNote, true);
                //daNote.destroy();
            }
            --i;
        }
    }
    public function clearNotesAfter(time:Float)
    {
        var i = notes.length - 1;
        while (i >= 0) {
            var daNote:Note = notes.members[i];
            if(daNote.strumTime > time)
            {
                daNote.active = false;
                daNote.visible = false;
                //daNote.ignoreNote = true;

                //daNote.kill();
                notes.remove(daNote, true);
                //daNote.destroy();
            }
            --i;
        }
    }


    public function generateSong(songData:SwagSong):Void
    {
        var songData = PlayState.SONG;
        Conductor.bpm = songData.bpm;

        #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
        var boyfriendVocals:String = getVocalFromCharacter(PlayState.SONG.player1);
		var dadVocals:String = getVocalFromCharacter(PlayState.SONG.player2);
        #end

        vocals = new FlxSound();
        #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
        opponentVocals = new FlxSound();
        #end
        try {
            if (PlayState.SONG.needsVoices){
                #if LEATHER 
                vocals.loadEmbedded(Paths.voices(PlayState.SONG.song, (PlayState.SONG.specialAudioName == null ? PlayState.storyDifficultyStr.toLowerCase() : PlayState.SONG.specialAudioName)));
                #elseif ((PLUS_ZORO_PSYCH && !(PLUS_ZORO_VERSION >= "0.7")) || !LEATHER)
                vocals.loadEmbedded(Paths.voices(PlayState.SONG.song));
                #end

                #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
                var normalVocals = Paths.voices(songData.song);
				var playerVocals = Paths.voices(songData.song, (boyfriendVocals == null || boyfriendVocals.length < 1) ? 'Player' : boyfriendVocals);
				vocals.loadEmbedded(playerVocals != null ? playerVocals : normalVocals);

                var oppVocals = Paths.voices(songData.song, (dadVocals == null || dadVocals.length < 1) ? 'Opponent' : dadVocals);
                if(oppVocals != null) opponentVocals.loadEmbedded(oppVocals);
                #end
            }
        }

        FlxG.sound.list.add(vocals);
        //vocals.pitch = playbackRate;
        #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
        FlxG.sound.list.add(opponentVocals);
        #end

        inst = new FlxSound();
        try {
            inst.loadEmbedded(Paths.inst(PlayState.SONG.song));
		}
        FlxG.sound.list.add(inst);

        inst.onComplete = function()
        {
            inst.pause();
            Conductor.songPosition = 0;
            if(vocals != null) {
                vocals.pause();
                vocals.time = 0;
            }
            #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
            if(opponentVocals != null)
            {
                opponentVocals.pause();
                opponentVocals.time = 0;
            }
            #end
        };

        notes = new FlxTypedGroup<Note>();
        add(notes);

        // Song.parseJSON has already converted legacy sections to absolute
        // player/opponent lanes. Reuse gameplay's plan instead of applying
        // mustHitSection a second time in the editor.
        var plan = new backend.SongLoadPlan(songData, 'zoro-editor');
        var oldNote:Note = null;
        var skippedExtraLines = 0;
        for (chartNote in plan.notes)
        {
            // This renderer currently has the original two side groups.
            if (chartNote.strumLineIndex >= 2) { skippedExtraLines++; continue; }
            var head = new Note(chartNote.strumTime, chartNote.column, oldNote, false, false, previewGame);
            head.sustainLength = chartNote.sustainLength;
            head.mustPress = chartNote.gottaHit;
            head.strumLineIndex = chartNote.strumLineIndex;
            head.gfNote = chartNote.gfNote;
            head.animSuffix = chartNote.altAnim ? '-alt' : '';
            head.noteType = chartNote.noteType;
            head.noteDensity = chartNote.density;
            head.scrollFactor.set();
            unspawnNotes.push(head);
            oldNote = head;

            var step = chartNote.stepCrochet;
            var count = step > 0 ? Math.round(head.sustainLength / step) : 0;
            for (index in 0...count)
            {
                var previous = oldNote;
                var sustain = new Note(chartNote.strumTime + step * index, chartNote.column, previous, true, false, previewGame);
                sustain.isSustainEnd = index == count - 1;
                sustain.sustainStepLength = step;
                sustain.mustPress = head.mustPress;
                sustain.strumLineIndex = head.strumLineIndex;
                sustain.gfNote = head.gfNote;
                sustain.animSuffix = head.animSuffix;
                sustain.noteType = head.noteType;
                sustain.parent = head;
                sustain.scrollFactor.set();
                head.tail.push(sustain);
                unspawnNotes.push(sustain);
                sustain.correctionOffset = head.height / 2;
                if (!PlayState.isPixelStage)
                {
                    if (previous.isSustainNote)
                    {
                        previous.scale.y *= Note.SUSTAIN_SIZE / previous.frameHeight;
                        previous.scale.y /= playbackSpeed;
                        previous.resizeByRatio(step / Conductor.stepCrochet);
                    }
                    if (ClientPrefs.data.downScroll) sustain.correctionOffset = 0;
                }
                else if (previous.isSustainNote)
                {
                    previous.scale.y /= playbackSpeed;
                    previous.resizeByRatio(step / Conductor.stepCrochet);
                }
                oldNote = sustain;
            }
        }
        if (skippedExtraLines > 0)
            trace('[Zoro editor] $skippedExtraLines notes on extra StrumLines are not previewed by this two-sided renderer.');

        unspawnNotes.sort(sortByTime);
        loadedNotes = unspawnNotes.copy();
        generatedMusic = true;
    }
    function sortByTime(Obj1:Dynamic, Obj2:Dynamic):Int
    {
        return FlxSort.byValues(FlxSort.ASCENDING, Obj1.strumTime, Obj2.strumTime);
    }


    private function generateStaticArrows(player:Int):Void
    {
        var usedKeyCount = 4;
        #if LEATHER
        usedKeyCount = PlayState.SONG.keyCount;
		if(player == 1)
			usedKeyCount = PlayState.SONG.playerKeyCount;
        #else
        usedKeyCount = 4;
        #end

        var strumLineX:Float = #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7") ClientPrefs.data.middleScroll ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X #elseif (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION < "0.7") ClientPrefs.middleScroll ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X #elseif LEATHER utilities.Options.getData("middlescroll") #end ;

		var TRUE_STRUM_X:Float = strumLineX;

        #if PLUS_ZORO_PSYCH
		if (PlayState.SONG.arrowSkin != null && PlayState.SONG.arrowSkin.contains('pixel'))
		{
            #if (PLUS_ZORO_VERSION >= "0.7")
			TRUE_STRUM_X += (ClientPrefs.data.middleScroll ? 3 : 2);
            #else
            TRUE_STRUM_X += (ClientPrefs.middleScroll ? 3 : 2);
            #end
		}
        #end

        for (i in 0...usedKeyCount)
        {
            // FlxG.log.add(i);
            var targetAlpha:Float = 1;
            if (player < 1)
            {
                #if (PLUS_ZORO_PSYCH)
                #if (PLUS_ZORO_VERSION >= "0.7")
                    if(ClientPrefs.data.middleScroll) targetAlpha = 0.35;
                #else
                    if(ClientPrefs.middleScroll) targetAlpha = 0.35;
                #end
                #end
            }

            #if LEATHER 
            var babyArrow:StrumNote = new StrumNote(0, strumLine.y, i, null, null, null, usedKeyCount);
			babyArrow.frames = arrow_Type_Sprites.get("default");

			babyArrow.antialiasing = ui_settings[3] == "true";

			babyArrow.setGraphicSize(Std.int((babyArrow.width * Std.parseFloat(ui_settings[0])) * (Std.parseFloat(ui_settings[2]) - (Std.parseFloat(mania_size[usedKeyCount-1])))));
			babyArrow.updateHitbox();
			
			var animation_Base_Name = NoteVariables.Note_Count_Directions[usedKeyCount - 1][Std.int(Math.abs(i))].toLowerCase();

			babyArrow.animation.addByPrefix('static', animation_Base_Name + " static");
			babyArrow.animation.addByPrefix('pressed', NoteVariables.Other_Note_Anim_Stuff[usedKeyCount - 1][i] + ' press', 24, false);
			babyArrow.animation.addByPrefix('confirm', NoteVariables.Other_Note_Anim_Stuff[usedKeyCount - 1][i] + ' confirm', 24, false);

			babyArrow.scrollFactor.set();
			
			babyArrow.playAnim('static');

			babyArrow.x += (babyArrow.width + (2 + Std.parseFloat(mania_gap[usedKeyCount - 1]))) * Math.abs(i) + Std.parseFloat(mania_offset[usedKeyCount - 1]);
			babyArrow.y = strumLine.y - (babyArrow.height / 2);
			babyArrow.x += 100 - ((usedKeyCount - 4) * 16) + (usedKeyCount >= 10 ? 30 : 0);
			babyArrow.x += ((FlxG.width / 2) * player);
            #elseif (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")
                var babyArrow:StrumNote = new StrumNote(TRUE_STRUM_X, strumLine.y, i, player);
                babyArrow.downScroll = ClientPrefs.data.downScroll;
                babyArrow.alpha = targetAlpha;
            #elseif (PLUS_ZORO_PSYCH && !(PLUS_ZORO_VERSION >= "0.7"))
                var babyArrow:StrumNote = new StrumNote(ClientPrefs.middleScroll ? PlayState.STRUM_X_MIDDLESCROLL : PlayState.STRUM_X, strumLine.y, i, player);
                babyArrow.downScroll = ClientPrefs.downScroll;
                babyArrow.alpha = targetAlpha;
            #end

            var middleScroll:Bool = false;

            #if PLUS_ZORO_PSYCH
            #if (PLUS_ZORO_VERSION >= "0.7")
            middleScroll = ClientPrefs.data.middleScroll;
            #else
            middleScroll = ClientPrefs.middleScroll;
            #end
            #elseif LEATHER
            middleScroll = utilities.Options.getData("middlescroll");
            #end

            if (player == 1)
            {
                playerStrums.add(babyArrow);
            }
            else
            {
                #if PLUS_ZORO_PSYCH
                    if(middleScroll)
                    {
                        babyArrow.x += 310;
                        if(i > 1) { //Up and Right
                            babyArrow.x += FlxG.width / 2 + 25;
                        }
                    }
                #end
                opponentStrums.add(babyArrow);
            }

            strumLineNotes.add(babyArrow);
            #if PLUS_ZORO_PSYCH 
            babyArrow.playerPosition();
            babyArrow.playAnim("static");
            #end
        }
    }

    
    #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
	function getVocalFromCharacter(char:String)
	{
		try
		{
			var path:String = Paths.getPath('characters/$char.json' , TEXT, null, true);
			#if MODS_ALLOWED
			var character:Dynamic = Json.parse(File.getContent(path));
			#else
			var character:Dynamic = Json.parse(Assets.getText(path));
			#end
			return character.vocals_file;
		}
		return null;
	}
    #end

    public static function createGrid(CellWidth:Int, CellHeight:Int, Width:Int, Height:Int):BitmapData
    {
        // How many cells can we fit into the width/height? (round it UP if not even, then trim back)
        var Color1 = FlxColor.GRAY; //quant colors!!!
        var Color2 = FlxColor.WHITE;
        // var Color3 = FlxColor.LIME;
        var rowColor:Int = Color1;
        var lastColor:Int = Color1;
        var grid:BitmapData = new BitmapData(Width, Height, true);

        // grid.lock();

        // FlxDestroyUtil.dispose(grid);

        // grid = null;

        // If there aren't an even number of cells in a row then we need to swap the lastColor value
        var y:Int = 0;
        var timesFilled:Int = 0;
        while (y <= Height)
        {

            var x:Int = 0;
            while (x <= Width)
            {
                if (timesFilled % 2 == 0)
                    lastColor = Color1;
                else if (timesFilled % 2 == 1)
                    lastColor = Color2;
                grid.fillRect(new Rectangle(x, y, CellWidth, CellHeight), lastColor);
                // grid.unlock();
                timesFilled++;

                x += CellWidth;
            }

            y += CellHeight;
        }

        return grid;
    }
    var currentModifier:Array<Dynamic> = null;
    var modNameInputText:PsychUIInputText;
    var modClassInputText:PsychUIInputText;
    var explainText:FlxText;
    var modTypeInputText:PsychUIInputText;
    var playfieldStepper:PsychUINumericStepper;
    var targetLaneStepper:PsychUINumericStepper;
    var modifierDropDown:PsychUIDropDownMenu;
    var mods:Array<String> = [];
    var subMods:Array<String> = [""];
    
    function updateModList()
    {
        mods = [];
        for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
            mods.push(playfieldRenderer.modchart.data.modifiers[i][MOD_NAME]);
        if (mods.length == 0)
            mods.push('');
        modifierDropDown.list = mods.copy();
        eventModifierDropDown.list = mods.copy();

    }
    function updateSubModList(modName:String)
    {
        subMods = [""];
        if (playfieldRenderer.modifierTable.modifiers.exists(modName))
        {
            for (subModName => subMod in playfieldRenderer.modifierTable.modifiers.get(modName).subValues)
            {
                subMods.push(subModName);
            }
        }
        subModDropDown.list = subMods.copy();
    }
    function setupModifierUI()
    {
        var tab_group = UI_box.getTab('Modifiers').menu;

        
        for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
            mods.push(playfieldRenderer.modchart.data.modifiers[i][MOD_NAME]);

        if (mods.length == 0)
            mods.push('');

        modifierDropDown = new PsychUIDropDownMenu(25, 50, mods, function(mod:Int, label:String)
        {
            var modName = mods[mod];
            for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
                if (playfieldRenderer.modchart.data.modifiers[i][MOD_NAME] == modName)
                    currentModifier = playfieldRenderer.modchart.data.modifiers[i];

            if (currentModifier != null)
            {
                //trace(currentModifier);
                modNameInputText.text = currentModifier[MOD_NAME];
                modClassInputText.text = currentModifier[MOD_CLASS];
                modTypeInputText.text = currentModifier[MOD_TYPE];
                playfieldStepper.value = currentModifier[MOD_PF];
                if (currentModifier[MOD_LANE] != null)
                    targetLaneStepper.value = currentModifier[MOD_LANE];
            }   
        });

        var refreshModifiers:PsychUIButton = new PsychUIButton(25+modifierDropDown.width+10, modifierDropDown.y, 'Refresh Modifiers', function ()
        {
            updateModList();
        });
        refreshModifiers.resize(145, 28);

        var saveModifier:PsychUIButton = new PsychUIButton(refreshModifiers.x, refreshModifiers.y+refreshModifiers.height+20, 'Save Modifier', function ()
        {
            var alreadyExists = false;
            for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
                if (playfieldRenderer.modchart.data.modifiers[i][MOD_NAME] == modNameInputText.text)
                {
                    playfieldRenderer.modchart.data.modifiers[i] = [modNameInputText.text, modClassInputText.text, 
                        modTypeInputText.text, playfieldStepper.value, targetLaneStepper.value];
                    alreadyExists = true;
                }

            if (!alreadyExists)
            {
                playfieldRenderer.modchart.data.modifiers.push([modNameInputText.text, modClassInputText.text, 
                    modTypeInputText.text, playfieldStepper.value, targetLaneStepper.value]);
            }
            dirtyUpdateModifiers = true;
            updateModList();
            hasUnsavedChanges = true;
        });

        saveModifier.resize(145, 28);
        var removeModifier:PsychUIButton = new PsychUIButton(saveModifier.x, saveModifier.y+saveModifier.height+20, 'Remove Modifier', function ()
        {
            for (i in 0...playfieldRenderer.modchart.data.modifiers.length)
                if (playfieldRenderer.modchart.data.modifiers[i][MOD_NAME] == modNameInputText.text)
                {
                    playfieldRenderer.modchart.data.modifiers.remove(playfieldRenderer.modchart.data.modifiers[i]);
                }
            dirtyUpdateModifiers = true;
            updateModList();
            hasUnsavedChanges = true;
        });
        removeModifier.resize(145, 28);

        modNameInputText = new PsychUIInputText(modifierDropDown.x + 300, modifierDropDown.y, 160, '', 8);
        modClassInputText = new PsychUIInputText(modifierDropDown.x + 500, modifierDropDown.y, 160, '', 8);
        explainText = new FlxText(modifierDropDown.x + 200, modifierDropDown.y + 200, 160, '', 8);
        modTypeInputText = new PsychUIInputText(modifierDropDown.x + 700, modifierDropDown.y, 160, '', 8);
        playfieldStepper = new PsychUINumericStepper(modifierDropDown.x + 900, modifierDropDown.y, 1, -1, -1, 100, 0);
        targetLaneStepper = new PsychUINumericStepper(modifierDropDown.x + 900, modifierDropDown.y+300, 1, -1, -1, 100, 0);



        scrollBlockers.push(modifierDropDown);


        var modClassList:Array<String> = [];
        for (i in 0...modifierList.length)
        {
            modClassList.push(Std.string(modifierList[i]).replace("modchart.zoros.", ""));
        }
            
        var modClassDropDown = new PsychUIDropDownMenu(modClassInputText.x, modClassInputText.y+30, modClassList, function(mod:Int, label:String)
        {
            modClassInputText.text = modClassList[mod];
            if (modClassInputText.text != '')
                explainText.text = ('Current Modifier: ${modClassInputText.text}, Explaination: ' + modifierExplain(modClassInputText.text));
        });
        centerXToObject(modClassInputText, modClassDropDown);
        var modTypeList = ["All", "Player", "Opponent", "Lane"];
        var modTypeDropDown = new PsychUIDropDownMenu(modTypeInputText.x, modClassInputText.y+30, modTypeList, function(mod:Int, label:String)
        {
            modTypeInputText.text = modTypeList[mod];
        });
        centerXToObject(modTypeInputText, modTypeDropDown);
        centerXToObject(modTypeInputText, explainText);

        scrollBlockers.push(modTypeDropDown);
        scrollBlockers.push(modClassDropDown);

        activeModifiersText = new FlxText(50, 180);
        tab_group.add(activeModifiersText);
        

        tab_group.add(modNameInputText);
        tab_group.add(modClassInputText);
        tab_group.add(explainText);
        tab_group.add(modTypeInputText);
        tab_group.add(playfieldStepper);
        tab_group.add(targetLaneStepper);

        tab_group.add(refreshModifiers);
        tab_group.add(saveModifier);
        tab_group.add(removeModifier);

        tab_group.add(makeLabel(modNameInputText, 0, -15, "Modifier Name"));
        tab_group.add(makeLabel(modClassInputText, 0, -15, "Modifier Class"));
        tab_group.add(makeLabel(explainText, 0, -15, "Modifier Explaination:"));
        tab_group.add(makeLabel(modTypeInputText, 0, -15, "Modifier Type"));
        tab_group.add(makeLabel(playfieldStepper, 0, -15, "Playfield (-1 = all)"));
        tab_group.add(makeLabel(targetLaneStepper, 0, -15, "Target Lane (only for Lane mods!)"));
        tab_group.add(makeLabel(playfieldStepper, 0, 15, "Playfield number starts at 0!"));

        tab_group.add(modifierDropDown);
        tab_group.add(modClassDropDown);
        tab_group.add(modTypeDropDown);

    }

    //Thanks to glowsoony for the idea lol
    function modifierExplain(modifiersName:String):String
    {
        var explainString:String = '';

        switch modifiersName
        {
            case 'DrunkXModifier':
		explainString = "Modifier used to do a wave at X poss of the notes and targets";
            case 'DrunkYModifier':
		explainString = "Modifier used to do a wave at Y poss of the notes and targets";
            case 'DrunkZModifier':
		explainString = "Modifier used to do a wave at Z (Far, Close) poss of the notes and targets";
            case 'TipsyXModifier':
		explainString = "Modifier similar to DrunkX but don't affect notes poss";
            case 'TipsyYModifier':
		explainString = "Modifier similar to DrunkY but don't affect notes poss";
            case 'TipsyZModifier':
		explainString = "Modifier similar to DrunkZ but don't affect notes poss";
            case 'ReverseModifier':
		explainString = "Flip the scroll type (Upscroll/Downscroll)";
            case 'SplitModifier':
		explainString = "Flip the scroll type (HalfUpscroll/HalfDownscroll)";
            case 'CrossModifier':
		explainString = "Flip the scroll type (Upscroll/Downscroll/Downscroll/Upscroll)";
            case 'AlternateModifier':
		explainString = "Flip the scroll type (Upscroll/Downscroll/Upscroll/Downscroll)";
            case 'IncomingAngleModifier':
		explainString = "Modifier that changes how notes come to the target (if X and Y aplied it will use Z)";
            case 'RotateModifier': 
		explainString = "Modifier used to rotate the lanes poss between a value aplied with rotatePoint (can be used with Y and X)";
            case 'StrumLineRotateModifier':
		explainString = "Modifier similar to RotateModifier but this one doesn't need a extra value (can be used with Y, X and Z)";
            case 'BumpyModifier':
		explainString = "Modifier used to make notes jump a bit in their own Perspective poss";
            case 'XModifier':
		explainString = "Moves notes and targets X";
            case 'YModifier':
		explainString = "Moves notes and targets Y";
            case 'YDModifier':
        explainString = "Moves notes and targets Y (Automatically reverses in downscroll)";
            case 'ZModifier':
		explainString = "Moves notes and targets Z (Far, Close)";
            case 'ConfusionModifier':
		explainString = "Changes notes and targets angle";
            case 'DizzyModifier':
        explainString = "Changes notes angle making a visual on them";
            case 'ScaleModifier':
		explainString = "Modifier used to make notes and targets bigger or smaller";
            case 'ScaleXModifier':
		explainString = "Modifier used to make notes and targets bigger or smaller (Only in X)";
            case 'ScaleYModifier':
		explainString = "Modifier used to make notes and targets bigger or smaller (Only in Y)";
            case 'SpeedModifier':
		explainString = "Modifier used to make notes be faster or slower";
            case 'StealthModifier':
		explainString = "Modifier used to change notes and targets alpha";
            case 'NoteStealthModifier':
		explainString = "Modifier used to change notes alpha";
            case 'LaneStealthModifier':
		explainString = "Modifier used to change targets alpha";
            case 'InvertModifier':
		explainString = "Modifier used to invert notes and targets X poss (down/left/right/up)";
            case 'FlipModifier':
		explainString = "Modifier used to flip notes and targets X poss (right/up/down/left)";
            case 'MiniModifier':
		explainString = "Modifier similar to ScaleModifier but this one does Z perspective";
            case 'ShrinkModifier':
		explainString = "Modifier used to add a boost of the notes (the more value the less scale it will be at the start)";
            case 'BeatXModifier':
		explainString = "Modifier used to move notes and targets X with a small jump effect";
            case 'BeatYModifier':
		explainString = "Modifier used to move notes and targets Y with a small jump effect";
            case 'BeatZModifier':
		explainString = "Modifier used to move notes and targets Z with a small jump effect";
            case 'BounceXModifier':
		explainString = "Modifier similar to beatX but it only affect notes X with a jump effect";
            case 'BounceYModifier':
		explainString = "Modifier similar to beatY but it only affect notes Y with a jump effect";
            case 'BounceZModifier':
		explainString = "Modifier similar to beatZ but it only affect notes Z with a jump effect";
            case 'EaseCurveModifier':
		explainString = "This enables the EaseModifiers";
            case 'EaseCurveXModifier':
		explainString = "Modifier similar to IncomingAngleMod (X), it will make notes come faster at X poss";
            case 'EaseCurveYModifier':
		explainString = "Modifier similar to IncomingAngleMod (Y), it will make notes come faster at Y poss";
            case 'EaseCurveZModifier':
		explainString = "Modifier similar to IncomingAngleMod (X+Y), it will make notes come faster at Z perspective";
            case 'EaseCurveScaleModifier':
		explainString = "Modifier similar to All easeCurve, it will make notes scale change, usually next to target";
            case 'EaseCurveAngleModifier':
		explainString = "Modifier similar to All easeCurve, it will make notes angle change, usually next to target";
            case 'InvertSineModifier':
		explainString = "Modifier used to do a curve in the notes it will be different for notes (Down and Right / Left and Up)";
            case 'BoostModifier':
		explainString = "Modifier used to make notes come faster to target";
            case 'BrakeModifier':
		explainString = "Modifier used to make notes come slower to target";
            case 'BoomerangModifier':
		explainString = "Modifier used to make notes come in reverse to target";
            case 'WaveingModifier':
		explainString = "Modifier used to make notes come faster and slower to target";
            case 'JumpModifier':
		explainString = "Modifier used to make notes and target jump";
            case 'WaveXModifier':
		explainString = "Modifier similar to drunkX but this one will simulate a true wave in X (don't affect the notes)";
            case 'WaveYModifier':
		explainString = "Modifier similar to drunkY but this one will simulate a true wave in Y (don't affect the notes)";
            case 'WaveZModifier':
		explainString = "Modifier similar to drunkZ but this one will simulate a true wave in Z (don't affect the notes)";
            case 'TimeStopModifier':
		explainString = "Modifier used to stop the notes at the top/bottom part of your screen to make it hard to read";
            case 'StrumAngleModifier':
		explainString = "Modifier combined between strumRotate, Confusion, IncomingAngleY, making a rotation easily";
            case 'JumpTargetModifier':
		explainString = "Modifier similar to jump but only target aplied";
            case 'JumpNotesModifier':
		explainString = "Modifier similar to jump but only notes aplied";
            case 'EaseXModifier':
		explainString = "Modifier used to make notes go left to right on the screen";
            case 'EaseYModifier':
		explainString = "Modifier used to make notes go up to down on the screen";
            case 'EaseZModifier':
		explainString = "Modifier used to make notes go far to near right on the screen";
            case 'HiddenModifier':
        explainString = "Modifier used to make an alpha boost on notes";
            case 'SuddenModifier':
        explainString = "Modifier used to make an alpha brake on notes";
            case 'VanishModifier':
        explainString = "Modifier fushion between sudden and hidden";
            case 'SkewModifier':
        explainString = "Modifier used to make note effects (skew)";
            case 'SkewXModifier':
        explainString = "Modifier based from SkewModifier but only in X";
            case 'SkewYModifier':
        explainString = "Modifier based from SkewModifier but only in Y";
            case 'NotesModifier':
        explainString = "Modifier based from other modifiers but only affects notes and no targets";
            case 'LanesModifier':
        explainString = "Modifier based from other modifiers but only affects targets and no notes";
            case 'StrumsModifier':
        explainString = "Modifier based from other modifiers but affects targets and notes";
            case 'TanDrunkXModifier':
        explainString = "Modifier similar to drunk but uses tan instead of sin in X";
            case 'TanDrunkYModifier':
        explainString = "Modifier similar to drunk but uses tan instead of sin in Y";
            case 'TanDrunkZModifier':
        explainString = "Modifier similar to drunk but uses tan instead of sin in Z";
            case 'TanWaveXModifier':
        explainString = "Modifier similar to wave but uses tan instead of sin in X";
            case 'TanWaveYModifier':
        explainString = "Modifier similar to wave but uses tan instead of sin in Y";
            case 'TanWaveZModifier':
        explainString = "Modifier similar to wave but uses tan instead of sin in Z";
            case 'TwirlModifier':
        explainString = "Modifier that makes the notes incoming rotating in a circle in X";
            case 'RollModifier':
        explainString = "Modifier that makes the notes incoming rotating in a circle in Y";
            case 'BlinkModifier':
        explainString = "Modifier that makes the notes alpha go to 0 and go back to 1 constantly";
            case 'CosecantXModifier':
        explainString = "Modifier similar to TanDrunk but uses cosecant instead of tan in X";
            case 'CosecantYModifier':
        explainString = "Modifier similar to TanDrunk but uses cosecant instead of tan in Y";
            case 'CosecantZModifier':
        explainString = "Modifier similar to TanDrunk but uses cosecant instead of tan in Z";
            case 'TanDrunkAngleModifier':
        explainString = "Modifier similar to TanDrunk but in angle";
            case 'DrunkAngleModifier':
        explainString = "Modifier similar to Drunk but in angle";
            case 'WaveAngleModifier':
        explainString = "Modifier similar to Wave but in angle";
            case 'TanWaveAngleModifier':
        explainString = "Modifier similar to TanWave but in angle";
            case 'ShakyNotesModifier':
        explainString = "Modifier used to make notes shake in their on possition";
            case 'TordnadoModifier':
        explainString = "Modifier similar to invertSine, but notes will do their own path instead";
            case 'ArrowPath':
        explainString = "This modifier its able to make custom paths for the mods so this should be a very helpful tool";
        }

       return explainString;
    }


    function findCorrectModData(data:Array<Dynamic>) //the data is stored at different indexes based on the type (maybe should have kept them the same)
    {
        switch(data[EVENT_TYPE])
        {
            case "ease": 
                return data[EVENT_DATA][EVENT_EASEDATA]; 
            case "set": 
                return data[EVENT_DATA][EVENT_SETDATA];
        }
        return null;
    }
    function setCorrectModData(data:Array<Dynamic>, dataStr:String)
    {
        switch(data[EVENT_TYPE])
        {
            case "ease": 
                data[EVENT_DATA][EVENT_EASEDATA] = dataStr;
            case "set": 
                data[EVENT_DATA][EVENT_SETDATA] = dataStr;
        }
        return data;
    }
    //TODO: fix this shit
    function convertModData(data:Array<Dynamic>, newType:String)
    {
        switch(data[EVENT_TYPE]) //convert stuff over i guess
        {
            case "ease": 
                if (newType == 'set')
                {
                    trace('converting ease to set');
                    var temp:Array<Dynamic> = [newType, [
                        data[EVENT_DATA][EVENT_TIME],
                        data[EVENT_DATA][EVENT_EASEDATA],
                    ], data[EVENT_REPEAT]];
                    data[EVENT_TYPE] = temp[EVENT_TYPE];
                    data[EVENT_DATA] = temp[EVENT_DATA];
                }
            case "set": 
                if (newType == 'ease')
                {
                    trace('converting set to ease');
                    var temp:Array<Dynamic> = [newType, [
                        data[EVENT_DATA][EVENT_TIME],
                        1,
                        "linear",
                        data[EVENT_DATA][EVENT_SETDATA],
                    ], data[EVENT_REPEAT]];
                    trace(temp);
                    data[EVENT_TYPE] = temp[EVENT_TYPE];
                    data[EVENT_DATA] = temp[EVENT_DATA];
                }
        } 
        //trace(data);
        return data;
    }

    function updateEventModData(shitToUpdate:String, isMod:Bool)
    {
        var data = getCurrentEventInData();
        if (data != null)
        {
            var dataStr:String = findCorrectModData(data);
            var dataSplit = dataStr.split(',');
            //the way the data works is it goes "value,mod,value,mod,....." and goes on forever, so it has to deconstruct and reconstruct to edit it and shit

            dataSplit[(getEventModIndex()*2)+(isMod ? 1 : 0)] = shitToUpdate;
            dataStr = stringifyEventModData(dataSplit);
            data = setCorrectModData(data, dataStr);
        }
    }
    function getEventModData(isMod:Bool) : String
    {
        var data = getCurrentEventInData();
        if (data != null)
        {
            var dataStr:String = findCorrectModData(data);
            var dataSplit = dataStr.split(',');
            return dataSplit[(getEventModIndex()*2)+(isMod ? 1 : 0)];
        }
        return "";
    }
    function stringifyEventModData(dataSplit:Array<String>) : String
    {
        var dataStr = "";
        for (i in 0...dataSplit.length)
        {
            dataStr += dataSplit[i];
            if (i < dataSplit.length-1)
                dataStr += ',';
        }
        return dataStr;
    }
    function addNewModData()
    {
        var data = getCurrentEventInData();
        if (data != null)
        {
            var dataStr:String = findCorrectModData(data);
            dataStr += ",,"; //just how it works lol
            data = setCorrectModData(data, dataStr);
        }
        return data;
    }
    function removeModData()
    {
        var data = getCurrentEventInData();
        if (data != null)
        {
            if (selectedEventDataStepper.max > 0) //dont remove if theres only 1
            {
                var dataStr:String = findCorrectModData(data);
                var dataSplit = dataStr.split(',');
                dataSplit.resize(dataSplit.length-2); //remove last 2 things
                dataStr = stringifyEventModData(dataSplit);
                data = setCorrectModData(data, dataStr);
            }
        }
        return data;
    }
    var eventTimeStepper:PsychUINumericStepper;
    var eventModInputText:PsychUIInputText;
    var eventValueInputText:PsychUIInputText;
    var eventDataInputText:PsychUIInputText;
    var eventModifierDropDown:PsychUIDropDownMenu;
    var eventTypeDropDown:PsychUIDropDownMenu;
    var eventEaseInputText:PsychUIInputText;
    var eventTimeInputText:PsychUIInputText;
    var selectedEventDataStepper:PsychUINumericStepper;
    var repeatCheckbox:PsychUICheckBox;
    var repeatBeatGapStepper:PsychUINumericStepper;
    var repeatCountStepper:PsychUINumericStepper;
    var easeDropDown:PsychUIDropDownMenu;
    var subModDropDown:PsychUIDropDownMenu;
    var builtInModDropDown:PsychUIDropDownMenu;
    var stackedEventStepper:PsychUINumericStepper;
    function setupEventUI()
    {
        var tab_group = UI_box.getTab('Events').menu;

        eventTimeStepper = new PsychUINumericStepper(850, 50, 0.25, 0, -9999, 9999, 3);
        eventTimeStepper.name = "eventTime";


        repeatCheckbox = new PsychUICheckBox(950, 50, "Repeat Event?", 100);
        repeatCheckbox.checked = false;
        repeatCheckbox.onClick = function()
        {
            var data = getCurrentEventInData();
            if (data != null)
            {
                data[EVENT_REPEAT][EVENT_REPEATBOOL] = repeatCheckbox.checked;
                highlightedEvent = data;
                dirtyUpdateEvents = true;
                hasUnsavedChanges = true;
            }
        }
        repeatBeatGapStepper = new PsychUINumericStepper(950, 100, 0.25, 0, 0, 9999, 3);
        repeatBeatGapStepper.name = 'repeatBeatGap';
        repeatCountStepper = new PsychUINumericStepper(950, 150, 1, 1, 1, 9999, 3);
        repeatCountStepper.name = 'repeatCount';
        centerXToObject(repeatCheckbox, repeatBeatGapStepper);
        centerXToObject(repeatCheckbox, repeatCountStepper);

        eventModInputText = new PsychUIInputText(25, 50, 160, '', 8);
        eventModInputText.onChange = function(str:String, str2:String)
        {
            updateEventModData(eventModInputText.text, true);
            var data = getCurrentEventInData();
            if (data != null)
            {
                highlightedEvent = data; 
                eventDataInputText.text = Std.string(findCorrectModData(highlightedEvent));
                dirtyUpdateEvents = true;
                hasUnsavedChanges = true;
            }
        };
        eventValueInputText = new PsychUIInputText(25 + 200, 50, 160, '', 8);
        eventValueInputText.onChange = function(str:String, str2:String)
        {
            updateEventModData(eventValueInputText.text, false);
            var data = getCurrentEventInData();
            if (data != null)
            {
                highlightedEvent = data; 
                eventDataInputText.text = Std.string(findCorrectModData(highlightedEvent));
                dirtyUpdateEvents = true;
                hasUnsavedChanges = true;
            }
        };

        selectedEventDataStepper = new PsychUINumericStepper(25 + 400, 50, 1, 0, 0, 0, 0);
        selectedEventDataStepper.name = "selectedEventMod";        

        stackedEventStepper = new PsychUINumericStepper(25 + 400, 200, 1, 0, 0, 0, 0);
        stackedEventStepper.name = "stackedEvent";    

        var addStacked:PsychUIButton = new PsychUIButton(stackedEventStepper.x, stackedEventStepper.y+30, 'Add', function ()
        {
            var data = getCurrentEventInData();
            if (data != null)
            {
                var event = addNewEvent(data[EVENT_DATA][EVENT_TIME]);
                highlightedEvent = event;
                onSelectEvent();
                updateEventSprites();
                dirtyUpdateEvents = true;
            } 
        });
        centerXToObject(stackedEventStepper, addStacked);

        eventTypeDropDown = new PsychUIDropDownMenu(25 + 500, 50, eventTypes, function(mod:Int, label:String)
        {
            var et = eventTypes[mod];
            trace(et);
            var data = getCurrentEventInData();
            if (data != null)
            {
                //if (data[EVENT_TYPE] != et)
                data = convertModData(data, et);
                highlightedEvent = data;
                trace(highlightedEvent);
            }
            eventEaseInputText.alpha = 1;
            eventTimeInputText.alpha = 1;
            if (et != 'ease')
            {
                eventEaseInputText.alpha = 0.5;
                eventTimeInputText.alpha = 0.5;
            }
            dirtyUpdateEvents = true;
            hasUnsavedChanges = true;
        });
        eventEaseInputText = new PsychUIInputText(25 + 650, 50+100, 160, '', 8);
        eventTimeInputText = new PsychUIInputText(25 + 650, 50, 160, '', 8);
        eventEaseInputText.onChange = function(str:String, str2:String)
        {
            var data = getCurrentEventInData();
            if (data != null)
            {
                if (data[EVENT_TYPE] == 'ease')
                    data[EVENT_DATA][EVENT_EASE] = eventEaseInputText.text;
            }
            dirtyUpdateEvents = true;
            hasUnsavedChanges = true;
        }
        eventTimeInputText.onChange = function(str:String, str2:String)
        {
            var data = getCurrentEventInData();
            if (data != null)
            {
                if (data[EVENT_TYPE] == 'ease')
                    data[EVENT_DATA][EVENT_EASETIME] = eventTimeInputText.text;
            }
            dirtyUpdateEvents = true;
            hasUnsavedChanges = true;
        }

        easeDropDown = new PsychUIDropDownMenu(25, eventEaseInputText.y+30, easeList, function(ease:Int, label:String)
        {
            var easeStr = easeList[ease];
            eventEaseInputText.text = easeStr;
            eventEaseInputText.onChange("", ""); //make sure it updates
            hasUnsavedChanges = true;
        });
        centerXToObject(eventEaseInputText, easeDropDown);


        eventModifierDropDown = new PsychUIDropDownMenu(25, 50+20, mods, function(mod:Int, label:String)
        {
            var modName = mods[mod];
            eventModInputText.text = modName;
            updateSubModList(modName);
            eventModInputText.onChange("", ""); //make sure it updates
            hasUnsavedChanges = true;
        });
        centerXToObject(eventModInputText, eventModifierDropDown);
        
        subModDropDown = new PsychUIDropDownMenu(25, 50+80, subMods, function(mod:Int, label:String)
        {
            var modName = subMods[mod];
            var splitShit = eventModInputText.text.split(":"); //use to get the normal mod

            if (modName == "")
            {
                eventModInputText.text = splitShit[0]; //remove the sub mod
            }
            else 
            {
                eventModInputText.text = splitShit[0] + ":" + modName;
            }
            
            eventModInputText.onChange("", ""); //make sure it updates
            hasUnsavedChanges = true;
        });
        centerXToObject(eventModInputText, subModDropDown);

        eventDataInputText = new PsychUIInputText(25, 300, 300, '', 8);
        //eventDataInputText.resize(300, 300);
        eventDataInputText.onChange = function(str:String, str2:String)
        {
            var data = getCurrentEventInData();
            if (data != null)
            {
                setCorrectModData(data, eventDataInputText.text);
                highlightedEvent = data; 
                dirtyUpdateEvents = true;
                hasUnsavedChanges = true;
            }
        };

        var add:PsychUIButton = new PsychUIButton(0, selectedEventDataStepper.y+30, 'Add', function ()
        {
            var data = addNewModData();
            if (data != null)
            {
                highlightedEvent = data; 
                updateSelectedEventDataStepper();
                eventDataInputText.text = Std.string(findCorrectModData(highlightedEvent));
                eventModInputText.text = getEventModData(true);
                eventValueInputText.text = getEventModData(false);
                dirtyUpdateEvents = true;
                hasUnsavedChanges = true;
            }
        });
        var remove:PsychUIButton = new PsychUIButton(0, selectedEventDataStepper.y+50, 'Remove', function ()
        {
            var data = removeModData();
            if (data != null)
            {
                highlightedEvent = data; 
                updateSelectedEventDataStepper();
                eventDataInputText.text = Std.string(findCorrectModData(highlightedEvent));
                eventModInputText.text = getEventModData(true);
                eventValueInputText.text = getEventModData(false);
                dirtyUpdateEvents = true;
                hasUnsavedChanges = true;
            }
        });
        centerXToObject(selectedEventDataStepper, add);
        centerXToObject(selectedEventDataStepper, remove);
        tab_group.add(add);
        tab_group.add(remove);





        scrollBlockers.push(eventModifierDropDown);
        scrollBlockers.push(eventTypeDropDown);
        scrollBlockers.push(subModDropDown);
        scrollBlockers.push(easeDropDown);

        addUI(tab_group, "addStacked", addStacked, 'Add New Stacked Event', 'Adds a new stacked event and duplicates the current one.');

        addUI(tab_group, "eventDataInputText", eventDataInputText, 'Raw Event Data', 'The raw data used in the event, you wont really need to use this.');
        addUI(tab_group, "stackedEventStepper", stackedEventStepper, 'Stacked Event Stepper', 'Allows you to find/switch to stacked events.');
        tab_group.add(makeLabel(stackedEventStepper, 0, -15, "Stacked Events Index"));

        addUI(tab_group, "eventValueInputText", eventValueInputText, 'Event Value', 'The value that the modifier will change to.');
        addUI(tab_group, "eventModInputText", eventModInputText, 'Event Modifier', 'The name of the modifier used in the event.');

        addUI(tab_group, "repeatBeatGapStepper", repeatBeatGapStepper, 'Repeat Beat Gap', 'The amount of beats in between each repeat.');
        addUI(tab_group, "repeatCheckbox", repeatCheckbox, 'Repeat', 'Check the box if you want the event to repeat.');
        addUI(tab_group, "repeatCountStepper", repeatCountStepper, 'Repeat Count', 'How many times the event will repeat.');
        tab_group.add(makeLabel(repeatBeatGapStepper, 0, -30, "How many beats in between\neach repeat?"));
        tab_group.add(makeLabel(repeatCountStepper, 0, -15, "How many times to repeat?"));

        addUI(tab_group, "eventEaseInputText", eventEaseInputText, 'Event Ease', 'The easing function used by the event (only for "ease" type).');
        addUI(tab_group, "eventTimeInputText", eventTimeInputText, 'Event Ease Time', 'How long the tween takes to finish in beats (only for "ease" type).');
        tab_group.add(makeLabel(eventEaseInputText, 0, -15, "Event Ease"));
        tab_group.add(makeLabel(eventTimeInputText, 0, -15, "Event Ease Time (in Beats)"));
        tab_group.add(makeLabel(eventTypeDropDown, 0, -15, "Event Type"));

        addUI(tab_group, "eventTimeStepper", eventTimeStepper, 'Event Time', 'The beat that the event occurs on.');
        addUI(tab_group, "selectedEventDataStepper", selectedEventDataStepper, 'Selected Event', 'Which modifier event is selected within the event.');
        tab_group.add(makeLabel(selectedEventDataStepper, 0, -15, "Selected Data Index"));
        tab_group.add(makeLabel(eventDataInputText, 0, -15, "Raw Event Data"));
        tab_group.add(makeLabel(eventValueInputText, 0, -15, "Event Value"));
        tab_group.add(makeLabel(eventModInputText, 0, -15, "Event Mod"));
        tab_group.add(makeLabel(subModDropDown, 0, -15, "Sub Mods"));

        addUI(tab_group, "subModDropDown", subModDropDown, 'Sub Mods', 'Drop down for sub mods on the currently selected modifier, not all mods have them.');
        addUI(tab_group, "eventModifierDropDown", eventModifierDropDown, 'Stored Modifiers', 'Drop down for stored modifiers.');
        addUI(tab_group, "eventTypeDropDown", eventTypeDropDown, 'Event Type', 'Drop down to swtich the event type, currently there is only "set" and "ease", "set" makes the event happen instantly, and "ease" has a time and an ease function to smoothly change the modifiers.');
        addUI(tab_group, "easeDropDown", easeDropDown, 'Eases', 'Drop down that stores all the built-in easing functions.');

    }
    function getCurrentEventInData() //find stored data to match with highlighted event
    {
        if (highlightedEvent == null)
            return null;
        for (i in 0...playfieldRenderer.modchart.data.events.length)
        {
            if (playfieldRenderer.modchart.data.events[i] == highlightedEvent)
            {
                return playfieldRenderer.modchart.data.events[i];
            }
        }

        return null;
    }
    function getMaxEventModDataLength() //used for the stepper so it doesnt go over max and break something
    {
        var data = getCurrentEventInData();
        if (data != null)
        {
            var dataStr:String = findCorrectModData(data);
            var dataSplit = dataStr.split(',');
            return Math.floor((dataSplit.length/2)-1);
        }
        return 0;
    }
    function updateSelectedEventDataStepper() //update the stepper
    {
        selectedEventDataStepper.max = getMaxEventModDataLength();
        if (selectedEventDataStepper.value > selectedEventDataStepper.max)
            selectedEventDataStepper.value = 0;
    }
    function updateStackedEventDataStepper() //update the stepper
    {
        stackedEventStepper.max = stackedHighlightedEvents.length-1;
        stackedEventStepper.value = stackedEventStepper.max; //when you select an event, if theres stacked events it should be the one at the end of the list so just set it to the end
    }
    function getEventModIndex() { return Math.floor(selectedEventDataStepper.value); }
    var eventTypes:Array<String> = ["ease", "set"];
    function onSelectEvent(fromStackedEventStepper = false)
    {
        //update texts and stuff
        updateSelectedEventDataStepper();
        eventTimeStepper.value = Std.parseFloat(highlightedEvent[EVENT_DATA][EVENT_TIME]);
        eventDataInputText.text = Std.string(findCorrectModData(highlightedEvent));

        eventEaseInputText.alpha = 0.5;
        eventTimeInputText.alpha = 0.5;
        if (highlightedEvent[EVENT_TYPE] == 'ease')
        {
            eventEaseInputText.alpha = 1;
            eventTimeInputText.alpha = 1;
            eventEaseInputText.text = highlightedEvent[EVENT_DATA][EVENT_EASE];
            eventTimeInputText.text = highlightedEvent[EVENT_DATA][EVENT_EASETIME];
        }
        eventTypeDropDown.selectedLabel = highlightedEvent[EVENT_TYPE];
        eventModInputText.text = getEventModData(true);
        eventValueInputText.text = getEventModData(false);
        repeatBeatGapStepper.value = highlightedEvent[EVENT_REPEAT][EVENT_REPEATBEATGAP];
        repeatCountStepper.value = highlightedEvent[EVENT_REPEAT][EVENT_REPEATCOUNT];
        repeatCheckbox.checked = highlightedEvent[EVENT_REPEAT][EVENT_REPEATBOOL];
        if (!fromStackedEventStepper)
            stackedEventStepper.value = 0;
        dirtyUpdateEvents = true;
    }

    public function UIEvent(id:String, sender:Dynamic):Void
    {
        if (id == PsychUINumericStepper.CHANGE_EVENT && (sender is PsychUINumericStepper))
        {
            var nums:PsychUINumericStepper = cast sender;
            var wname = nums.name;
            switch(wname)
            {
                case "eventTime":
                    var event = getCurrentEventInData();
                    if (event != null) {
                        event[EVENT_DATA][EVENT_TIME] = nums.value;
                        dirtyUpdateEvents = true;
                        hasUnsavedChanges = true;
                    }
                case "selectedEventMod": //stupid steppers which dont have normal callbacks
                    if (highlightedEvent != null)
                    {
                        eventDataInputText.text = Std.string(findCorrectModData(highlightedEvent));
                        eventModInputText.text = getEventModData(true);
                        eventValueInputText.text = getEventModData(false);
                    }
                case "repeatBeatGap":
                    var data = getCurrentEventInData();
                    if (data != null)
                    {
                        data[EVENT_REPEAT][EVENT_REPEATBEATGAP] = repeatBeatGapStepper.value;
                        highlightedEvent = data;
                        hasUnsavedChanges = true;
                        dirtyUpdateEvents = true;
                    }
                case "repeatCount": 
                    var data = getCurrentEventInData();
                    if (data != null)
                    {
                        data[EVENT_REPEAT][EVENT_REPEATCOUNT] = repeatCountStepper.value;
                        highlightedEvent = data;
                        hasUnsavedChanges = true;
                        dirtyUpdateEvents = true;
                    }
                case "stackedEvent": 
                    if (highlightedEvent != null)
                    {
                        //trace(stackedHighlightedEvents);
                        highlightedEvent = stackedHighlightedEvents[Std.int(stackedEventStepper.value)];
                        onSelectEvent(true);
                    }
            }
        }
    }
    
    var playfieldCountStepper:PsychUINumericStepper;
    function setupPlayfieldUI()
    {
        var tab_group = UI_box.getTab('Playfields').menu;

        playfieldCountStepper = new PsychUINumericStepper(25, 50, 1, 1, 1, 16, 0);
        playfieldCountStepper.value = playfieldRenderer.modchart.data.playfields;
        
        tab_group.add(playfieldCountStepper);
        tab_group.add(makeLabel(playfieldCountStepper, 0, -15, "Playfield Count"));
        tab_group.add(makeLabel(playfieldCountStepper, 55, 25, "Don't add too many or the game will lag!!!"));

    }
    var sliderRate:PsychUISlider;
    var songSlider:PsychUISlider;
    function setupEditorUI()
    {
        var tab_group = UI_box.getTab('Editor').menu;

        sliderRate = new PsychUISlider(20, 120, function(value:Float) {
            playbackSpeed = value;
            dirtyUpdateEvents = true;
        }, playbackSpeed, 0.1, 3, 250);
        sliderRate.label = 'Playback Rate';

        songSlider = new PsychUISlider(20, 200, function(value:Float) {
            inst.time = value;
            if (vocals != null) vocals.time = value;
            if (opponentVocals != null) opponentVocals.time = value;
            Conductor.songPosition = value;
            dirtyUpdateEvents = true;
            dirtyUpdateNotes = true;
        }, 0, 0, Math.max(1, inst.length), 250);
        songSlider.label = 'Song Time';
        songSlider.valueText.visible = false;
        songSlider.maxText.visible = false;
        songSlider.minText.visible = false;

        var check_mute_inst = new PsychUICheckBox(10, 20, "Mute Instrumental (in editor)", 165);
		check_mute_inst.checked = false;
		check_mute_inst.onClick = function()
		{
			var vol:Float = 1;

			if (check_mute_inst.checked)
				vol = 0;

			inst.volume = vol;
		};
        var check_mute_vocals = new PsychUICheckBox(check_mute_inst.x + 180, check_mute_inst.y, "Mute Main Vocals (in editor)", 160);
		check_mute_vocals.checked = false;
		check_mute_vocals.onClick = function()
		{
			var vol:Float = 1;
			if (check_mute_vocals.checked)
				vol = 0;

			if (vocals != null) vocals.volume = vol;
		};
        #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3")
        var check_mute_opponent_vocals = new PsychUICheckBox(check_mute_inst.x + 180, check_mute_inst.y + 40, "Mute Opp. Vocals (in editor)", 160);
		check_mute_opponent_vocals.checked = false;
		check_mute_opponent_vocals.onClick = function()
		{
			var vol:Float = 1;
			if (check_mute_opponent_vocals.checked)
				vol = 0;

			if (opponentVocals != null) opponentVocals.volume = vol;
		};
        #end


        var resetSpeed:PsychUIButton = new PsychUIButton(sliderRate.x+300, sliderRate.y, 'Reset', function ()
        {
            playbackSpeed = 1.0;
        });

        var songName = new PsychUIInputText(20, 370, 180, PlayState.SONG.song, 8);
        var chartNames:Array<String> = [];
        var detectedSong = '';
        var chartDropDown = new PsychUIDropDownMenu(320, 370, ['Auto'], function(_, _) {}, 150);
        scrollBlockers.push(chartDropDown);
        var findCharts = function():Void {
            detectedSong = Paths.formatToSongPath(songName.text.trim());
            chartNames = SongCharts.discover(detectedSong);
            chartDropDown.list = chartNames.length > 0 ? [for (chart in chartNames) SongCharts.label(detectedSong, chart)] : ['No charts'];
            chartDropDown.selectedIndex = 0;
            editorMessage = chartNames.length > 0 ? 'Charts found: ' + chartNames.length : 'No charts found for ' + detectedSong;
        };
        songName.onChange = function(_, _) {
            detectedSong = '';
            chartNames = [];
            chartDropDown.list = ['Auto'];
            chartDropDown.selectedIndex = 0;
        };
        var findButton = new PsychUIButton(210, 370, 'Find Charts', findCharts, 100);
        var loadSong = new PsychUIButton(480, 370, 'Load Song', function() {
            var changeSong = function() {
                var previousSong = PlayState.SONG;
                var previousChartPath = Song.chartPath;
                var previousSongName = Song.loadedSongName;
                var previousFormat = Song.lastDetectedSourceFormat;
                try {
                    var name = Paths.formatToSongPath(songName.text.trim());
                    if (name.length == 0) { editorMessage = 'Enter a song name.'; return; }
                    if (name != detectedSong || chartNames.length == 0) findCharts();
                    if (chartNames.length == 0) throw 'No chart found for ' + name;
                    var index = chartDropDown.selectedIndex;
                    if (index < 0 || index >= chartNames.length) index = 0;
                    var loaded = Song.loadFromJson(chartNames[index], name);
                    if (loaded == null) throw 'Chart not found';
                    PlayState.SONG = loaded;
                    MusicBeatState.switchStateFactory(() -> new ModchartEditorState(), ModchartEditorState);
                } catch (error:Dynamic) {
                    PlayState.SONG = previousSong;
                    Song.chartPath = previousChartPath;
                    Song.loadedSongName = previousSongName;
                    Song.lastDetectedSourceFormat = previousFormat;
                    editorMessage = 'Could not load chart: ' + Std.string(error);
                }
            };
            if (hasUnsavedChanges) { persistentUpdate = false; openSubState(new ModchartEditorExitSubstate(changeSong)); }
            else changeSong();
        }, 95);
        var importChart = new PsychUIButton(585, 370, 'Import Chart', function() {
            var importAction = function() browseChart();
            if (hasUnsavedChanges) { persistentUpdate = false; openSubState(new ModchartEditorExitSubstate(importAction)); }
            else importAction();
        }, 110);
        tab_group.add(songName);
        tab_group.add(findButton);
        tab_group.add(chartDropDown);
        tab_group.add(loadSong);
        tab_group.add(importChart);
        tab_group.add(new FlxText(20, 350, 800, 'Song name only; find charts to choose a difficulty, or import a chart JSON.', 8));
        var importJson = new PsychUIButton(140, 300, 'Import Modchart', function() {
            var importAction = function() browseModchart();
            if (hasUnsavedChanges) { persistentUpdate = false; openSubState(new ModchartEditorExitSubstate(importAction)); }
            else importAction();
        });
        tab_group.add(importJson);

        var saveJson:PsychUIButton = new PsychUIButton(20, 300, 'Save Modchart', function ()
        {
            saveModchartJson();
        });
        saveJson.resize(105, 24);
        importJson.resize(125, 24);
        addUI(tab_group, "saveJson", saveJson, 'Save Modchart', 'Saves the modchart to a .json file which can be stored and loaded later.');
        //tab_group.addAsset(saveJson, "saveJson");
		tab_group.add(sliderRate);
        addUI(tab_group, "resetSpeed", resetSpeed, 'Reset Speed', 'Resets playback speed to 1.');
        tab_group.add(songSlider);

        tab_group.add(check_mute_inst);
        tab_group.add(check_mute_vocals);
        #if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7.3") tab_group.add(check_mute_opponent_vocals); #end


    }

    function addUI(tab_group:FlxSpriteGroup, name:String, ui:FlxSprite, title:String = "", body:String = "")
    {
        tab_group.add(ui);
    }
    function centerXToObject(obj1:FlxSprite, obj2:FlxSprite) //snap second obj to first
    {
        obj2.x = obj1.x + (obj1.width/2) - (obj2.width/2);
    }
    function makeLabel(obj:FlxSprite, offsetX:Float, offsetY:Float, textStr:String)
    {
        var text = new FlxText(0, obj.y+offsetY, 0, textStr);
        centerXToObject(obj, text);
        text.x += offsetX;
        return text;
    }


    var chartImportFile:FileReference;
    function browseChart():Void
    {
        chartImportFile = new FileReference();
        chartImportFile.addEventListener(Event.SELECT, function(_) chartImportFile.load());
        chartImportFile.addEventListener(Event.COMPLETE, function(_) {
            var previousSong = PlayState.SONG;
            var previousFormat = Song.lastDetectedSourceFormat;
            try {
                var song = SongCharts.parseChart(chartImportFile.data.toString(), chartImportFile.name);
                states.editors.content.ChartEditorTiming.ensureSongBasics(song);
                PlayState.SONG = song;
                MusicBeatState.switchStateFactory(() -> new ModchartEditorState(), ModchartEditorState);
            } catch (error:Dynamic) {
                PlayState.SONG = previousSong;
                Song.lastDetectedSourceFormat = previousFormat;
                editorMessage = 'Could not import chart: ' + Std.string(error);
            }
            chartImportFile = null;
        });
        chartImportFile.addEventListener(Event.CANCEL, function(_) chartImportFile = null);
        chartImportFile.addEventListener(IOErrorEvent.IO_ERROR, function(_) {
            chartImportFile = null;
            editorMessage = 'Could not read the chart file.';
        });
        chartImportFile.browse([new openfl.net.FileFilter('Song chart JSON', '*.json')]);
    }

    var importFile:FileReference;
    function browseModchart():Void
    {
        importFile = new FileReference();
        importFile.addEventListener(Event.SELECT, function(_) importFile.load());
        importFile.addEventListener(Event.COMPLETE, function(_) {
            try {
                var text = importFile.data.toString();
                if (!ModchartFile.isToolsFormat(text)) throw 'Not a Modcharting Tools JSON';
                var data:ModchartJson = cast Json.parse(Paths.stripBOM(text));
                if (data.playfields < 1 || data.playfields > 16) throw 'Playfields must be between 1 and 16';
                for (modifier in data.modifiers)
                    if (!Std.isOfType(modifier, Array) || modifier.length < 2) throw 'Invalid modifier entry';
                for (event in data.events)
                    if (!Std.isOfType(event, Array) || event.length < 2 || !Std.isOfType(event[1], Array)) throw 'Invalid event entry';
                playfieldRenderer.modchart.data = data;
                normalizeEvents();
                playfieldCountStepper.value = data.playfields;
                playfieldRenderer.modchart.loadPlayfields();
                playfieldRenderer.modchart.loadModifiers();
                playfieldRenderer.modchart.loadEvents();
                updateModList();
                updateEventSprites();
                dirtyUpdateEvents = true;
                hasUnsavedChanges = false;
                editorMessage = 'Modchart JSON imported.';
            } catch (error:Dynamic) editorMessage = 'Import failed: ' + Std.string(error);
            importFile = null;
        });
        importFile.addEventListener(Event.CANCEL, function(_) importFile = null);
        importFile.browse([new openfl.net.FileFilter('Modchart JSON', '*.json')]);
    }

    function normalizeEvents():Void
    {
        for (event in playfieldRenderer.modchart.data.events)
            if (event != null && event.length >= 2 && (event.length < 3 || event[2] == null)) event[2] = [false, 1, 0];
    }

    var _file:FileReference;
    public function saveModchartJson() : Void
    {
        var data:String = Json.stringify(playfieldRenderer.modchart.data, null, "\t");
        //data = data.replace("\n", "");
        //data = data.replace(" ", "");
        #if sys
        //sys.io.File.saveContent("modchart.json", data.trim()); 
		if ((data != null) && (data.length > 0))
        {
            _file = new FileReference();
            _file.addEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
            _file.addEventListener(openfl.events.Event.CANCEL, onSaveCancel);
            _file.addEventListener(IOErrorEvent.IO_ERROR, onSaveError);
            _file.save(data.trim(), "modchart.json");
        }
        #end

    }
    function onSaveComplete(_):Void
    {
        hasUnsavedChanges = false;
        _file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
        _file.removeEventListener(openfl.events.Event.CANCEL, onSaveCancel);
        _file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
        _file = null;
    }

    /**
     * Called when the save file dialog is cancelled.
     */
    function onSaveCancel(_):Void
    {
        _file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
        _file.removeEventListener(openfl.events.Event.CANCEL, onSaveCancel);
        _file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
        _file = null;
    }

    /**
     * Called if there is an error while saving the gameplay recording.
     */
    function onSaveError(_):Void
    {
        _file.removeEventListener(#if desktop Event.SELECT #else Event.COMPLETE #end, onSaveComplete);
        _file.removeEventListener(openfl.events.Event.CANCEL, onSaveCancel);
        _file.removeEventListener(IOErrorEvent.IO_ERROR, onSaveError);
        _file = null;
    }   
}
class ModchartEditorExitSubstate extends MusicBeatSubstate
{
    var exitFunc:Void->Void;
    override public function new(funcOnExit:Void->Void)
    {
        exitFunc = funcOnExit;
        super();
    }
    
    override public function create()
    {
        super.create();

        var bg:FlxSprite = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, FlxColor.BLACK);
		bg.alpha = 0;
		bg.scrollFactor.set();
		add(bg);
        FlxTween.tween(bg, {alpha: 0.6}, 0.4, {ease: FlxEase.quartInOut});


        var warning:FlxText = new FlxText(0, 0, 0, 'You have unsaved changes!\nAre you sure you want to exit?', 48);
        warning.alignment = CENTER;
        warning.screenCenter();
        warning.y -= 150;
        add(warning);

        var goBackButton:PsychUIButton = new PsychUIButton(0, 500, 'Go Back', function()
        {
            close();
        });
        goBackButton.resize(200, 50);
        goBackButton.text.size = 12;
        goBackButton.x = (FlxG.width*0.3)-(goBackButton.width*0.5);
        add(goBackButton);
        
        var exit:PsychUIButton = new PsychUIButton(0, 500, 'Exit without saving', function()
        {
            close();
            exitFunc();
        });
        exit.resize(200, 50);
        exit.text.size = 12;
        
        exit.x = (FlxG.width*0.7)-(exit.width*0.5);
        add(exit);

        cameras = [FlxG.cameras.list[FlxG.cameras.list.length-1]];
    }
}
#end
