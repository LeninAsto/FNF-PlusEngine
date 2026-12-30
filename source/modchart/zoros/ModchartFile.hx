package modchart.zoros;

import haxe.Json;
import backend.AssetLoader;
import backend.Paths;
#if HSCRIPT_ALLOWED
import psychlua.backend.HScript;
#end
#if sys
import sys.FileSystem;
#end
using StringTools;

typedef ModchartJson = {
    var modifiers:Array<Array<Dynamic>>;
    var events:Array<Array<Dynamic>>;
    var playfields:Int;
}

/** Loader for the Modcharting Tools song format. */
class ModchartFile {
    public static inline var MOD_NAME = 0; public static inline var MOD_CLASS = 1;
    public static inline var MOD_TYPE = 2; public static inline var MOD_PF = 3; public static inline var MOD_LANE = 4;
    public static inline var EVENT_TYPE = 0; public static inline var EVENT_DATA = 1; public static inline var EVENT_REPEAT = 2;
    public static inline var EVENT_TIME = 0; public static inline var EVENT_SETDATA = 1;
    public static inline var EVENT_EASETIME = 1; public static inline var EVENT_EASE = 2; public static inline var EVENT_EASEDATA = 3;
    public static inline var EVENT_REPEATBOOL = 0; public static inline var EVENT_REPEATCOUNT = 1; public static inline var EVENT_REPEATBEATGAP = 2;
    public var data:ModchartJson;
    public var scriptListen:Bool = false;
    public var hasDifficultyModchart:Bool = false;
    public var customModifiers:Map<String, Dynamic> = [];
    var renderer:PlayfieldRenderer;
    var song:String;

    public function new(renderer:PlayfieldRenderer) {
        this.renderer = renderer;
        renderer.modchart = this;
        song = Paths.formatToSongPath(PlayState.SONG.song);
        data = readSong(song);
        loadPlayfields();
        loadModifiers();
        loadEvents();
    }

    public static function songText(song:String):String {
        var difficulty = backend.Difficulty.getString();
        if (difficulty != null && difficulty.length > 0) {
            var path = 'data/$song/modchart-' + Paths.formatToSongPath(difficulty) + '.json';
            var text = Paths.getTextFromFile(path);
            if (text != null) return text;
        }
        return Paths.getTextFromFile('data/$song/modchart.json');
    }

    public static function isToolsFormat(text:String):Bool {
        if (text == null) return false;
        try {
            var obj:Dynamic = Json.parse(Paths.stripBOM(text));
            return obj != null && Std.isOfType(Reflect.field(obj, 'modifiers'), Array)
                && Std.isOfType(Reflect.field(obj, 'events'), Array)
                && Reflect.hasField(obj, 'playfields');
        } catch (_:Dynamic) return false;
    }

    static function readSong(song:String):ModchartJson {
        var text = songText(song);
        if (!isToolsFormat(text)) return {modifiers: [], events: [], playfields: 1};
        var result:ModchartJson = cast Json.parse(Paths.stripBOM(text));
        if (result.playfields < 1) result.playfields = 1;
        if (result.playfields > 16) result.playfields = 16;
        return result;
    }

    public function createCustom(name:String):Dynamic {
        if (name == null || !~/^[A-Za-z0-9_]+$/.match(name)) return null;
        var cached = customModifiers.get(name);
        if (cached != null) return cached;
        #if HSCRIPT_ALLOWED
        var relative = 'data/$song/customMods/$name.hx';
        var path = Paths.getPath(relative, TEXT);
        if (!AssetLoader.exists(path, TEXT)) return null;
        try {
            var script = new HScript(null, path);
            script.set('Modifier', modchart.zoros.Modifier);
            script.set('NoteMovement', modchart.zoros.NoteMovement);
            script.set('ModchartUtil', modchart.zoros.ModchartUtil);
            script.set('instance', renderer.instance);
            customModifiers.set(name, script);
            return script;
        } catch (e:Dynamic) {
            trace('[Zoro] Failed to load custom modifier $name: $e');
        }
        #end
        return null;
    }

    public function loadEmpty():Void data = {modifiers: [], events: [], playfields: 1};
    public function loadPlayfields():Void {
        renderer.playfields = [];
        for (_ in 0...data.playfields) renderer.addNewPlayfield();
    }
    public function loadModifiers():Void {
        renderer.modifierTable.clear();
        for (entry in data.modifiers) {
            if (entry == null || entry.length < 2) continue;
            var type = entry.length > 2 && entry[2] != null ? Std.string(entry[2]) : '';
            var field = entry.length > 3 && entry[3] != null ? Std.int(entry[3]) : -1;
            ModchartFuncs.startMod(Std.string(entry[0]), Std.string(entry[1]), type, field, renderer.instance);
            if (entry.length > 4 && entry[4] != null)
                ModchartFuncs.setModTargetLane(Std.string(entry[0]), Std.int(entry[4]), renderer.instance);
        }
        renderer.modifierTable.reconstructTable();
    }
    public function loadEvents():Void {
        renderer.eventManager.clearEvents();
        for (event in data.events) {
            if (event == null || event.length < 2 || event[1] == null) continue;
            var repeat:Array<Dynamic> = event.length > 2 ? event[2] : null;
            var count = repeat != null && repeat.length >= 3 && repeat[0] == true ? Std.int(repeat[1]) : 0;
            var gap:Float = repeat != null && repeat.length >= 3 ? repeat[2] : 0;
            for (i in 0...(count + 1)) {
                var args:Array<Dynamic> = event[1];
                var beat = Std.parseFloat(Std.string(args[0])) + i * gap;
                switch (Std.string(event[0]).toLowerCase()) {
                    case 'set' if (args.length >= 2): ModchartFuncs.set(beat, Std.string(args[1]), renderer.instance);
                    case 'ease' if (args.length >= 4): ModchartFuncs.ease(beat, Std.parseFloat(Std.string(args[1])), Std.string(args[2]), Std.string(args[3]), renderer.instance);
                    default:
                }
            }
        }
    }
    public function createDataFromRenderer():Void { data.playfields = renderer.playfields.length; scriptListen = true; }
    public function destroy():Void {
        #if HSCRIPT_ALLOWED
        for (script in customModifiers) if (script != null) script.destroy();
        #end
        customModifiers.clear();
        renderer = null;
    }
}
