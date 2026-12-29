package modchart.zoros;

import modchart.zoros.tweens.BezierPathTween;
import modchart.zoros.tweens.BezierPathNumTween;
import flixel.util.FlxTimer.FlxTimerManager;
import flixel.math.FlxMath;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import flixel.graphics.FlxGraphic;
import flixel.util.FlxColor;
import flixel.FlxStrip;
import flixel.graphics.tile.FlxDrawTrianglesItem.DrawData;
import openfl.geom.Vector3D;
import flixel.util.FlxSpriteUtil;
import flixel.graphics.frames.FlxFrame;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.FlxSprite;

import flixel.FlxG;
import modchart.zoros.Modifier;
import modchart.zoros.TweenManager;
import flixel.system.FlxAssets.FlxShader;
import modchart.zoros.TweenManager;

#if LEATHER
import states.PlayState;
import game.Note;
import game.StrumNote;
import game.Conductor;
#elseif (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")
import states.PlayState;
import objects.Note;
import objects.StrumNote;
#else
import PlayState;
import Note;
import StrumNote;
#end

using StringTools;

//a few todos im gonna leave here:

//setup quaternions for everything else (incoming angles and the rotate mod)
//do add and remove buttons on stacked events in editor
//fix switching event type in editor so you can actually do set events
//finish setting up tooltips in editor
//start documenting more stuff idk

typedef StrumNoteType = 
#if (PLUS_ZORO_PSYCH || LEATHER) StrumNote
#elseif KADE StaticArrow
#elseif FOREVER_LEGACY UIStaticArrow
#elseif ANDROMEDA Receptor
#else FlxSprite #end;

class PlayfieldRenderer extends FlxSprite //extending flxsprite just so i can edit draw
{
    var previousStrumVisible:Bool;
    var previousNotesVisible:Bool;
    var ready:Bool = false;
    public var strumGroup:FlxTypedGroup<StrumNoteType>;
    public var notes:FlxTypedGroup<Note>;
    public var instance:states.PlayState;
    public var playStateInstance:PlayState;
    public var playfields:Array<Playfield> = []; //adding an extra playfield will add 1 for each player

    public var eventManager:ModchartEventManager;
    public var modifierTable:ModTable;
    public var tweenManager:TweenManager = null;
    public var timerManager:FlxTimerManager = null;

    public var modchart:ModchartFile;
    public var inEditor:Bool = false;
    public var editorPaused:Bool = false;

    public var speed:Float = 1.0;

    public var modifiers(get, default):Map<String, Modifier>;

    private function get_modifiers() : Map<String, Modifier>
    {
        return modifierTable.modifiers; //back compat with lua modcharts
    }


    public function new(strumGroup:FlxTypedGroup<StrumNoteType>, notes:FlxTypedGroup<Note>,instance:states.PlayState) 
    {
        super(0,0);
        this.strumGroup = strumGroup;
        this.notes = notes;
        this.instance = instance;
        if (Std.isOfType(instance, PlayState))
            playStateInstance = cast instance; //so it just casts once

        previousStrumVisible = strumGroup.visible;
        previousNotesVisible = notes.visible;
        strumGroup.visible = false;
        notes.visible = false;

        //fix stupid crash because the renderer in playstate is still technically null at this point and its needed for json loading
        instance.playfieldRenderer = this;

        tweenManager = new TweenManager();
        timerManager = new FlxTimerManager();
        eventManager = new ModchartEventManager(this);
        modifierTable = new ModTable(instance, this);
        addNewPlayfield(0,0,0);
        modchart = new ModchartFile(this);
        if (strumGroup.length > 0) onStrumsReady();
        ZoroRuntime.flush();
    }

    public function onStrumsReady():Void {
        if (strumGroup == null || strumGroup.length == 0 || instance == null) return;
        NoteMovement.getDefaultStrumPos(instance);
        modifierTable.reconstructTable();
        ready = true;
    }


    public function addNewPlayfield(?x:Float = 0, ?y:Float = 0, ?z:Float = 0, ?alpha:Float = 1)
    {
        playfields.push(new Playfield(x,y,z,alpha));
    }

    override function update(elapsed:Float) 
    {
        try {
            eventManager.update(elapsed);
            tweenManager.update(elapsed); //should be automatically paused when you pause in game
            timerManager.update(elapsed);
            if (ready) ZoroRuntime.reportStarted(instance, this);
        } catch(e) {
            disableAfterError(e);
        }
        super.update(elapsed);
    }


    override public function draw()
    {
        if (alpha == 0 || !visible || !ready)
            return;

        strumGroup.cameras = this.cameras;
        notes.cameras = this.cameras;
        
        try {
            drawStuff(getNotePositions());
        } catch(e) {
            disableAfterError(e);
        }
        //draw notes to screen
    }


    function disableAfterError(error:Dynamic):Void {
        trace('[Zoro] Disabling the renderer after an error: $error');
        if (strumGroup != null) strumGroup.visible = previousStrumVisible;
        if (notes != null) notes.visible = previousNotesVisible;
        active = false;
        visible = false;
        if (instance != null && !inEditor) instance.addTextToDebug('Zoro modchart: ' + Std.string(error), flixel.util.FlxColor.RED);
    }

    private function addDataToStrum(strumData:NotePositionData, strum:StrumNoteType)
    {
        strum.x = strumData.x;
        strum.y = strumData.y;
        //Add Z to your strumNoteType if you want it youself!
        //strum.z = strumData.z;
        strum.angle = strumData.angle;
        strum.alpha = strumData.alpha;
        strum.scale.x = strumData.scaleX;
        strum.scale.y = strumData.scaleY;
        strum.skew.x = strumData.skewX;
        strum.skew.y = strumData.skewY;
    }

    private function getDataForStrum(i:Int, pf:Int)
    {
        var strumX = NoteMovement.defaultStrumX[i];
        var strumY = NoteMovement.defaultStrumY[i];
        var strumZ = 0;
        var strumScaleX = NoteMovement.defaultScale[i];
        var strumScaleY = NoteMovement.defaultScale[i];
        var strumSkewX = NoteMovement.defaultSkewX[i];
        var strumSkewY = NoteMovement.defaultSkewY[i];
        if (ModchartUtil.getIsPixelStage(instance))
        {
            //work on pixel stages
            strumScaleX = 1*PlayState.daPixelZoom;
            strumScaleY = 1*PlayState.daPixelZoom;
        }
        var strumData:NotePositionData = NotePositionData.get();
        strumData.setupStrum(strumX, strumY, strumZ, i, strumScaleX, strumScaleY, strumSkewX, strumSkewY, pf);
        playfields[pf].applyOffsets(strumData);
        modifierTable.applyStrumMods(strumData, i, pf);
        return strumData;
    }

   

    private function addDataToNote(noteData:NotePositionData, daNote:Note)
    {
        daNote.x = noteData.x;
        daNote.y = noteData.y;
        daNote.z = noteData.z;
        daNote.angle = noteData.angle;
        daNote.alpha = noteData.alpha;
        daNote.scale.x = noteData.scaleX;
        daNote.scale.y = noteData.scaleY;
        daNote.skew.x = noteData.skewX;
        daNote.skew.y = noteData.skewY;
    }
    private function createDataFromNote(noteIndex:Int, playfieldIndex:Int, curPos:Float, noteDist:Float, incomingAngle:Array<Float>)
    {
        var noteX = notes.members[noteIndex].x;
        var noteY = notes.members[noteIndex].y;
        var noteZ = notes.members[noteIndex].z;
        var lane = getLane(noteIndex);
        var noteScaleX = NoteMovement.defaultScale[lane];
        var noteScaleY = NoteMovement.defaultScale[lane];
        var noteSkewX = notes.members[noteIndex].skew.x;
        var noteSkewY = notes.members[noteIndex].skew.y;

        var noteAlpha:Float = #if PLUS_ZORO_PSYCH notes.members[noteIndex].multAlpha; #else notes.members[noteIndex].isSustainNote ? 0.6 : 1; #end

        if (ModchartUtil.getIsPixelStage(instance))
        {
            //work on pixel stages
            noteScaleX = 1*PlayState.daPixelZoom;
            noteScaleY = 1*PlayState.daPixelZoom;
        }

        var noteData:NotePositionData = NotePositionData.get();
        noteData.setupNote(noteX, noteY, noteZ, lane, noteScaleX, noteScaleY, noteSkewX, noteSkewY, playfieldIndex, noteAlpha, 
            curPos, noteDist, incomingAngle[0], incomingAngle[1], notes.members[noteIndex].strumTime, noteIndex);
        playfields[playfieldIndex].applyOffsets(noteData);
        return noteData;
    }

    private function getNoteCurPos(noteIndex:Int, strumTimeOffset:Float = 0)
    {
        var note = notes.members[noteIndex];
        if (note.isSustainNote)
            strumTimeOffset += SustainTiming.startOffset(sustainStep(note), ModchartUtil.getDownscroll(instance));
        return SustainTiming.distance(Conductor.songPosition, note.strumTime, strumTimeOffset,
            getCorrectScrollSpeed(), note.multSpeed);
    }
    inline function sustainStep(note:Note):Float
    {
        return note.sustainStepLength > 0 ? note.sustainStepLength : Conductor.stepCrochet;
    }

    /** Project a hold's center using the same lane and note offsets as the head. */
    function projectSustainCenter(data:NotePositionData, note:Note):Vector3D
    {
        var strum = strumGroup.members[data.lane];
        var x = data.x + ModchartUtil.getNoteOffsetX(note, instance) + note.width * 0.5;
        var y = data.y + note.offsetY + strum.height * 0.5;
        if (data.z == 0) return new Vector3D(x, y, -1);
        return ModchartUtil.calculatePerspective(new Vector3D(x, y, data.z * 0.001),
            ModchartUtil.defaultFOV * (Math.PI / 180));
    }

    private function getLane(noteIndex:Int)
    {
        return (notes.members[noteIndex].mustPress ? notes.members[noteIndex].noteData+NoteMovement.keyCount : notes.members[noteIndex].noteData);
    }
    private function getNoteDist(noteIndex:Int)
    {
        var noteDist = -0.45;
        if (ModchartUtil.getDownscroll(instance))
            noteDist *= -1;
        return noteDist;
    }


    /** Optional chart-level visibility test; evaluated once per field and frame. */
    public dynamic function shouldDrawPlayfield(field:Int):Bool return true;

    private function getNotePositions()
    {
        var notePositions:Array<NotePositionData> = [];
        for (pf in 0...playfields.length)
        {
            if (playfields[pf] == null || playfields[pf].alpha <= 0 || !shouldDrawPlayfield(pf)) continue;
            for (i in 0...strumGroup.members.length)
            {
                if (strumGroup.members[i] == null || !strumGroup.members[i].exists || !strumGroup.members[i].visible) continue;
                var strumData = getDataForStrum(i, pf);
                notePositions.push(strumData);
            }
            for (i in 0...notes.members.length)
            {
                var note = notes.members[i];
                if (note == null || !note.exists || !note.alive || !note.visible || note.frame == null || note.graphic == null) continue;
                var laneIndex = getLane(i);
                if (laneIndex < 0 || laneIndex >= NoteMovement.defaultStrumX.length) continue;
                var songSpeed = getCorrectScrollSpeed();

                var lane = getLane(i);

                var noteDist = getNoteDist(i);
                noteDist = modifierTable.applyNoteDistMods(noteDist, lane, pf);

                var sustainTimeThingy:Float = 0;

                //just causes too many issues lol, might fix it at some point
                /*if (notes.members[i].animation.curAnim.name.endsWith('end') && ClientPrefs.downScroll)
                {
                    if (noteDist > 0)
                        sustainTimeThingy = (NoteMovement.getFakeCrochet()/4)/2; //fix stretched sustain ends (downscroll)
                    //else 
                        //sustainTimeThingy = (-NoteMovement.getFakeCrochet()/4)/songSpeed;
                }*/
                    
                var curPos = getNoteCurPos(i, sustainTimeThingy);
                curPos = modifierTable.applyCurPosMods(lane, curPos, pf);

                if ((notes.members[i].wasGoodHit || (notes.members[i].prevNote != null && notes.members[i].prevNote.wasGoodHit)) && curPos >= 0 && notes.members[i].isSustainNote)
                    curPos = 0; //sustain clip

                var incomingAngle:Array<Float> = modifierTable.applyIncomingAngleMods(lane, curPos, pf);
                if (noteDist < 0)
                    incomingAngle[0] += 180; //make it match for both scrolls
                    
                //get the general note path
                NoteMovement.setNotePath(notes.members[i], lane, songSpeed, curPos, noteDist, incomingAngle[0], incomingAngle[1]);

                //save the position data
                var noteData = createDataFromNote(i, pf, curPos, noteDist, incomingAngle);

                //add offsets to data with modifiers
                modifierTable.applyNoteMods(noteData, lane, curPos, pf);

                //add position data to list
                notePositions.push(noteData);
            }
        }
        //sort by z before drawing
        notePositions.sort(function(a, b){
            if (a.z < b.z)
                return -1;
            else if (a.z > b.z)
                return 1;
            else
                return 0;
        });
        return notePositions;
    }

    private function drawStrum(noteData:NotePositionData)
    {
        if (noteData.alpha <= 0)
            return;
        var changeX:Bool = ((noteData.z > 0 || noteData.z < 0) && noteData.z != 0);
        var strumNote = strumGroup.members[noteData.index];
        var thisNotePos = changeX ?
            ModchartUtil.calculatePerspective(new Vector3D(noteData.x+(strumNote.width/2), noteData.y+(strumNote.height/2), noteData.z*0.001), 
            ModchartUtil.defaultFOV*(Math.PI/180), -(strumNote.width/2), -(strumNote.height/2))
            : new Vector3D(noteData.x, noteData.y, 0);
        
        noteData.x = thisNotePos.x;
        noteData.y = thisNotePos.y;
        if (changeX) {
            noteData.scaleX *= (1/-thisNotePos.z);
            noteData.scaleY *= (1/-thisNotePos.z);
        }
        // noteData.skewX = skewX + noteData.skewX;
        // noteData.skewY = skewY + noteData.skewY;

        addDataToStrum(noteData, strumGroup.members[noteData.index]); //set position and stuff before drawing
        strumGroup.members[noteData.index].cameras = this.cameras;

        strumGroup.members[noteData.index].draw();
    }
    private function drawNote(noteData:NotePositionData)
    {
        if (noteData.alpha <= 0)
            return;
        var changeX:Bool = ((noteData.z > 0 || noteData.z < 0) && noteData.z != 0);
        var daNote = notes.members[noteData.index];
        var noteX = noteData.x + ModchartUtil.getNoteOffsetX(daNote, instance);
        var noteY = noteData.y + daNote.offsetY;
        var thisNotePos = changeX ?
            ModchartUtil.calculatePerspective(new Vector3D(noteX+(daNote.width/2), noteY+(daNote.height/2), noteData.z*0.001), 
            ModchartUtil.defaultFOV*(Math.PI/180), -(daNote.width/2), -(daNote.height/2))
            : new Vector3D(noteX, noteY, 0);

        noteData.x = thisNotePos.x;
        noteData.y = thisNotePos.y;
        if (changeX) {
            noteData.scaleX *= (1/-thisNotePos.z);
            noteData.scaleY *= (1/-thisNotePos.z);
        }
        // noteData.skewX = skewX + noteData.skewX;
        // noteData.skewY = skewY + noteData.skewY;
        //set note position using the position data
        addDataToNote(noteData, notes.members[noteData.index]); 
        //make sure it draws on the correct camera
        notes.members[noteData.index].cameras = this.cameras;
        //draw it
        notes.members[noteData.index].draw();
    }
    private function drawSustainNote(noteData:NotePositionData)
    {
        if (noteData.alpha <= 0)
            return;
        var daNote = notes.members[noteData.index];
        if (daNote.mesh == null)
            daNote.mesh = new SustainStrip(daNote);

        daNote.mesh.syncFrame();
        daNote.mesh.scrollFactor.x = daNote.scrollFactor.x;
        daNote.mesh.scrollFactor.y = daNote.scrollFactor.y;
        daNote.alpha = noteData.alpha;
        daNote.mesh.alpha = daNote.alpha;

        var thisNotePos = projectSustainCenter(noteData, daNote);
        // Segment times come from the chart. Their sign depends on which end
        // is anchored to the head, not on modifier-controlled scroll direction.
        var step = sustainStep(daNote);
        var nextTime = SustainTiming.endOffset(step, ModchartUtil.getDownscroll(instance));
        var nextNotePos = getSustainPoint(noteData, nextTime);
        var nextHalfNotePos:NotePositionData;
        if (backend.ClientPrefs.data.zoroOptimizeHolds)
        {
            // Linear midpoint preserves the 3D endpoints while avoiding a second
            // complete modifier and perspective evaluation for every segment.
            nextHalfNotePos = NotePositionData.get();
            nextHalfNotePos.x = (thisNotePos.x + nextNotePos.x) * 0.5;
            nextHalfNotePos.y = (thisNotePos.y + nextNotePos.y) * 0.5;
            nextHalfNotePos.z = (thisNotePos.z + nextNotePos.z) * 0.5;
            nextHalfNotePos.scaleX = (noteData.scaleX + nextNotePos.scaleX) * 0.5;
            nextHalfNotePos.angle = (noteData.angle + nextNotePos.angle) * 0.5;
        }
        else
        {
            nextHalfNotePos = getSustainPoint(noteData, nextTime * 0.5);
        }

        var flipGraphic = false;

        // mod/bound to 360, add 360 for negative angles, mod again just in case
        var fixedAngY = ((noteData.incomingAngleY%360)+360)%360;

        var reverseClip = (fixedAngY > 90 && fixedAngY < 270);

        if (noteData.noteDist > 0) //downscroll
        {
            if (!ModchartUtil.getDownscroll(instance)) //fix reverse
                flipGraphic = true;
        }
        else
        {
            if (ModchartUtil.getDownscroll(instance))
                flipGraphic = true;
        }
        //render that shit
        daNote.mesh.constructVertices(noteData, thisNotePos, nextHalfNotePos, nextNotePos, flipGraphic, reverseClip);

        daNote.mesh.cameras = this.cameras;
        daNote.mesh.draw();
        nextHalfNotePos.put();
        nextNotePos.put();
    }

    private function drawStuff(notePositions:Array<NotePositionData>)
    {
        for (noteData in notePositions)
        {
            if (noteData.isStrum) //draw strum
                drawStrum(noteData);
            else if (!notes.members[noteData.index].isSustainNote) //draw regular note
                drawNote(noteData);
            else{ //draw sustain
                drawSustainNote(noteData);
            }
            noteData.put();
        }
    }

    function getSustainPoint(noteData:NotePositionData, timeOffset:Float):NotePositionData
    {
        var daNote:Note = notes.members[noteData.index];
        var songSpeed:Float = getCorrectScrollSpeed();
        var lane:Int = noteData.lane;
        var pf:Int = noteData.playfieldIndex;

        var noteDist:Float = getNoteDist(noteData.index);
        var curPos:Float = getNoteCurPos(noteData.index, timeOffset);
    
        curPos = modifierTable.applyCurPosMods(lane, curPos, pf);

        if ((daNote.wasGoodHit || (daNote.prevNote != null && daNote.prevNote.wasGoodHit)) && curPos >= 0)
            curPos = 0;
        noteDist = modifierTable.applyNoteDistMods(noteDist, lane, pf);
        var incomingAngle:Array<Float> = modifierTable.applyIncomingAngleMods(lane, curPos, pf);
        if (noteDist < 0)
            incomingAngle[0] += 180; //make it match for both scrolls
        //get the general note path for the next note
        NoteMovement.setNotePath(daNote, lane, songSpeed, curPos, noteDist, incomingAngle[0], incomingAngle[1]);
        //save the position data 
        var noteData = createDataFromNote(noteData.index, pf, curPos, noteDist, incomingAngle);
        //add offsets to data with modifiers
        modifierTable.applyNoteMods(noteData, lane, curPos, pf);
        var finalNotePos = projectSustainCenter(noteData, daNote);

        noteData.x = finalNotePos.x;
        noteData.y = finalNotePos.y;
        noteData.z = finalNotePos.z;

        return noteData;
    }

    public function getCorrectScrollSpeed()
    {
        if (inEditor)
            return PlayState.SONG.speed; //just use this while in editor so the instance shit works
        else
            return ModchartUtil.getScrollSpeed(playStateInstance);
        return 1.0; 
    }

    public function createTween(Object:Dynamic, Values:Dynamic, Duration:Float, ?Options:TweenOptions):FlxTween
    {
        var tween:FlxTween = tweenManager.tween(Object, Values, Duration, Options);
        tween.manager = tweenManager;
        return tween;
    }
    
    public function createTweenNum(FromValue:Float, ToValue:Float, Duration:Float = 1, ?Options:TweenOptions, ?TweenFunction:Float->Void):FlxTween
    {
        var tween:FlxTween = tweenManager.num(FromValue, ToValue, Duration, Options, TweenFunction);
        tween.manager = tweenManager;
        return tween;
    }
    
    public function createBezierPathTween(Object:Dynamic, Values:Dynamic, Duration:Float, ?Options:TweenOptions):FlxTween
        {
            var tween:FlxTween = tweenManager.bezierPathTween(Object, Values, Duration, Options);
            tween.manager = tweenManager;
            return tween;
        }
    
    public function createBezierPathNumTween(Points:Array<Float>, Duration:Float, ?Options:TweenOptions, ?TweenFunction:Float->Void):FlxTween
        {
            var tween:FlxTween = tweenManager.bezierPathNumTween(Points, Duration, Options,TweenFunction);
            tween.manager = tweenManager;
            return tween;
        }

    override public function destroy() {
        if (strumGroup != null) strumGroup.visible = previousStrumVisible;
        if (notes != null) notes.visible = previousNotesVisible;
        if (modchart != null) { modchart.destroy(); modchart = null; }
        if (eventManager != null) { eventManager.clearEvents(); eventManager = null; }
        if (tweenManager != null) { tweenManager.clear(); tweenManager.destroy(); tweenManager = null; }
        if (timerManager != null) { timerManager.destroy(); timerManager = null; }
        modifierTable = null;
        playfields.resize(0);
        if (instance != null && instance.playfieldRenderer == this) instance.playfieldRenderer = null;
        instance = null;
        playStateInstance = null;
        strumGroup = null;
        notes = null;
        super.destroy();
    }

}
