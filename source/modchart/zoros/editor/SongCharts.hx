package modchart.zoros.editor;

import backend.Paths;
import backend.Song;
import backend.Song.SwagSong;
import haxe.Json;
import openfl.utils.Assets;
#if MODS_ALLOWED
import backend.Mods;
#end
using StringTools;

/** Find playable chart names for a song without requiring a difficulty suffix. */
class SongCharts
{
    public static function discover(song:String):Array<String>
    {
        if (song == null || song.trim().length == 0) return [];
        var name = Paths.formatToSongPath(song.trim());
        if (name.length == 0) return [];
        var relative = 'data/$name/';
        var directories:Array<String> = [Paths.getSharedPath(relative)];
        #if MODS_ALLOWED
        directories.push(Paths.mods(relative));
        var mods:Array<String> = [];
        if (Mods.currentModDirectory != null && Mods.currentModDirectory.length > 0) mods.push(Mods.currentModDirectory);
        if (Mods.launchedMod != null && Mods.launchedMod.length > 0 && !mods.contains(Mods.launchedMod)) mods.push(Mods.launchedMod);
        for (mod in Mods.getGlobalMods()) if (!mods.contains(mod)) mods.push(mod);
        for (mod in mods) {
            directories.push(Paths.mods('$mod/data/$name/'));
            directories.push(Paths.mods('$mod/gameplay/songs/$name/charts/'));
        }
        #end
        var files:Array<String> = [];
        for (dir in directories)
            for (file in Paths.readDirectory(dir)) if (!files.contains(file)) files.push(file);
        // Some asset libraries have no physical directory to enumerate.
        var markers = ['/data/$name/', '/gameplay/songs/$name/charts/'];
        for (asset in Assets.list()) {
            var normalized = asset.toLowerCase().replace('\\', '/');
            for (marker in markers) {
                var index = normalized.indexOf(marker);
                if (index < 0) continue;
                var file = normalized.substr(index + marker.length);
                if (file.indexOf('/') < 0 && !files.contains(file)) files.push(file);
            }
        }
        var names = namesFromFiles(name, files);
        // The base chart can resolve to the legacy -normal name.
        if (!names.contains(name) && Song.resolveChartPath(name, name) != null) names.unshift(name);
        var result:Array<String> = [];
        var seenPaths:Map<String, Bool> = [];
        for (candidate in names) {
            var path = Song.resolveChartPath(candidate, name);
            if (path == null) continue;
            var key = path.toLowerCase().replace('\\', '/');
            if (!seenPaths.exists(key)) { seenPaths.set(key, true); result.push(candidate); }
        }
        return result;
    }

    /** Parse an imported song chart without confusing it with a modchart JSON. */
    public static function parseChart(text:String, filename:String):SwagSong
    {
        if (text == null || text.length == 0) throw 'The chart file is empty';
        text = Paths.stripBOM(text);
        var raw:Dynamic = Json.parse(text);
        var nested = raw == null ? null : Reflect.field(raw, 'song');
        var rawSong:Dynamic = Type.typeof(nested) == TObject ? nested : raw;
        if (rawSong == null || !Std.isOfType(Reflect.field(rawSong, 'notes'), Array))
            throw 'The file is not a song chart';
        var song = Song.parseJSON(text, filename);
        if (song == null || song.song == null || song.song.trim().length == 0 || song.notes == null)
            throw 'Chart is missing a song name or notes';
        return song;
    }

    /** Keep only the song's chart filenames, in a deterministic default order. */
    public static function namesFromFiles(song:String, files:Array<String>):Array<String>
    {
        var result:Array<String> = [];
        if (song == null || files == null) return result;
        var name = Paths.formatToSongPath(song.trim());
        if (name.length == 0) return result;
        for (file in files) {
            if (file == null) continue;
            var lower = file.toLowerCase();
            if (!lower.endsWith('.json')) continue;
            var stem = lower.substr(0, lower.length - 5);
            if ((stem == name || stem.startsWith(name + '-')) && !result.contains(stem)) result.push(stem);
        }
        result.sort(function(a, b) {
            var ar = rank(name, a), br = rank(name, b);
            return ar != br ? ar - br : Reflect.compare(a, b);
        });
        return result;
    }

    static function rank(song:String, chart:String):Int
    {
        if (chart == song) return 0;
        if (chart == song + '-normal') return 1;
        if (chart == song + '-hard') return 2;
        if (chart == song + '-easy') return 3;
        return 4;
    }

    public static function label(song:String, chart:String):String
    {
        var name = Paths.formatToSongPath(song.trim());
        return chart == name ? 'Normal' : chart.startsWith(name + '-') ? chart.substr(name.length + 1) : chart;
    }
}
