package modchart.zoros;

import flixel.graphics.tile.FlxDrawTrianglesItem.DrawData;
import openfl.geom.Vector3D;
#if LEATHER
import game.Note;
#elseif (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")
import objects.Note;
#else
import Note;
#end
import flixel.FlxStrip;

class SustainStrip extends FlxStrip
{
    private static final noteUV:Array<Float> = [
        0,0, //top left
        1,0, //top right
        0,0.5, //half left
        1,0.5, //half right    
        0,1, //bottom left
        1,1, //bottom right 
    ];
    private static final noteIndices:Array<Int> = [
        0,1,2,1,3,2, 2,3,4,3,4,5
        //makes 4 triangles
    ];

    private var daNote:Note;

    override public function new(daNote:Note)
    {
        this.daNote = daNote;
        super(0, 0);
        for (_ in 0...12) { uvtData.push(0); vertices.push(0); }
        for (ind in noteIndices) indices.push(ind);
        syncFrame();
    }

    /** Draw the actual atlas frame; framePixels is often unset in tile rendering. */
    public function syncFrame():Void
    {
        var frame = daNote.frame;
        if (frame == null || frame.parent == null) return;
        if (graphic != frame.parent) loadGraphic(frame.parent);
        shader = daNote.shader;
        antialiasing = daNote.antialiasing;
        var flipX = daNote.flipX != frame.flipX;
        var flipY = daNote.flipY != frame.flipY;
        for (i in 0...6)
        {
            var u:Float = (i % 2 == 0) ? 0 : 1;
            var v:Float = Math.floor(i / 2) * 0.5;
            if (flipX) u = 1 - u;
            if (flipY) v = 1 - v;
            var atlasU = u;
            var atlasV = v;
            if (frame.angle == 90) { atlasU = v; atlasV = 1 - u; }
            else if (frame.angle == -90) { atlasU = 1 - v; atlasV = u; }
            uvtData[i * 2] = frame.uv.left + atlasU * (frame.uv.right - frame.uv.left);
            uvtData[i * 2 + 1] = frame.uv.top + atlasV * (frame.uv.bottom - frame.uv.top);
        }
    }

    public function constructVertices(noteData:NotePositionData, thisNotePos:Vector3D, nextHalfNotePos:NotePositionData, nextNotePos:NotePositionData, flipGraphic:Bool, reverseClip:Bool)
    {
        // Every cross section is centered on the sampled path. Using each
        // sample's own angle makes neighbouring segments share their edge.
        var startScale = noteData.scaleX / -thisNotePos.z;
        var middleScale = nextHalfNotePos.scaleX / -nextHalfNotePos.z;
        var endScale = nextNotePos.scaleX / -nextNotePos.z;
        if (flipGraphic)
        {
            setRow(0, nextNotePos.x, nextNotePos.y, endScale, nextNotePos.angle);
            setRow(1, nextHalfNotePos.x, nextHalfNotePos.y, middleScale, nextHalfNotePos.angle);
            setRow(2, thisNotePos.x, thisNotePos.y, startScale, noteData.angle);
        }
        else
        {
            setRow(0, thisNotePos.x, thisNotePos.y, startScale, noteData.angle);
            setRow(1, nextHalfNotePos.x, nextHalfNotePos.y, middleScale, nextHalfNotePos.angle);
            setRow(2, nextNotePos.x, nextNotePos.y, endScale, nextNotePos.angle);
        }
        if (noteData.skewX != 0 || noteData.skewY != 0)
        {
            var sx = noteData.skewX * Math.PI / 180;
            var sy = noteData.skewY * Math.PI / 180;
            for (i in 0...6)
            {
                var x = vertices[i * 2] - thisNotePos.x;
                var y = vertices[i * 2 + 1] - thisNotePos.y;
                vertices[i * 2] += y * sx;
                vertices[i * 2 + 1] += x * sy;
            }
        }
    }

    inline function setRow(row:Int, x:Float, y:Float, scale:Float, angle:Float):Void
    {
        var halfWidth = daNote.frameWidth * scale * 0.5;
        var radians = angle * Math.PI / 180;
        var nx = Math.cos(radians);
        var ny = Math.sin(radians);
        // The renderer supplies the projected center of the receptor lane.
        var centerX = x;
        var i = row * 4;
        vertices[i] = centerX - nx * halfWidth;
        vertices[i + 1] = y - ny * halfWidth;
        vertices[i + 2] = centerX + nx * halfWidth;
        vertices[i + 3] = y + ny * halfWidth;
    }
}
