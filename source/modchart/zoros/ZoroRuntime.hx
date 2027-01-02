package modchart.zoros;

import backend.ClientPrefs;
import backend.Paths;
import states.PlayState;

/** Per-song renderer selection and deferred script setup. */
class ZoroRuntime {
    static var selectedFor:PlayState;
    static var selected:Bool = false;
    static var explicitRenderer:Bool = false;
    static var pending:Array<Void->Void> = [];
    static var versionOverride:Null<String>;
    static var initializationReported:Bool = false;

    public static function selectionDescription():String {
        return 'Zoro';
    }

    /** Report once, only after the selected renderer has started updating. */
    public static function reportStarted(game:PlayState, renderer:PlayfieldRenderer):Void {
        if (initializationReported || selectedFor != game || !selected || game == null
            || game.playfieldRenderer != renderer || renderer.inEditor) return;
        initializationReported = true;
        var song = PlayState.SONG != null ? PlayState.SONG.song : 'unknown';
        trace('[Modchart] Renderer Zoro initialized successfully (${selectionDescription()}, song: $song).');
    }

    public static function setVersion(version:String):Void {
        var value = version == null ? "" : version.toLowerCase();
        if (value == "original" || value == "edwhak") versionOverride = value;
    }

    public static function version():String {
        return versionOverride != null ? versionOverride : ClientPrefs.data.zoroModifierVersion.toLowerCase();
    }

    public static function use(game:PlayState):Bool {
        if (game == null || PlayState.SONG == null) return false;
        var renderer = ClientPrefs.data.modchartRenderer.toLowerCase();
        if (renderer == 'pmr') return false;
        if (renderer != 'zoro' && game.motionSession != null && game.motionSession.requested) return false;
        if (selectedFor == game) return selected;
        selectedFor = game;
        initializationReported = false;
        versionOverride = null;
        pending = [];
        var song = Paths.formatToSongPath(PlayState.SONG.song);
        explicitRenderer = false;
        for (name in ['script.lua', 'modchart.lua', 'modchart.hx']) {
            var script = Paths.getTextFromFile('data/$song/$name');
            if (script == null) continue;
            if (script.indexOf('new PlayfieldRenderer') >= 0) explicitRenderer = true;
        }
        selected = true;
        return selected;
    }

    public static function hasChart(game:PlayState):Bool {
        if (!use(game)) return false;
        var song = Paths.formatToSongPath(PlayState.SONG.song);
        return explicitRenderer || pending.length > 0 || ModchartFile.isToolsFormat(ModchartFile.songText(song));
    }

    public static function ensure(game:PlayState, ?allowExplicit:Bool = false):Bool {
        if (!use(game)) return false;
        if (game.playfieldRenderer != null) return true;
        if (explicitRenderer && !allowExplicit) return false;
        if (game.notes == null || game.strumLineNotes == null || game.noteGroup == null) return false;
        var strumsVisible = game.strumLineNotes.visible;
        var notesVisible = game.notes.visible;
        try {
            var renderer = new PlayfieldRenderer(game.strumLineNotes, game.notes, game);
            renderer.cameras = [game.camHUD];
            var index = game.noteGroup.members.indexOf(game.strumLineNotes);
            game.noteGroup.insert(index < 0 ? 0 : index + 1, renderer);
            flush();
            return true;
        } catch (error:Dynamic) {
            game.strumLineNotes.visible = strumsVisible;
            game.notes.visible = notesVisible;
            game.playfieldRenderer = null;
            trace('[Zoro] Renderer initialization failed: $error');
            return false;
        }
    }

    public static function defer(game:PlayState, action:Void->Void):Void {
        if (game == null || !use(game)) return;
        if (game.playfieldRenderer != null || ensure(game)) action();
        else pending.push(action);
    }

    public static function flush():Void {
        var actions = pending;
        pending = [];
        for (action in actions) action();
    }

    public static function strumsReady(game:PlayState):Void {
        if (!use(game)) return;
        if (game.playfieldRenderer != null) game.playfieldRenderer.onStrumsReady();
    }

    public static function destroy(game:PlayState):Void {
        if (game == null) return;
        var renderer = game.playfieldRenderer;
        if (renderer != null) {
            if (game.noteGroup != null) game.noteGroup.remove(renderer, true);
            game.remove(renderer, true);
            renderer.destroy();
            game.playfieldRenderer = null;
        }
        releaseSelection(game);
    }

    public static function releaseSelection(game:PlayState):Void {
        if (game != null && selectedFor == game) { selectedFor = null; pending = []; explicitRenderer = false; selected = false; versionOverride = null; initializationReported = false; }
    }
}
