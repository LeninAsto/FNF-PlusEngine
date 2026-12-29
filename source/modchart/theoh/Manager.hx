package modchart.theoh;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.group.FlxGroup.FlxTypedGroup;
import objects.Note;
import objects.NoteSplash;
import objects.StrumNote;
import flixel.tweens.FlxEase.EaseFunction;
import haxe.ds.StringMap;
import modchart.theoh.backend.core.Node.NodeFunction;
import modchart.theoh.engine.events.types.CallbackEvent;
import psychlua.backend.LuaUtils;

using StringTools;

typedef ModchartEditorPreviewData = {
	var currentBeat:Float;
	var songPosition:Float;
	var scrollSpeed:Float;
	var camera:FlxCamera;
	var strumLineNotes:FlxTypedGroup<StrumNote>;
	var opponentStrums:FlxTypedGroup<StrumNote>;
	var playerStrums:FlxTypedGroup<StrumNote>;
	var notes:FlxTypedGroup<Note>;
	var noteSplashes:FlxTypedGroup<NoteSplash>;
	@:optional var renderer:Dynamic;
	@:optional var downScroll:Bool;
}

private typedef ScheduledPlayfieldOperation =
{
	var beat:Float;
	var add:Bool;
	var name:Null<String>;
	var field:Int;
}

private typedef ScheduledModifierOperation =
{
	var beat:Float;
	var name:String;
	var field:Int;
	var target:Null<PlayField>;
}

private class ManagedPlayfield
{
	public var name:Null<String>;
	public var playfield:PlayField;
	public var active:Bool;
	public var pendingModifiers:Array<String> = [];

	public function new(name:Null<String>, playfield:PlayField, active:Bool = false)
	{
		this.name = name;
		this.playfield = playfield;
		this.active = active;
	}
}

/**
 * This assembles the modchart components, including:
 * - PlayFields
 * - Event Timeline
 * - Rendering
 */
@:allow(modchart.theoh.backend.ModifierGroup)
@:access(modchart.theoh.engine.PlayField)
#if !openfl_debug
@:fileXml('tags="haxe,release"') @:noDebug
#end
final class Manager extends FlxBasic
{
	/**
	 * Instance of the Manager.
	 */
	public static var instance:Manager;
	public static var preview:ModchartEditorPreviewData;
	public static inline final LANE_COUNT = 4;

	public var holdSubdivisions:Int = 4;
	public final holdStepLength:Float;
	final receptorX:Array<Array<Float>> = [];
	final receptorY:Array<Array<Float>> = [];
	var frameScrollSpeed:Float = 0;

	public static inline function songPosition():Float
		return preview != null ? preview.songPosition : Conductor.songPosition;

	public static inline function currentBeat():Float
		return preview != null ? preview.currentBeat : PlayState.instance != null ? PlayState.instance.curDecBeat : 0;

	public static inline function crochet():Float
		return preview != null ? Conductor.getCrotchetAtTime(preview.songPosition) : Conductor.crochet;

	public static inline function playerCount():Int
		return preview != null || PlayState.instance == null ? 2 : PlayState.instance.strumLines.length;

	public static inline function downscroll():Bool
		return preview != null && preview.downScroll != null ? preview.downScroll : ClientPrefs.data.downScroll;

	public static inline function middleScroll():Bool
		return preview == null && (PlayState.instance != null ? PlayState.instance.strumLayoutMiddleScroll : ClientPrefs.data.middleScroll);

	public static inline function scrollSpeed():Float
	{
		if (preview != null) return preview.scrollSpeed;
		if (instance != null && instance.__frameToken > 0) return instance.frameScrollSpeed;
		return PlayState.instance != null ? PlayState.instance.songSpeed * 0.45 : 0;
	}

	public static inline function spawnWindow():Float
	{
		final game = PlayState.instance;
		if (preview != null || game == null) return Config.DEFAULT_SPAWN_TIME_MS;
		final window = game.spawnTime * game.playbackRate;
		return game.songSpeed > 0 && game.songSpeed < 1 ? window / game.songSpeed : window;
	}

	function cacheReceptors(group:FlxTypedGroup<StrumNote>, player:Int):Void
	{
		if (group == null) return;
		while (receptorX.length <= player)
		{
			receptorX.push([]);
			receptorY.push([]);
		}
		final xs = receptorX[player];
		final ys = receptorY[player];
		final height = preview != null ? preview.camera.height : FlxG.height;
		final down = downscroll();
		for (strum in group.members)
		{
			if (strum == null || !strum.exists || strum.noteData < 0) continue;
			xs[strum.noteData] = strum.x;
			ys[strum.noteData] = down ? height - strum.y - strum.height : strum.y;
		}
	}

	static function receptor(lane:Int, player:Int):StrumNote
	{
		if (lane < 0 || player < 0) return null;
		if (preview != null)
		{
			final group = player == 0 ? preview.opponentStrums : preview.playerStrums;
			return player < 2 ? group.members[lane] : null;
		}
		final game = PlayState.instance;
		return game != null && player < game.strumLines.length ? game.strumLines[player].receptor(lane) : null;
	}

	public inline function receptorPositionX(lane:Int, player:Int):Float
	{
		final xs = receptorX[player];
		if (xs != null && lane >= 0 && lane < xs.length) return xs[lane];
		final strum = receptor(lane, player);
		return strum != null ? strum.x : 0;
	}

	public inline function receptorPositionY(lane:Int, player:Int):Float
	{
		final ys = receptorY[player];
		if (ys != null && lane >= 0 && lane < ys.length) return ys[lane];
		final strum = receptor(lane, player);
		if (strum == null) return 0;
		final height = preview != null ? preview.camera.height : FlxG.height;
		return downscroll() ? height - strum.y - strum.height : strum.y;
	}

	/**
	 * Flag to enable or disable rendering of arrow paths.
	 * `Deprecated`
	 */
	@:deprecated("Use `Config.RENDER_ARROW_PATHS` instead.")
	public var renderArrowPaths:Bool = false;

	/**
	 * List of playfields managed by the Manager.
	 */
	public var playfields:Array<PlayField> = [];

	private var __namedPlayfields:StringMap<ManagedPlayfield> = new StringMap();
	private var __scheduledPlayfieldOps:Array<ScheduledPlayfieldOperation> = [];
	private var __scheduledModifierOps:Array<ScheduledModifierOperation> = [];

	private var renderer:CtxRenderer;
	private var __frameToken:Int = 0;
	private var __primary:Bool = false;
	private var __renderRequested:Bool = false;
	private var __wasRendering:Bool = false;
	private var __hasRenderableModchartContent:Bool = false;

	/** Exposes renderer stats for debug overlays. */
	public var rendererStats(get, never):CtxRenderer;

	inline function get_rendererStats()
		return renderer;

	public var activePlayfieldCount(get, never):Int;
	public var totalModifierCount(get, never):Int;
	public var totalEventCount(get, never):Int;

	function get_activePlayfieldCount():Int
	{
		var count = 0;
		for (playfield in playfields)
			if (playfield != null)
				count++;
		return count;
	}

	function get_totalModifierCount():Int
	{
		var count = 0;
		for (playfield in playfields)
			if (playfield != null)
				count += playfield.modifiers.modifierCount;
		return count;
	}

	function get_totalEventCount():Int
	{
		var count = 0;
		for (playfield in playfields)
			if (playfield != null)
				count += playfield.events.totalEvents;
		return count;
	}

	public function new()
	{
		super();
		holdStepLength = Conductor.stepCrochet;

		if (instance != null)
		{
			active = false;
			visible = false;
			exists = false;
			return;
		}

		__primary = true;
		instance = this;
		renderer = new CtxRenderer();

		// The base field has a stable public identity. Its render index remains 0,
		// but scripts should address it as "main" instead of guessing an index.
		addPlayfield("main");
		playfields[0].playerMask = 3;
		__renderRequested = false;
	}

	public inline function requestRender(?hasRenderableContent:Bool = true):Void
	{
		__renderRequested = true;
		if (hasRenderableContent)
			__hasRenderableModchartContent = true;
	}

	private inline function __modifierNeedsRender(name:String):Bool
		return name == null || name.toLowerCase() != 'spawntime';

	/**
	 * Internal helper function to apply a function to each playfield.
	 *
	 * @param func The function to apply to each playfield.
	 * @param field Optionally, the specific playfield to target (-1 for all).
	 */
	public inline function iteratePlayfields(func:PlayField->Void, field:Int = -1)
	{
		// Apply to a specific playfield when requested.
		if (field != -1)
		{
			if (field < playfields.length && playfields[field] != null)
				return func(playfields[field]);
			return;
		}

		// Otherwise, apply the function to all playfields
		for (i in 0...playfields.length)
		{
			if (playfields[i] != null)
				func(playfields[i]);
		}
	}

	public function getNamedPlayfield(name:String):Null<PlayField>
	{
		final key = __normalizePlayfieldName(name);
		if (key == null)
			return null;

		final entry = __namedPlayfields.get(key);
		return entry != null ? entry.playfield : null;
	}

	/**
	 * Adds a modifier for all playfields or a specific one.
	 *
	 * @param name The name of the modifier.
	 * @param field Optionally, the specific playfield to target.
	 */
	public function addModifier(name:String, field:Int = -1, ?beat:Float):Void
	{
		if (beat != null && !Math.isNaN(beat))
		{
			requestRender();
			__scheduledModifierOps.push({beat: beat, name: name, field: field, target: null});
			return;
		}

		requestRender();
		iteratePlayfields((pf) -> pf.addModifier(name), field);
	}

	/** Schedules a modifier on a named/pre-created playfield. */
	public function addModifierToPlayfield(name:String, playfield:PlayField, ?beat:Float):Void
	{
		if (playfield == null)
			return;

		if (beat != null && !Math.isNaN(beat))
		{
			requestRender();
			__scheduledModifierOps.push({beat: beat, name: name, field: -1, target: playfield});
			return;
		}

		requestRender();
		playfield.addModifier(name);
	}

	/** Adds a modifier to a named field, retaining it until that field activates. */
	public function addModifierToNamedPlayfield(fieldName:String, modifierName:String, ?beat:Float):Void
	{
		final key = __normalizePlayfieldName(fieldName);
		final entry = key == null ? null : __namedPlayfields.get(key);
		if (entry == null)
			return;

		if (beat != null && !Math.isNaN(beat))
		{
			requestRender();
			__scheduledModifierOps.push({beat: beat, name: modifierName, field: -1, target: entry.playfield});
			return;
		}

		requestRender();
		if (entry.active)
			entry.playfield.addModifier(modifierName);
		else if (!entry.pendingModifiers.contains(modifierName.toLowerCase()))
			entry.pendingModifiers.push(modifierName);
	}

	/**
	 * Adds a scripted modifier for all playfields or a specific one.
	 *
	 * @param name The name of the modifier.
	 * @param instance The instance of the modifier.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function addScriptedModifier(name:String, instance:Modifier, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.addScriptedModifier(name, instance), field);
	}

	/**
	 * Sets the percent for a specific modifier for all playfields or a specific one.
	 *
	 * @param name The name of the modifier.
	 * @param value The percent value to set.
	 * @param player Optionally, the player to target.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function setPercent(name:String, value:Float, player:Int = -1, field:Int = -1)
	{
		requestRender(__modifierNeedsRender(name));
		iteratePlayfields((pf) -> pf.setPercent(name, value, player), field);
	}

	/**
	 * Immediately resets all touched modifiers to their engine defaults.
	 *
	 * Most modifiers default to 0. Multipliers and visibility values such as xmod,
	 * scale and alpha return to 1, while hidden/sudden thresholds keep their native defaults.
	 */
	public inline function resetModsNow(player:Int = -1, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.resetModsNow(player), field);
	}

	/**
	 * Schedules a full modifier reset on a beat.
	 */
	public inline function resetMods(beat:Float, player:Int = -1, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.resetMods(beat, player), field);
	}

	/**
	 * Gets the percent for a specific modifier.
	 *
	 * @param name The name of the modifier.
	 * @param player The player to target.
	 * @param field Optionally, the specific playfield to target.
	 * @return The percent value for the modifier.
	 */
	public inline function getPercent(name:String, player:Int = 0, field:Int = 0):Float
	{
		final possiblePlayfield = playfields[field];

		if (possiblePlayfield != null)
			return possiblePlayfield.getPercent(name, player);

		return 0.;
	}

	/**
	 * Sets the raw value for a specific modifier (absolute value, not percentage).
	 *
	 * @param name The name of the modifier.
	 * @param value The raw value to set.
	 * @param player Optionally, the player to target.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function setRawValue(name:String, value:Float, player:Int = -1, field:Int = -1)
	{
		requestRender(__modifierNeedsRender(name));
		iteratePlayfields((pf) -> pf.setRawValue(name, value, player), field);
	}

	/**
	 * Gets the raw value for a specific modifier.
	 *
	 * @param name The name of the modifier.
	 * @param player The player to target.
	 * @param field Optionally, the specific playfield to target.
	 * @return The raw value for the modifier.
	 */
	public inline function getRawValue(name:String, player:Int = 0, field:Int = 0):Float
	{
		final possiblePlayfield = playfields[field];

		if (possiblePlayfield != null)
			return possiblePlayfield.getRawValue(name, player);

		return 0.;
	}

	public function getNoteSpawnTime(player:Int, fallback:Float):Float
	{
		if (!__renderRequested && !__hasExtraPlayfields() && !__hasEvents())
			return fallback;
		var result:Float = -1;
		for (playfield in playfields)
		{
			if (playfield == null)
				continue;

			final value = playfield.getPercent('spawnTime', player);
			// A positive playfield value is the requested window, not a lower bound.
			// We still return the largest window so PlayState creates enough notes for
			// every field; CtxRenderer applies each field's own window before rendering.
			final spawnTime = value > 0 ? value : fallback;
			if (spawnTime > result)
				result = spawnTime;
		}
		return result > 0 ? result : fallback;
	}

	/**
	 * NMV-style alias for setting a raw modifier value immediately from HScript.
	 */
	public inline function setValue(name:String, value:Float, player:Int = -1, field:Int = -1)
		setRawValue(name, value, player, field);

	/**
	 * NMV-style alias for reading a raw modifier value from HScript.
	 */
	public inline function getValue(name:String, player:Int = 0, field:Int = 0):Float
		return getRawValue(name, player, field);

	/**
	 * Adds an event to all playfields or a specific one.
	 *
	 * @param event The event to add.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function addEvent(event:Event, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.addEvent(event), field);
	}

	/**
	 * Sets a specific value at a certain beat for all playfields or a specific one.
	 *
	 * @param name The name of the value.
	 * @param beat The beat at which the value should be set.
	 * @param value The value to set.
	 * @param player Optionally, the player to target.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function set(name:String, beat:Float, value:Float, player:Int = -1, field:Int = -1)
	{
		requestRender(__modifierNeedsRender(name));
		iteratePlayfields((pf) -> pf.set(name, beat, value, player), field);
	}

	/**
	 * NMV-style scheduled set: queueSet(beat, name, value, player, field).
	 */
	public inline function queueSet(beat:Float, name:String, value:Float, player:Int = -1, field:Int = -1)
		set(name, beat, value, player, field);

	/**
	 * NMV uses P variants for percentage-style mods; Plus stores the same timeline value here.
	 */
	public inline function queueSetP(beat:Float, name:String, value:Float, player:Int = -1, field:Int = -1)
		queueSet(beat, name, value, player, field);

	/**
	 * Applies easing to a modifier.
	 *
	 * @param name The name of the modifier.
	 * @param beat The beat at which to start easing.
	 * @param length The length of the easing.
	 * @param value The final value after easing.
	 * @param easeFunc The easing function to use.
	 * @param player Optionally, the player to target.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function ease(name:String, beat:Float, length:Float, value:Float = 1, easeFunc:EaseFunction, player:Int = -1, field:Int = -1)
	{
		requestRender(__modifierNeedsRender(name));
		iteratePlayfields((pf) -> pf.ease(name, beat, length, value, easeFunc, player), field);
	}

	/**
	 * NMV-style scheduled ease: queueEase(startBeat, endBeat, name, value, ease, player, field).
	 */
	public inline function queueEase(beat:Float, endBeat:Float, name:String, value:Float, easeName:String = 'linear', player:Int = -1, field:Int = -1)
		ease(name, beat, endBeat - beat, value, LuaUtils.getTweenEaseByString(easeName), player, field);

	/**
	 * NMV uses P variants for percentage-style mods; Plus stores the same timeline value here.
	 */
	public inline function queueEaseP(beat:Float, endBeat:Float, name:String, value:Float, easeName:String = 'linear', player:Int = -1, field:Int = -1)
		queueEase(beat, endBeat, name, value, easeName, player, field);

	/**
	 * Adds easing to a modifier.
	 *
	 * @param name The name of the modifier.
	 * @param beat The beat at which to start easing.
	 * @param length The length of the easing.
	 * @param value The value to apply after easing.
	 * @param easeFunc The easing function to use.
	 * @param player Optionally, the player to target.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function add(name:String, beat:Float, length:Float, value:Float = 1, easeFunc:EaseFunction, player:Int = -1, field:Int = -1)
	{
		requestRender(__modifierNeedsRender(name));
		iteratePlayfields((pf) -> pf.add(name, beat, length, value, easeFunc, player), field);
	}

	/**
	 * Sets and adds a value to a modifier.
	 *
	 * @param name The name of the modifier.
	 * @param beat The beat at which the value should be set.
	 * @param value The value to set.
	 * @param player Optionally, the player to target.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function setAdd(name:String, beat:Float, value:Float, player:Int = -1, field:Int = -1)
	{
		requestRender(__modifierNeedsRender(name));
		iteratePlayfields((pf) -> pf.setAdd(name, beat, value, player), field);
	}

	/**
	 * Adds a repeater event for all playfields or a specific one.
	 *
	 * @param beat The beat at which the repeater starts.
	 * @param length The length of the repeat action.
	 * @param callback The callback function to execute.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function repeater(beat:Float, length:Float, callback:Event->Void, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.repeater(beat, length, callback), field);
	}

	/**
	 * Adds a callback event for all playfields or a specific one.
	 *
	 * @param beat The beat at which the callback will be triggered.
	 * @param callback The callback function to execute.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function callback(beat:Float, callback:Event->Void, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.callback(beat, callback), field);
	}

	/**
	 * NMV-style one-shot callback.
	 */
	public inline function queueFuncOnce(beat:Float, callback:CallbackEvent->Void, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.scheduleCallback(beat, (event) -> callback(event)), field);
	}

	/**
	 * NMV-style ranged callback. The callback receives the event and current beat.
	 */
	public inline function queueFunc(beat:Float, endBeat:Float, callback:CallbackEvent->Float->Void, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.repeater(beat, endBeat - beat, (event) -> callback(event, Manager.currentBeat())), field);
	}

	/**
	 * Schedules a callback to run once at a specific beat (alias for callback).
	 *
	 * @param beat The beat at which the callback will be triggered.
	 * @param callback The callback function to execute.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function scheduleCallback(beat:Float, callback:Event->Void, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.scheduleCallback(beat, callback), field);
	}

	/**
	 * Creates a node linking inputs and outputs to a function.
	 *
	 * @param input The list of input names.
	 * @param output The list of output names.
	 * @param func The function to execute for the node.
	 * @param field Optionally, the specific playfield to target.
	 */
	public inline function node(input:Array<String>, output:Array<String>, func:NodeFunction, field:Int = -1)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.node(input, output, func), field);
	}

	/**
	 * Creates an alias for a given modifier.
	 *
	 * @param name The original modifier name.
	 * @param alias The alias name.
	 * @param field The specific playfield to apply the alias to.
	 */
	public inline function alias(name:String, alias:String, field:Int)
	{
		requestRender();
		iteratePlayfields((pf) -> pf.alias(name, alias), field);
	}

	/**
	 * Creates and adds a new playfield to the Manager.
	 */
	public function addPlayfield(?name:String, ?beat:Float):Int
	{
		if (beat != null && !Math.isNaN(beat))
		{
			requestRender();
			__scheduledPlayfieldOps.push({
				beat: beat,
				add: true,
				name: __normalizePlayfieldName(name),
				field: -1
			});
			if (name != null)
				__getOrCreateNamedPlayfield(name);
			return -1;
		}

		if (name == null || name.trim().length <= 0)
		{
			requestRender(playfields.length > 0);
			playfields.push(new PlayField());
			return playfields.length - 1;
		}

		requestRender();
		final entry = __getOrCreateNamedPlayfield(name);
		__activateNamedPlayfield(entry);
		return __findPlayfieldIndex(entry.playfield);
	}

	/** Creates a named field that affects only one StrumLine. */
	public function addPlayerPlayfield(name:String, player:Int):Null<PlayField>
	{
		if (name == null || name.trim().length == 0 || player < 0 || player >= 31 || getNamedPlayfield(name) != null)
			return null;

		addPlayfield(name);
		final playfield = getNamedPlayfield(name);
		if (playfield != null)
			playfield.playerMask = 1 << player;
		return playfield;
	}

	public function removePlayfield(field:Int, ?beat:Float):Bool
	{
		if (field <= 0)
			return false;

		requestRender();

		if (beat != null && !Math.isNaN(beat))
		{
			__scheduledPlayfieldOps.push({
				beat: beat,
				add: false,
				name: null,
				field: field
			});
			return true;
		}

		return __removePlayfieldAt(field);
	}

	public function removeNamedPlayfield(name:String, ?beat:Float):Bool
	{
		final key = __normalizePlayfieldName(name);
		if (key == null)
			return false;

		if (beat != null && !Math.isNaN(beat))
		{
			__scheduledPlayfieldOps.push({
				beat: beat,
				add: false,
				name: key,
				field: -1
			});
			return true;
		}

		return __removeNamedPlayfieldNow(key);
	}

	/**
	 * Adds a playfield to the Manager.
	 */
	public inline function appendPlayfield(playfield:PlayField)
	{
		requestRender();
		playfields.push(playfield);
	}

	/**
	 * Updates all playfields in the game loop.
	 *
	 * @param elapsed The time elapsed since the last update.
	 */
	override function update(elapsed:Float):Void
	{
		if (!__primary)
			return;

		// The renderer suppresses native sprites after emitting their triangle
		// commands. Restore them before gameplay objects update so dependent
		// objects (hold covers, splashes, etc.) never copy that temporary false.
		if (renderer != null)
			renderer.restoreSuppressedVisibility();

		if (!__hasRuntimeWork())
			return;

		super.update(elapsed);

		beginFrame(true);

		iteratePlayfields(pf -> pf.update(elapsed));
	}

	public function refreshFrameState():Void
	{
		if (!__primary)
			return;

		beginFrame(false);
	}

	function beginFrame(applySchedule:Bool):Void
	{
		__frameToken++;
		final songPos = songPosition();
		final beat = currentBeat();
		if (preview != null)
		{
			cacheReceptors(preview.opponentStrums, 0);
			cacheReceptors(preview.playerStrums, 1);
		}
		else if (PlayState.instance != null)
		{
			frameScrollSpeed = PlayState.instance.songSpeed * 0.45;
			for (line in PlayState.instance.strumLines)
				cacheReceptors(line.receptors, line.index);
		}
		if (applySchedule) __updateScheduledPlayfieldOps(beat);
		iteratePlayfields(pf -> pf.beginFrame(__frameToken, songPos, beat));
	}

	public function prepareReceptorsForDraw():Void
	{
		final state = PlayState.instance;
		if (!__primary || !exists || !visible || renderer == null || state == null
			|| state.strumLineNotes == null || !shouldRenderModchart()) return;
		renderer.suppressManagedReceptors(state.strumLineNotes.members, playfields);
	}

	/**
	 * Draws all playfields, sorting them by z-order before drawing.
	 */
	override function draw():Void
	{
		final shouldRender = __primary && renderer != null && shouldRenderModchart();

		if (!shouldRender)
		{
			if (__wasRendering && renderer != null)
				renderer.restoreSuppressedVisibility();
			__wasRendering = false;
			return;
		}

		__wasRendering = true;
		final collectStart = renderer.collectDebugStats ? haxe.Timer.stamp() : 0.0;
		final playerItems = renderer.collectItems();
		if (renderer.collectDebugStats)
			renderer.dbgCollectMs = (haxe.Timer.stamp() - collectStart) * 1000.0;

		if (playerItems == null)
			return;
		renderer.emit(playerItems, playfields);
	}

	private function shouldRenderModchart():Bool
	{
		final state = PlayState.instance;
		if (preview == null && state != null && (!state.modchartManagerEnabled || !state.modchartControlsStrumRender))
			return false;

		return Config.RENDER_ARROW_PATHS || __hasExtraPlayfields() || (__renderRequested && __hasRenderableModchartContent) || __hasRenderableEvents();
	}

	public inline function isRenderingNotes():Bool
		return __primary && exists && visible && renderer != null && shouldRenderModchart();

	private inline function __hasRuntimeWork():Bool
	{
		return Config.RENDER_ARROW_PATHS || __renderRequested || __scheduledPlayfieldOps.length > 0 || __hasExtraPlayfields() || __hasEvents();
	}

	public inline function hasRuntimeWork():Bool return __hasRuntimeWork();

	private function __hasExtraPlayfields():Bool
	{
		var count = 0;
		for (playfield in playfields)
		{
			if (playfield == null)
				continue;

			count++;
			if (count > 1)
				return true;
		}
		return false;
	}

	private function __hasEvents():Bool
	{
		for (playfield in playfields)
		{
			if (playfield != null && playfield.events.totalEvents > 0)
				return true;
		}
		return false;
	}

	private function __hasRenderableEvents():Bool
	{
		for (playfield in playfields)
		{
			if (playfield != null && playfield.events.hasRenderableEvents())
				return true;
		}
		return false;
	}

	/**
	 * Destroys all playfields and cleans up.
	 */
	override function destroy():Void
	{
		super.destroy();

		if (!__primary)
		{
			if (instance == this)
				instance = null;
			return;
		}
		__primary = false;

		iteratePlayfields(pf ->
		{
			pf.destroy();
		});

		for (entry in __namedPlayfields)
		{
			if (!entry.active)
				entry.playfield.destroy();
		}
		__namedPlayfields = new StringMap();
		__scheduledPlayfieldOps.resize(0);
		__scheduledModifierOps.resize(0);
		if (renderer != null)
			renderer.dispose();
		renderer = null;
		if (instance == this)
			instance = null;
	}

	private inline function __normalizePlayfieldName(name:Null<String>):Null<String>
	{
		if (name == null)
			return null;

		final trimmed = name.trim();
		return trimmed.length > 0 ? trimmed.toLowerCase() : null;
	}

	private function __getOrCreateNamedPlayfield(name:String):ManagedPlayfield
	{
		final key = __normalizePlayfieldName(name);
		var entry = __namedPlayfields.get(key);
		if (entry != null)
			return entry;

		final playfield = new PlayField();
		playfield.displayName = name.trim();
		entry = new ManagedPlayfield(key, playfield);
		__namedPlayfields.set(key, entry);
		return entry;
	}

	private function __activateNamedPlayfield(entry:ManagedPlayfield):Void
	{
		if (entry == null || entry.active)
			return;

		playfields.push(entry.playfield);
		entry.active = true;
		for (modifier in entry.pendingModifiers)
			entry.playfield.addModifier(modifier);
		entry.pendingModifiers.resize(0);
	}

	private function __findPlayfieldIndex(playfield:PlayField):Int
	{
		for (index => entry in playfields)
		{
			if (entry == playfield)
				return index;
		}
		return -1;
	}

	private function __removePlayfieldAt(field:Int):Bool
	{
		if (field < 0 || field >= playfields.length)
			return false;

		final playfield = playfields[field];
		if (playfield == null)
			return false;

		playfields[field] = null;
		if (playfield.displayName != null)
			__namedPlayfields.remove(__normalizePlayfieldName(playfield.displayName));
		playfield.destroy();
		return true;
	}

	private function __removeNamedPlayfieldNow(name:String):Bool
	{
		final entry = __namedPlayfields.get(name);
		if (entry == null)
			return false;

		if (entry.active)
		{
			final field = __findPlayfieldIndex(entry.playfield);
			if (field != -1)
				playfields[field] = null;
		}

		entry.active = false;
		entry.playfield.destroy();
		__namedPlayfields.remove(name);
		return true;
	}

	private function __deactivateNamedPlayfield(name:String):Bool
	{
		final entry = __namedPlayfields.get(name);
		if (entry == null || !entry.active)
			return false;

		final field = __findPlayfieldIndex(entry.playfield);
		if (field != -1)
			playfields[field] = null;
		entry.active = false;
		return true;
	}

	private function __hasLaterNamedAdd(name:String, beat:Float):Bool
	{
		for (operation in __scheduledPlayfieldOps)
			if (operation.add && operation.name == name && operation.beat >= beat)
				return true;
		return false;
	}

	private function __updateScheduledPlayfieldOps(curBeat:Float):Void
	{
		var index = 0;
		while (index < __scheduledPlayfieldOps.length)
		{
			final operation = __scheduledPlayfieldOps[index];
			if (curBeat < operation.beat)
			{
				index++;
				continue;
			}

			if (operation.add)
			{
				if (operation.name == null)
				{
					playfields.push(new PlayField());
				}
				else
				{
					final entry = __namedPlayfields.get(operation.name);
					if (entry != null)
						__activateNamedPlayfield(entry);
				}
			}
			else if (operation.name != null)
			{
				if (__hasLaterNamedAdd(operation.name, operation.beat))
					__deactivateNamedPlayfield(operation.name);
				else
					__removeNamedPlayfieldNow(operation.name);
			}
			else
			{
				__removePlayfieldAt(operation.field);
			}

			__scheduledPlayfieldOps.splice(index, 1);
		}

		// Process modifier registration after playfield operations. This allows
		// addPlayfield(beat) followed by addModifier(name, field, beat).
		index = 0;
		while (index < __scheduledModifierOps.length)
		{
			final operation = __scheduledModifierOps[index];
			if (curBeat < operation.beat)
			{
				index++;
				continue;
			}

			if (operation.target != null)
				operation.target.addModifier(operation.name);
			else
				iteratePlayfields((pf) -> pf.addModifier(operation.name), operation.field);
			__scheduledModifierOps.splice(index, 1);
		}
	}

	// Constants for hold and arrow sizes
	public static var HOLD_SIZE:Float = 50 * 0.7;
	public static var HOLD_SIZEDIV2:Float = (50 * 0.7) * 0.5;
	public static var ARROW_SIZE:Float = 160 * 0.7;
	public static var ARROW_SIZEDIV2:Float = (160 * 0.7) * 0.5;
}

