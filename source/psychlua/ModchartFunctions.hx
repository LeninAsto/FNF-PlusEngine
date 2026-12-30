package psychlua;

import modchart.theoh.Manager;
import modchart.theoh.backend.core.ArrowData;
import modchart.theoh.backend.core.ModifierOutput;
import modchart.theoh.backend.core.VisualParameters;
import modchart.theoh.backend.math.Vector3;
import modchart.theoh.backend.util.ModchartUtil;
import modchart.theoh.Config;
import modchart.theoh.engine.PlayField;
import modchart.theoh.engine.modifiers.LuaModifier;
import modchart.theoh.engine.modifiers.list.PathModifier;
import modchart.theoh.engine.modifiers.list.PathModifier.PathNode;
import psychlua.backend.FunkinLua;
import backend.Song;
import backend.Controls;
import flixel.tweens.FlxEase;
import flixel.input.keyboard.FlxKey;

using StringTools;

class ModchartFunctions
{
	static final __luaArrowPoint:FlxPoint = FlxPoint.get();
	static final __luaArrowData:ArrowData = {
		hitTime: 0,
		distance: 0,
		sourceTime: 0,
		lane: 0,
		player: 0,
		isTapArrow: false,
		straightHolds: false,
		isHoldBody: false
	};

	public static function getRenderedStrumPosition(strum:FlxSprite, ?field:Dynamic = -1):Null<FlxPoint>
	{
		if (strum == null || Manager.instance == null || !Manager.instance.isRenderingNotes())
			return null;

		final playfields = Manager.instance.playfields;
		if (playfields == null || playfields.length == 0)
			return null;

		final note:objects.Note = strum is objects.Note ? cast strum : null;
		final receptor = note == null ? ModchartUtil.receptorOf(strum) : null;
		if (note == null && receptor == null) return null;
		final player = note != null ? ModchartUtil.notePlayer(note) : receptor.strumLineIndex;
		var targetField = resolveFieldIndex(field, -1);
		if (targetField < 0)
			targetField = playfields.length > 1 ? Std.int(Math.min(player, playfields.length - 1)) : 0;

		if (targetField < 0 || targetField >= playfields.length)
			return null;

		final playfield = playfields[targetField];
		if (playfield == null)
			return null;

		final lane = note != null ? note.noteData : receptor.noteData;
		final songPos = Manager.songPosition();
		final sourceTime = note != null ? note.strumTime : strum is objects.StrumNote ? 0.0 : songPos;
		var arrowTime = sourceTime;
		var arrowDiff = arrowTime - songPos;
		final centered2 = playfield.getPercent('centered2', player);
		final isTapArrow = note != null;

		if (isTapArrow)
		{
			arrowDiff += FlxG.height * 0.25 * centered2;
		}
		else
		{
			arrowTime = songPos + (FlxG.height * 0.25 * centered2);
			arrowDiff = arrowTime - songPos;
		}

		__luaArrowData.hitTime = arrowTime;
		__luaArrowData.distance = arrowDiff;
		__luaArrowData.sourceTime = sourceTime;
		__luaArrowData.strumTime = isTapArrow ? __luaArrowData.sourceTime : songPos;
		__luaArrowData.sampleTime = __luaArrowData.strumTime;
		__luaArrowData.lane = lane;
		__luaArrowData.player = player;
		__luaArrowData.hitten = note != null && note.wasGoodHit;
		__luaArrowData.isTapArrow = isTapArrow;
		__luaArrowData.isHoldBody = false;

		final arrowPosition = new openfl.geom.Vector3D(Manager.instance.receptorPositionX(lane, player) + Manager.ARROW_SIZEDIV2,
			Manager.instance.receptorPositionY(lane, player) + Manager.ARROW_SIZEDIV2, 0);
		final output = playfield.getReceptorPath(arrowPosition, __luaArrowData);

		__luaArrowPoint.set(output.pos.x - Manager.ARROW_SIZEDIV2, output.pos.y - Manager.ARROW_SIZEDIV2);
		return __luaArrowPoint;
	}

	// Reused scratch storage for scripts attaching HUD elements to a projected strum.
	static final __framePosition:Vector3 = new Vector3();
	static final __frameProjected:Vector3 = new Vector3();
	static final __frameVisuals:VisualParameters = {};
	static final __frameOutput:ModifierOutput = {pos: __frameProjected, visuals: __frameVisuals};
	static final __frameAxis:Vector3 = new Vector3();
	static final __frameRotated:Vector3 = new Vector3();
	static final __frameFieldRotated:Vector3 = new Vector3();
	static final __frameSample:Vector3 = new Vector3();

	/** Sample the projected position and local screen axes without per-frame allocations. */
	@:keep public static function getRenderedStrumFrame(strum:FlxSprite, field:Int, result:Dynamic):Bool
	{
		if (strum == null || result == null || Manager.instance == null)
			return false;
		final fields = Manager.instance.playfields;
		if (fields == null || field < 0 || field >= fields.length || fields[field] == null) return false;
		final playfield = fields[field];
		final note:objects.Note = strum is objects.Note ? cast strum : null;
		final receptor = note == null ? ModchartUtil.receptorOf(strum) : null;
		if (note == null && receptor == null) return false;
		final player = note != null ? ModchartUtil.notePlayer(note) : receptor.strumLineIndex;
		final lane = note != null ? note.noteData : receptor.noteData;
		final songPos = Manager.songPosition();
		final isTap = note != null;
		final sourceTime = note != null ? note.strumTime : strum is objects.StrumNote ? 0.0 : songPos;
		final centered = FlxG.height * 0.25 * playfield.getPercent('centered2', player);
		final hitTime = isTap ? sourceTime : songPos + centered;
		__luaArrowData.hitTime = hitTime;
		__luaArrowData.distance = hitTime - songPos + (isTap ? centered : 0);
		__luaArrowData.sourceTime = sourceTime;
		__luaArrowData.strumTime = isTap ? sourceTime : songPos;
		__luaArrowData.sampleTime = __luaArrowData.strumTime;
		__luaArrowData.lane = lane;
		__luaArrowData.player = player;
		__luaArrowData.hitten = note != null && note.wasGoodHit;
		__luaArrowData.isTapArrow = isTap;
		__luaArrowData.isHoldBody = false;
		__framePosition.setTo(Manager.instance.receptorPositionX(lane, player) + Manager.ARROW_SIZEDIV2,
			Manager.instance.receptorPositionY(lane, player) + Manager.ARROW_SIZEDIV2, 0);
		final output = playfield.getReceptorPathInto(__framePosition, __luaArrowData, __frameOutput, __frameProjected, __frameVisuals);
		if (!Math.isFinite(output.pos.x) || !Math.isFinite(output.pos.y) || output.pos.z > 1e6) return false;
		final centerX = output.pos.x, centerY = output.pos.y;
		final vis = output.visuals;
		var xx = 0.0, xy = 0.0, yx = 0.0, yy = 0.0;
		for (axis in 0...2) {
			__frameAxis.setTo(axis == 0 ? 100 : 0, axis == 1 ? 100 : 0, 0);
			ModchartUtil.rotate3DVectorInto(__frameAxis, vis.angleX, vis.angleY, vis.angleZ + strum.angle, __frameRotated);
			__frameRotated.x *= vis.scaleX;
			__frameRotated.y *= vis.scaleY;
			ModchartUtil.rotate3DVectorInto(__frameRotated, vis.fieldAngleX, vis.fieldAngleY, vis.fieldAngleZ, __frameFieldRotated);
			final vx = __frameFieldRotated.x, vy = __frameFieldRotated.y;
			__frameSample.setTo(output.rawX + vx * vis.planeXX + vy * vis.planeYX,
				output.rawY + vx * vis.planeXY + vy * vis.planeYY,
				output.rawZ + vx * vis.planeXZ + vy * vis.planeYZ + __frameFieldRotated.z * 0.001 * Config.Z_SCALE);
			final projected = playfield.view.transformVector(__frameSample);
			if (!Math.isFinite(projected.x) || !Math.isFinite(projected.y) || projected.z > 1e6) return false;
			if (axis == 0) { xx = (projected.x - centerX) / 100; xy = (projected.y - centerY) / 100; }
			else { yx = (projected.x - centerX) / 100; yy = (projected.y - centerY) / 100; }
		}
		final sx = Math.sqrt(xx * xx + xy * xy);
		if (!Math.isFinite(sx) || sx < 0.01) return false;
		final sy = (xx * yy - xy * yx) / sx;
		if (!Math.isFinite(sy)) return false;
		result.x = centerX - Manager.ARROW_SIZEDIV2;
		result.y = centerY - Manager.ARROW_SIZEDIV2;
		result.scaleX = Math.max(0.1, Math.min(4, sx));
		result.scaleY = (sy < 0 ? -1 : 1) * Math.max(0.1, Math.min(4, Math.abs(sy)));
		result.angle = Math.atan2(xy, xx) * 180 / Math.PI;
		return true;
	}

	/** Create a reusable native follower for mod-provided popup groups. */
	@:keep public static function createCombo3DFollower(group:flixel.group.FlxSpriteGroup,
		receptors:flixel.group.FlxGroup.FlxTypedGroup<objects.StrumNote>, field:Int = 0):Combo3DFollower
		return new Combo3DFollower(group, receptors, field);

	public static function implement(funk:FunkinLua)
	{
		var lua:State = funk.lua;

		// Add modifier
		Lua_helper.add_callback(lua, "addModifier", function(name:String, ?field:Dynamic = "all", ?beat:Null<Float>)
		{
			if (Manager.instance == null)
				return;

			if (isNamedPlayfield(field))
			{
				Manager.instance.addModifierToNamedPlayfield(Std.string(field), name, beat);
				return;
			}

			Manager.instance.addModifier(name, resolveFieldIndex(field, -1), beat);
		});

		// Set modifier percent
		Lua_helper.add_callback(lua, "setPercent", function(name:String, value:Float, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;

			if (isNamedPlayfield(field))
			{
				final playfield = requireNamedPlayfield(field, 'setPercent');
				if (playfield != null)
					playfield.setPercent(name, value, player);
				return;
			}

			Manager.instance.setPercent(name, value, player, resolveFieldIndex(field, -1));
		});

		// Get modifier percent
		Lua_helper.add_callback(lua, "getPercent", function(name:String, ?player:Int = 0, ?field:Dynamic = 0):Float
		{
			if (Manager.instance == null)
				return 0.0;

			if (isNamedPlayfield(field))
			{
				final playfield = requireNamedPlayfield(field, 'getPercent', false);
				return playfield != null ? playfield.getPercent(name, player) : 0.0;
			}

			return Manager.instance.getPercent(name, player, resolveFieldIndex(field, 0));
			return 0.0;
		});

		// Set modifier raw value
		Lua_helper.add_callback(lua, "setRawValue", function(name:String, value:Float, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;

			if (isNamedPlayfield(field))
			{
				final playfield = requireNamedPlayfield(field, 'setRawValue');
				if (playfield != null)
					playfield.setRawValue(name, value, player);
				return;
			}

			Manager.instance.setRawValue(name, value, player, resolveFieldIndex(field, -1));
		});

		Lua_helper.add_callback(lua, "resetModsNow", function(?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;

			if (isNamedPlayfield(field))
			{
				final playfield = requireNamedPlayfield(field, 'resetModsNow');
				if (playfield != null)
					playfield.resetModsNow(player);
				return;
			}

			Manager.instance.resetModsNow(player, resolveFieldIndex(field, -1));
		});

		Lua_helper.add_callback(lua, "resetMods", function(beat:Float, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;

			if (isNamedPlayfield(field))
			{
				final playfield = requireNamedPlayfield(field, 'resetMods');
				if (playfield != null)
					playfield.resetMods(beat, player);
				return;
			}

			Manager.instance.resetMods(beat, player, resolveFieldIndex(field, -1));
		});

		// Get modifier raw value
		Lua_helper.add_callback(lua, "getRawValue", function(name:String, ?player:Int = 0, ?field:Dynamic = 0):Float
		{
			if (Manager.instance == null)
				return 0.0;

			if (isNamedPlayfield(field))
			{
				final playfield = requireNamedPlayfield(field, 'getRawValue', false);
				return playfield != null ? playfield.getRawValue(name, player) : 0.0;
			}

			return Manager.instance.getRawValue(name, player, resolveFieldIndex(field, 0));
			return 0.0;
		});

		// Set a value at a specific beat
		Lua_helper.add_callback(lua, "set", function(nameOrMods:Dynamic, beat:Float, ?value:Dynamic, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;

			final namedPlayfield = isNamedPlayfield(field) ? requireNamedPlayfield(field, 'set') : null;

			// Check if first parameter is a table of mods
			if (Std.isOfType(nameOrMods, String))
			{
				// Single mod: set('modname', beat, value, player, field)
				final modName:String = cast nameOrMods;
				if (namedPlayfield != null)
				{
					namedPlayfield.set(modName, beat, cast value, player);
				}
				else
				{
					Manager.instance.set(modName, beat, cast value, player, resolveFieldIndex(field, -1));
				}
			}
			else
			{
				// Multiple mods: set({mod1=100, mod2=50}, beat, player, field)
				// In this case: value becomes player, player becomes field
				final mods:Dynamic = nameOrMods;
				final actualPlayer:Int = value != null ? cast value : -1;
				final actualField:Dynamic = player != null ? player : -1;

				for (modName in Reflect.fields(mods))
				{
					final modValue:Float = Reflect.field(mods, modName);
					if (namedPlayfield != null)
						namedPlayfield.set(modName, beat, modValue, actualPlayer);
					else
						Manager.instance.set(modName, beat, modValue, actualPlayer, resolveFieldIndex(actualField, -1));
				}
			}
		});

		// Ease a modifier
		Lua_helper.add_callback(lua, "ease",
			function(nameOrMods:Dynamic, beat:Float, length:Float, ?value:Dynamic, ?easeName:String, ?player:Int = -1, ?field:Dynamic = -1)
			{
				if (Manager.instance == null)
					return;

				final namedPlayfield = isNamedPlayfield(field) ? requireNamedPlayfield(field, 'ease') : null;

				// Check if first parameter is a table of mods
				if (Std.isOfType(nameOrMods, String))
				{
					// Single mod: ease('modname', beat, length, value, ease, player, field)
					var easeFunc = getEaseFunction(easeName);
					if (namedPlayfield != null)
						namedPlayfield.ease(cast nameOrMods, beat, length, cast value, easeFunc, player);
					else
						Manager.instance.ease(cast nameOrMods, beat, length, cast value, easeFunc, player, resolveFieldIndex(field, -1));
				}
				else
				{
					// Multiple mods: ease({mod1=100, mod2=50}, beat, length, ease, player, field)
					// In this case: value becomes easeName, easeName becomes player, player becomes field
					final mods:Dynamic = nameOrMods;
					final actualEaseName:String = cast value;
					final actualPlayer:Int = easeName != null ? Std.parseInt(easeName) : -1;
					final actualField:Dynamic = player != null ? player : -1;

					var easeFunc = getEaseFunction(actualEaseName);
					for (modName in Reflect.fields(mods))
					{
						final modValue:Float = Reflect.field(mods, modName);
						if (namedPlayfield != null)
							namedPlayfield.ease(modName, beat, length, modValue, easeFunc, actualPlayer);
						else
							Manager.instance.ease(modName, beat, length, modValue, easeFunc, actualPlayer, resolveFieldIndex(actualField, -1));
					}
				}
			});

		// Add with easing
		Lua_helper.add_callback(lua, "add",
			function(nameOrMods:Dynamic, beat:Float, length:Float, ?value:Dynamic, ?easeName:String, ?player:Int = -1, ?field:Dynamic = -1)
			{
				if (Manager.instance == null)
					return;

				final namedPlayfield = isNamedPlayfield(field) ? requireNamedPlayfield(field, 'add') : null;

				// Check if first parameter is a table of mods
				if (Std.isOfType(nameOrMods, String))
				{
					// Single mod: add('modname', beat, length, value, ease, player, field)
					var easeFunc = getEaseFunction(easeName);
					if (namedPlayfield != null)
						namedPlayfield.add(cast nameOrMods, beat, length, cast value, easeFunc, player);
					else
						Manager.instance.add(cast nameOrMods, beat, length, cast value, easeFunc, player, resolveFieldIndex(field, -1));
				}
				else
				{
					// Multiple mods: add({mod1=100, mod2=50}, beat, length, ease, player, field)
					// In this case: value becomes easeName, easeName becomes player, player becomes field
					final mods:Dynamic = nameOrMods;
					final actualEaseName:String = cast value;
					final actualPlayer:Int = easeName != null ? Std.parseInt(easeName) : -1;
					final actualField:Dynamic = player != null ? player : -1;

					var easeFunc = getEaseFunction(actualEaseName);
					for (modName in Reflect.fields(mods))
					{
						final modValue:Float = Reflect.field(mods, modName);
						if (namedPlayfield != null)
							namedPlayfield.add(modName, beat, length, modValue, easeFunc, actualPlayer);
						else
							Manager.instance.add(modName, beat, length, modValue, easeFunc, actualPlayer, resolveFieldIndex(actualField, -1));
					}
				}
			});

		// SetAdd helper
		Lua_helper.add_callback(lua, "setAdd", function(nameOrMods:Dynamic, beat:Float, ?value:Dynamic, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;

			final namedPlayfield = isNamedPlayfield(field) ? requireNamedPlayfield(field, 'setAdd') : null;

			// Check if first parameter is a table of mods
			if (Std.isOfType(nameOrMods, String))
			{
				// Single mod: setAdd('modname', beat, value, player, field)
				if (namedPlayfield != null)
					namedPlayfield.setAdd(cast nameOrMods, beat, cast value, player);
				else
					Manager.instance.setAdd(cast nameOrMods, beat, cast value, player, resolveFieldIndex(field, -1));
			}
			else
			{
				// Multiple mods: setAdd({mod1=100, mod2=50}, beat, player, field)
				// In this case: value becomes player, player becomes field
				final mods:Dynamic = nameOrMods;
				final actualPlayer:Int = value != null ? cast value : -1;
				final actualField:Dynamic = player != null ? player : -1;

				for (modName in Reflect.fields(mods))
				{
					final modValue:Float = Reflect.field(mods, modName);
					if (namedPlayfield != null)
						namedPlayfield.setAdd(modName, beat, modValue, actualPlayer);
					else
						Manager.instance.setAdd(modName, beat, modValue, actualPlayer, resolveFieldIndex(actualField, -1));
				}
			}
		});

		// Add new playfield
		Lua_helper.add_callback(lua, "addPlayfield", function(?nameOrBeat:Dynamic = null, ?beat:Null<Float>)
		{
			if (Manager.instance == null)
				return;

			var name:Null<String> = null;
			var targetBeat:Null<Float> = null;

			if (Std.isOfType(nameOrBeat, String))
			{
				var text = Std.string(nameOrBeat).trim();
				var parsedBeat = toFloat(text, Math.NaN);
				if (beat == null && !Math.isNaN(parsedBeat))
					targetBeat = parsedBeat;
				else if (text.length > 0)
					name = text;
			}
			else if (nameOrBeat != null)
				targetBeat = toFloat(nameOrBeat, Math.NaN);

			if (beat != null)
				targetBeat = beat;

			if (targetBeat != null && Math.isNaN(targetBeat))
				targetBeat = null;

			Manager.instance.addPlayfield(name, targetBeat);
		});

		Lua_helper.add_callback(lua, "removePlayfield", function(fieldOrName:Dynamic, ?beat:Null<Float>)
		{
			if (Manager.instance == null || fieldOrName == null)
				return;

			final targetBeat:Null<Float> = beat;
			if (isNamedPlayfield(fieldOrName))
				Manager.instance.removeNamedPlayfield(Std.string(fieldOrName).trim(), targetBeat);
			else
				Manager.instance.removePlayfield(resolveFieldIndex(fieldOrName, -1), targetBeat);
		});

		// Create alias for a modifier
		Lua_helper.add_callback(lua, "alias", function(name:String, aliasName:String, field:Dynamic)
		{
			if (Manager.instance == null)
				return;

			if (isNamedPlayfield(field))
			{
				final playfield = requireNamedPlayfield(field, 'alias');
				if (playfield != null)
					playfield.alias(name, aliasName);
				return;
			}

			Manager.instance.alias(name, aliasName, resolveFieldIndex(field, -1));
		});

		// Useful constants
		Lua_helper.add_callback(lua, "getHoldSize", function():Float
		{
			return Manager.HOLD_SIZE;
		});

		Lua_helper.add_callback(lua, "getHoldSizeDiv2", function():Float
		{
			return Manager.HOLD_SIZEDIV2;
		});

		Lua_helper.add_callback(lua, "getArrowSize", function():Float
		{
			return Manager.ARROW_SIZE;
		});

		Lua_helper.add_callback(lua, "getArrowSizeDiv2", function():Float
		{
			return Manager.ARROW_SIZEDIV2;
		});

		// Callback event: execute a function on a specific beat
		Lua_helper.add_callback(lua, "callback", function(beat:Float, funcName:String, ?field:Dynamic = -1)
		{
			if (Manager.instance != null)
			{
				if (isNamedPlayfield(field))
				{
					final playfield = requireNamedPlayfield(field, 'callback');
					if (playfield != null)
						playfield.callback(beat, function(event)
						{
							funk.call(funcName, []);
						});
				}
				else
				{
					Manager.instance.callback(beat, function(event)
					{
						funk.call(funcName, []); // Do not pass the event object to Lua
					}, resolveFieldIndex(field, -1));
				}
			}
		});

		// Schedule a callback to run once on a specific beat (alias for callback)
		Lua_helper.add_callback(lua, "scheduleCallback", function(beat:Float, funcName:String, ?field:Dynamic = -1)
		{
			if (Manager.instance != null)
			{
				if (isNamedPlayfield(field))
				{
					final playfield = requireNamedPlayfield(field, 'scheduleCallback');
					if (playfield != null)
						playfield.scheduleCallback(beat, function(event)
						{
							funk.call(funcName, []);
						});
				}
				else
				{
					Manager.instance.scheduleCallback(beat, function(event)
					{
						funk.call(funcName, []); // Do not pass the event object to Lua
					}, resolveFieldIndex(field, -1));
				}
			}
		});

		// Repeater event: execute a function repeatedly for a duration
		Lua_helper.add_callback(lua, "repeater", function(beat:Float, length:Float, funcName:String, ?field:Dynamic = -1)
		{
			if (Manager.instance != null)
			{
				if (isNamedPlayfield(field))
				{
					final playfield = requireNamedPlayfield(field, 'repeater');
					if (playfield != null)
						playfield.repeater(beat, length, function(event)
						{
							funk.call(funcName, []);
						});
				}
				else
				{
					Manager.instance.repeater(beat, length, function(event)
					{
						funk.call(funcName, []); // Do not pass the event object to Lua
					}, resolveFieldIndex(field, -1));
				}
			}
		});

		// Add scripted (custom) modifier
		Lua_helper.add_callback(lua, "addScriptedModifier", function(name:String, modifierInstance:Dynamic, ?field:Dynamic = -1)
		{
			if (Manager.instance != null && modifierInstance != null)
			{
				// `modifierInstance` must be an instance of `Modifier` created via Lua/HScript
				if (isNamedPlayfield(field))
				{
					final playfield = requireNamedPlayfield(field, 'addScriptedModifier');
					if (playfield != null)
						playfield.addScriptedModifier(name, modifierInstance);
				}
				else
				{
					Manager.instance.addScriptedModifier(name, modifierInstance, resolveFieldIndex(field, -1));
				}
			}
		});

		Lua_helper.add_callback(lua, "createModifier", function(name:String, ?options:Dynamic = null, ?field:Dynamic = -1)
		{
			return createLuaModifier(funk, name, options, field);
		});

		Lua_helper.add_callback(lua, "createLuaModifier", function(name:String, ?options:Dynamic = null, ?field:Dynamic = -1)
		{
			return createLuaModifier(funk, name, options, field);
		});

		Lua_helper.add_callback(lua, "registerMod", function(name:String, ?options:Dynamic = null, ?field:Dynamic = -1)
		{
			return createLuaModifier(funk, name, options, field);
		});

		Lua_helper.add_callback(lua, "registerModifier", function(name:String, ?options:Dynamic = null, ?field:Dynamic = -1)
		{
			return createLuaModifier(funk, name, options, field);
		});

		Lua_helper.add_callback(lua, "quickRegister", function(name:String, ?options:Dynamic = null, ?field:Dynamic = -1)
		{
			return createLuaModifier(funk, name, options, field);
		});

		Lua_helper.add_callback(lua, "makeVector3", function(?x:Float = 0, ?y:Float = 0, ?z:Float = 0, ?w:Float = 0):Dynamic
		{
			return new modchart.theoh.backend.math.Vector3(x, y, z, w);
		});

		// Create a node: bind inputs and outputs through a function
		Lua_helper.add_callback(lua, "node", function(inputs:Array<String>, outputs:Array<String>, funcName:String, ?field:Dynamic = -1)
		{
			if (Manager.instance != null)
			{
				final nodeFunc = function(curInput:Array<Float>, curOutput:Int):Array<Float>
				{
					// Call the Lua function with the input values
					var result:Dynamic = funk.call(funcName, [curInput]);
					// Return result as an array of floats, or an array with `curOutput` if missing
					if (result != null && Std.isOfType(result, Array))
					{
						return cast result;
					}
					return [curOutput]; // Default to an array containing `curOutput`
				};

				if (isNamedPlayfield(field))
				{
					final playfield = requireNamedPlayfield(field, 'node');
					if (playfield != null)
						playfield.node(inputs, outputs, nodeFunc);
				}
				else
				{
					Manager.instance.node(inputs, outputs, nodeFunc, resolveFieldIndex(field, -1));
				}
			}
		});

		// Path helpers work with any PathModifier, such as arrowshape or path.
		Lua_helper.add_callback(lua, "setModifierPath", function(modName:String, nodes:Array<Dynamic>, ?field:Dynamic = -1, ?lane:Int = -1)
		{
			if (Manager.instance == null)
				return;
			final parsed = parsePathNodes(nodes);
			if (isNamedPlayfield(field))
			{
				final named = requireNamedPlayfield(field, 'setModifierPath');
				if (named == null)
					return;
				setPath(named, modName, parsed, lane, 'setModifierPath');
				return;
			}
			final fieldIndex = resolveFieldIndex(field, -1);

			if (fieldIndex == -1)
			{
				for (pf in Manager.instance.playfields)
				{
					if (pf == null)
						continue;

					final mod = pf.modifiers.modifiers.get(modName.toLowerCase());
					if (mod == null || !Std.isOfType(mod, PathModifier))
						continue;

					if (lane >= 0)
						cast(mod, PathModifier).loadPathForLane(parsed, lane);
					else
						cast(mod, PathModifier).loadPath(parsed);
				}
				return;
			}

			final pf = resolvePlayfield(fieldIndex, 0, 'setModifierPath');
			if (pf == null)
				return;

			setPath(pf, modName, parsed, lane, 'setModifierPath');
		});

		Lua_helper.add_callback(lua, "setBezierPath", function(modName:String, start:Dynamic, controlA:Dynamic, controlB:Dynamic, finish:Dynamic,
				?samples:Int = 24, ?field:Dynamic = -1, ?lane:Int = -1)
		{
			if (Manager.instance == null)
				return;

			final points = parsePathNodes([start, controlA, controlB, finish]);
			if (points.length != 4)
				return;
			if (isNamedPlayfield(field))
			{
				final named = requireNamedPlayfield(field, 'setBezierPath');
				if (named != null)
					setBezier(named, modName, points[0], points[1], points[2], points[3], samples, lane, 'setBezierPath');
				return;
			}

			final fieldIndex = resolveFieldIndex(field, -1);
			if (fieldIndex == -1)
			{
				for (pf in Manager.instance.playfields)
					if (pf != null)
						setBezier(pf, modName, points[0], points[1], points[2], points[3], samples, lane, 'setBezierPath', false);
				return;
			}

			final pf = resolvePlayfield(fieldIndex, 0, 'setBezierPath');
			if (pf != null)
				setBezier(pf, modName, points[0], points[1], points[2], points[3], samples, lane, 'setBezierPath');
		});


		Lua_helper.add_callback(lua, "setModifierPathOffset", function(modName:String, x:Float, y:Float, ?z:Float = 0, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;
			if (isNamedPlayfield(field))
			{
				final named = requireNamedPlayfield(field, 'setModifierPathOffset');
				if (named != null)
					setPathOffset(named, modName, x, y, z, 'setModifierPathOffset');
				return;
			}

			final fieldIndex = resolveFieldIndex(field, -1);
			if (fieldIndex == -1)
			{
				for (pf in Manager.instance.playfields)
				{
					if (pf == null)
						continue;

					final mod = pf.modifiers.modifiers.get(modName.toLowerCase());
					if (mod != null && Std.isOfType(mod, PathModifier))
						cast(mod, PathModifier).pathOffset.setTo(x, y, z);
				}
				return;
			}

			final pf = resolvePlayfield(fieldIndex, 0, 'setModifierPathOffset');
			if (pf == null)
				return;

			setPathOffset(pf, modName, x, y, z, 'setModifierPathOffset');
		});

		Lua_helper.add_callback(lua, "setModifierPathBound", function(modName:String, bound:Float, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;
			if (isNamedPlayfield(field))
			{
				final named = requireNamedPlayfield(field, 'setModifierPathBound');
				if (named != null)
					setPathBound(named, modName, bound, 'setModifierPathBound');
				return;
			}

			final fieldIndex = resolveFieldIndex(field, -1);
			if (fieldIndex == -1)
			{
				for (pf in Manager.instance.playfields)
				{
					if (pf == null)
						continue;

					final mod = pf.modifiers.modifiers.get(modName.toLowerCase());
					if (mod != null && Std.isOfType(mod, PathModifier))
						cast(mod, PathModifier).setPathBound(bound);
				}
				return;
			}

			final pf = resolvePlayfield(fieldIndex, 0, 'setModifierPathBound');
			if (pf == null)
				return;

			setPathBound(pf, modName, bound, 'setModifierPathBound');
		});

		// Removes lane-specific overrides so the global path becomes authoritative
		// again. Useful when a chart switches from independent rails to one path.
		Lua_helper.add_callback(lua, "clearModifierLanePaths", function(modName:String, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;
			if (isNamedPlayfield(field))
			{
				final named = requireNamedPlayfield(field, 'clearModifierLanePaths');
				if (named != null)
					clearPathLanes(named, modName);
				return;
			}

			final fieldIndex = resolveFieldIndex(field, -1);
			if (fieldIndex == -1)
			{
				for (pf in Manager.instance.playfields)
				{
					if (pf == null)
						continue;
					final mod = pf.modifiers.modifiers.get(modName.toLowerCase());
					if (mod != null && Std.isOfType(mod, PathModifier))
						cast(mod, PathModifier).clearLanePaths();
				}
				return;
			}

			final pf = resolvePlayfield(fieldIndex, 0, 'clearModifierLanePaths');
			if (pf == null)
				return;
			final mod = pf.modifiers.modifiers.get(modName.toLowerCase());
			if (mod != null && Std.isOfType(mod, PathModifier))
				cast(mod, PathModifier).clearLanePaths();
		});

		Lua_helper.add_callback(lua, "changeControls", function(bindings:Dynamic)
		{
			applyGameplayControlsSafe(bindings, 'changeControls');
		});
		Lua_helper.add_callback(lua, "applyGameplayControls", function(bindings:Dynamic)
		{
			applyGameplayControlsSafe(bindings, 'applyGameplayControls');
		});

		Lua_helper.add_callback(lua, "restoreControls", restoreGameplayControlsSafe);
		Lua_helper.add_callback(lua, "restoreGameplayControls", restoreGameplayControlsSafe);

		Lua_helper.add_callback(lua, "getGameplayControls", function():Dynamic
		{
			final result:Dynamic = {};
			if (Controls.instance == null)
				return result;

			for (controlName in Controls.GAMEPLAY_KEY_NAMES)
			{
				final keys = Controls.instance.getKeyboardBind(controlName);
				final keyNames:Array<String> = [];
				if (keys != null)
					for (key in keys)
						keyNames.push(Std.string(key));
				Reflect.setField(result, controlName, keyNames);
			}

			return result;
		});

		// ===== NMV / legacy compatibility aliases =====
		Lua_helper.add_callback(lua, "setValue", function(name:String, value:Float, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;
			setRawModifierValue(name, value, player, field);
		});

		Lua_helper.add_callback(lua, "getValue", function(name:String, ?player:Int = 0, ?field:Dynamic = 0):Float
		{
			return getRawModifierValue(name, player, field);
		});

		Lua_helper.add_callback(lua, "queueSet", function(beat:Float, name:String, value:Float, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance != null)
				queueSet(name, beat, value, player, field);
		});

		Lua_helper.add_callback(lua, "queueSetP", function(beat:Float, name:String, value:Float, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance != null)
				queueSet(name, beat, value, player, field);
		});

		Lua_helper.add_callback(lua, "queueEase",
			function(beat:Float, endBeat:Float, name:String, value:Float, ?easeName:String = 'linear', ?player:Int = -1, ?startValue:Dynamic = null,
					?field:Dynamic = -1)
			{
				if (Manager.instance == null)
					return;
				if (startValue != null)
					queueSet(name, beat, toFloat(startValue), player, field);
				queueEase(name, beat, endBeat - beat, value, easeName, player, field);
			});

		Lua_helper.add_callback(lua, "queueEaseP",
			function(beat:Float, endBeat:Float, name:String, value:Float, ?easeName:String = 'linear', ?player:Int = -1, ?startValue:Dynamic = null,
					?field:Dynamic = -1)
			{
				if (Manager.instance == null)
					return;
				if (startValue != null)
					queueSet(name, beat, toFloat(startValue), player, field);
				queueEase(name, beat, endBeat - beat, value, easeName, player, field);
			});

		Lua_helper.add_callback(lua, "queueFuncOnce", function(beat:Float, funcName:String, ?field:Dynamic = -1)
		{
			scheduleLuaCallback(funk, beat, funcName, field);
		});

		Lua_helper.add_callback(lua, "queueFunc", function(beat:Float, endBeat:Float, funcName:String, ?field:Dynamic = -1)
		{
			repeatLuaCallback(funk, beat, endBeat - beat, funcName, field);
		});

		Lua_helper.add_callback(lua, "getBaseX", function(lane:Int, ?player:Int = 0):Float
		{
			return Manager.instance != null ? Manager.instance.receptorPositionX(lane, player) : 0;
		});

		Lua_helper.add_callback(lua, "getBaseY", function(lane:Int, ?player:Int = 0):Float
		{
			return Manager.instance != null ? Manager.instance.receptorPositionY(lane, player) : 0;
		});

		Lua_helper.add_callback(lua, "getBaseVisPosD", function(diff:Float, ?songSpeed:Float = 1):Float
		{
			return 0.45 * diff * songSpeed;
		});

		Lua_helper.add_callback(lua, "getVisPos", function(songPosition:Float, strumTime:Float, ?songSpeed:Float = 1):Float
		{
			return -(0.45 * (songPosition - strumTime) * songSpeed);
		});

		// ===== "NOW" VARIANTS FOR USE IN CALLBACKS =====
		// These functions automatically calculate the current beat,
		// allowing you to use modcharts from onBeatHit/onStepHit/onUpdatePost

		// Set modifier percent immediately (current beat)
		Lua_helper.add_callback(lua, "setNow", function(nameOrMods:Dynamic, ?value:Dynamic, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;

			var currentBeat:Float = Conductor.songPosition / Conductor.crochet;

			// Check if first parameter is a table of mods
			if (Std.isOfType(nameOrMods, String))
			{
				// Single mod: setNow('modname', value, player, field)
				if (isNamedPlayfield(field))
				{
					final playfield = requireNamedPlayfield(field, 'setNow');
					if (playfield != null)
						playfield.set(cast nameOrMods, currentBeat, cast value, player);
				}
				else
				{
					Manager.instance.set(cast nameOrMods, currentBeat, cast value, player, resolveFieldIndex(field, -1));
				}
			}
			else
			{
				// Multiple mods: setNow({mod1=100, mod2=50}, player, field)
				final mods:Dynamic = nameOrMods;
				final actualPlayer:Int = value != null ? cast value : -1;
				final actualField:Dynamic = player != null ? player : -1;

				for (modName in Reflect.fields(mods))
				{
					final modValue:Float = Reflect.field(mods, modName);
					if (isNamedPlayfield(actualField))
					{
						final playfield = requireNamedPlayfield(actualField, 'setNow');
						if (playfield != null)
							playfield.set(modName, currentBeat, modValue, actualPlayer);
					}
					else
					{
						Manager.instance.set(modName, currentBeat, modValue, actualPlayer, resolveFieldIndex(actualField, -1));
					}
				}
			}
		});

		// Ease modifier from current beat
		Lua_helper.add_callback(lua, "easeNow",
			function(nameOrMods:Dynamic, length:Float, ?value:Dynamic, ?easeName:String, ?player:Int = -1, ?field:Dynamic = -1)
			{
				if (Manager.instance == null)
					return;

				var currentBeat:Float = Conductor.songPosition / Conductor.crochet;

				// Check if first parameter is a table of mods
				if (Std.isOfType(nameOrMods, String))
				{
					// Single mod: easeNow('modname', length, value, ease, player, field)
					var easeFunc = getEaseFunction(easeName);
					if (isNamedPlayfield(field))
					{
						final playfield = requireNamedPlayfield(field, 'easeNow');
						if (playfield != null)
							playfield.ease(cast nameOrMods, currentBeat, length, cast value, easeFunc, player);
					}
					else
					{
						Manager.instance.ease(cast nameOrMods, currentBeat, length, cast value, easeFunc, player, resolveFieldIndex(field, -1));
					}
				}
				else
				{
					// Multiple mods: easeNow({mod1=100, mod2=50}, length, ease, player, field)
					final mods:Dynamic = nameOrMods;
					final actualEaseName:String = cast value;
					final actualPlayer:Int = easeName != null ? Std.parseInt(easeName) : -1;
					final actualField:Dynamic = player != null ? player : -1;

					var easeFunc = getEaseFunction(actualEaseName);
					for (modName in Reflect.fields(mods))
					{
						final modValue:Float = Reflect.field(mods, modName);
						if (isNamedPlayfield(actualField))
						{
							final playfield = requireNamedPlayfield(actualField, 'easeNow');
							if (playfield != null)
								playfield.ease(modName, currentBeat, length, modValue, easeFunc, actualPlayer);
						}
						else
						{
							Manager.instance.ease(modName, currentBeat, length, modValue, easeFunc, actualPlayer, resolveFieldIndex(actualField, -1));
						}
					}
				}
			});

		// Add modifier with easing from current beat
		Lua_helper.add_callback(lua, "addNow",
			function(nameOrMods:Dynamic, length:Float, ?value:Dynamic, ?easeName:String, ?player:Int = -1, ?field:Dynamic = -1)
			{
				if (Manager.instance == null)
					return;

				var currentBeat:Float = Conductor.songPosition / Conductor.crochet;

				// Check if first parameter is a table of mods
				if (Std.isOfType(nameOrMods, String))
				{
					// Single mod: addNow('modname', length, value, ease, player, field)
					var easeFunc = getEaseFunction(easeName);
					if (isNamedPlayfield(field))
					{
						final playfield = requireNamedPlayfield(field, 'addNow');
						if (playfield != null)
							playfield.add(cast nameOrMods, currentBeat, length, cast value, easeFunc, player);
					}
					else
					{
						Manager.instance.add(cast nameOrMods, currentBeat, length, cast value, easeFunc, player, resolveFieldIndex(field, -1));
					}
				}
				else
				{
					// Multiple mods: addNow({mod1=100, mod2=50}, length, ease, player, field)
					final mods:Dynamic = nameOrMods;
					final actualEaseName:String = cast value;
					final actualPlayer:Int = easeName != null ? Std.parseInt(easeName) : -1;
					final actualField:Dynamic = player != null ? player : -1;

					var easeFunc = getEaseFunction(actualEaseName);
					for (modName in Reflect.fields(mods))
					{
						final modValue:Float = Reflect.field(mods, modName);
						if (isNamedPlayfield(actualField))
						{
							final playfield = requireNamedPlayfield(actualField, 'addNow');
							if (playfield != null)
								playfield.add(modName, currentBeat, length, modValue, easeFunc, actualPlayer);
						}
						else
						{
							Manager.instance.add(modName, currentBeat, length, modValue, easeFunc, actualPlayer, resolveFieldIndex(actualField, -1));
						}
					}
				}
			});

		// SetAdd helper from current beat
		Lua_helper.add_callback(lua, "setAddNow", function(nameOrMods:Dynamic, ?value:Dynamic, ?player:Int = -1, ?field:Dynamic = -1)
		{
			if (Manager.instance == null)
				return;

			var currentBeat:Float = Conductor.songPosition / Conductor.crochet;

			// Check if first parameter is a table of mods
			if (Std.isOfType(nameOrMods, String))
			{
				// Single mod: setAddNow('modname', value, player, field)
				if (isNamedPlayfield(field))
				{
					final playfield = requireNamedPlayfield(field, 'setAddNow');
					if (playfield != null)
						playfield.setAdd(cast nameOrMods, currentBeat, cast value, player);
				}
				else
				{
					Manager.instance.setAdd(cast nameOrMods, currentBeat, cast value, player, resolveFieldIndex(field, -1));
				}
			}
			else
			{
				// Multiple mods: setAddNow({mod1=100, mod2=50}, player, field)
				final mods:Dynamic = nameOrMods;
				final actualPlayer:Int = value != null ? cast value : -1;
				final actualField:Dynamic = player != null ? player : -1;

				for (modName in Reflect.fields(mods))
				{
					final modValue:Float = Reflect.field(mods, modName);
					if (isNamedPlayfield(actualField))
					{
						final playfield = requireNamedPlayfield(actualField, 'setAddNow');
						if (playfield != null)
							playfield.setAdd(modName, currentBeat, modValue, actualPlayer);
					}
					else
					{
						Manager.instance.setAdd(modName, currentBeat, modValue, actualPlayer, resolveFieldIndex(actualField, -1));
					}
				}
			}
		});

		// Inspired by Troll Engine's forNoteInChart =P
		Lua_helper.add_callback(lua, "getChartNotes", function(chartName:String, ?songName:String):Dynamic
		{
			if (songName == null || songName.length == 0)
				songName = Song.loadedSongName;

			trace('Looking for chart="$chartName" song="$songName"');

			var swagSong = Song.getChart(chartName, songName);
			if (swagSong == null)
			{
				PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.error_chart_value_not_found_in_song_value', "ERROR: chart \"{1}\" not found in song \"{2}\"", [chartName, songName]), 0xFFFF0000);
				return null;
			}

			trace('Chart found, sections=${swagSong.notes != null ? swagSong.notes.length : 0}');

			// Build a 1-indexed Lua-compatible array of note tables
			var result:Array<Dynamic> = [];
			if (swagSong.notes != null)
			{
				for (section in swagSong.notes)
				{
					if (section == null || section.sectionNotes == null)
						continue;
					for (noteData in section.sectionNotes)
					{
						// noteData[0]=time(ms), noteData[1]=column/direction, noteData[2]=hold length
						var time:Float = noteData[0];
						var rawCol:Int = Std.int(noteData[1]);
						var type:Int = rawCol % 4;
						var step:Float = Conductor.getStep(time);
						result.push({
							step: step,
							type: type,
							time: time
						});
					}
				}
			}

			// Sort ascending by step so the caller can just iterate in order
			result.sort(function(a, b) return a.step < b.step ? -1 : (a.step > b.step ? 1 : 0));

			trace('"$chartName" total notes=${result.length}'
				+ (result.length > 0 ? ' | first: step=${result[0].step} type=${result[0].type} time=${result[0].time}ms' : ''));

			return result;
		});

		// Get current beat from Conductor
		Lua_helper.add_callback(lua, "getCurrentBeat", function():Float
		{
			return Conductor.songPosition / Conductor.crochet;
		});

		// Get current step from Conductor
		Lua_helper.add_callback(lua, "getCurrentStep", function():Float
		{
			return Conductor.songPosition / Conductor.stepCrochet;
		});

		// Get song position in milliseconds
		Lua_helper.add_callback(lua, "getSongPosition", function():Float
		{
			return Conductor.songPosition - (LuaModifier.usesChartRelativeClock(funk) ? ClientPrefs.data.noteOffset : 0);
		});

		// Get current BPM
		Lua_helper.add_callback(lua, "getBPM", function():Float
		{
			return Conductor.bpm;
		});

		// Get player/playfield count
		Lua_helper.add_callback(lua, "getPlayerCount", function():Int
		{
			return Manager.playerCount();
		});

		// Set hold subdivisions
		Lua_helper.add_callback(lua, "setHoldSubdivisions", function(value:Int)
		{
			if (Manager.instance != null) Manager.instance.holdSubdivisions = value;
		});

		Lua_helper.add_callback(lua, "getHoldSubdivisions", function():Int
			return Manager.instance != null ? Manager.instance.holdSubdivisions : 0);
	}

	// Helper: convert easing name to function
	private static function getEaseFunction(easeName:String)
	{
		return LuaUtils.getTweenEaseByString(easeName);
	}

	private static function isNamedPlayfield(field:Dynamic):Bool
	{
		if (!Std.isOfType(field, String))
			return false;

		final name = Std.string(field).trim();
		if (name.length <= 0)
			return false;
		if (name.toLowerCase() == 'all')
			return false;

		// Numeric strings are reserved for beat/index-compatible Lua calls.
		return Math.isNaN(toFloat(name, Math.NaN));
	}

	private static function resolveFieldIndex(field:Dynamic, defaultField:Int = -1):Int
	{
		if (field == null)
			return defaultField;
		if (Std.isOfType(field, Int))
			return cast field;
		if (Std.isOfType(field, Float))
			return Std.int(cast field);
		if (Std.isOfType(field, String))
		{
			final trimmed = Std.string(field).trim();
			if (trimmed.length <= 0)
				return defaultField;

			final parsed = Std.parseInt(trimmed);
			return parsed != null ? parsed : defaultField;
		}
		return defaultField;
	}

	private static function requireNamedPlayfield(field:Dynamic, context:String, reportMissing:Bool = true):Null<PlayField>
	{
		if (Manager.instance == null || !isNamedPlayfield(field))
			return null;

		final name = Std.string(field).trim();
		final playfield = Manager.instance.getNamedPlayfield(name);
		if (playfield == null && reportMissing && PlayState.instance != null)
			PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.value_playfield_not_found_value', "{1}: playfield not found: {2}", [context, name]), 0xFFFF0000);
		return playfield;
	}

	private static function createLuaModifier(funk:FunkinLua, name:String, ?options:Dynamic = null, ?field:Dynamic = -1):Bool
	{
		if (Manager.instance == null || name == null || name.trim().length <= 0)
			return false;

		final normalized = name.toLowerCase();
		if (isNamedPlayfield(field))
		{
			final playfield = requireNamedPlayfield(field, 'createModifier');
			if (playfield == null)
				return false;

			playfield.addScriptedModifier(normalized, new LuaModifier(playfield, normalized, funk, options));
			Manager.instance.requestRender();
			return true;
		}

		final fieldIndex = resolveFieldIndex(field, -1);
		if (fieldIndex == -1)
		{
			var added = false;
			for (playfield in Manager.instance.playfields)
			{
				if (playfield == null)
					continue;
				playfield.addScriptedModifier(normalized, new LuaModifier(playfield, normalized, funk, options));
				added = true;
			}
			if (added) Manager.instance.requestRender();
			return added;
		}

		final playfield = resolvePlayfield(fieldIndex, 0, 'createModifier');
		if (playfield == null)
			return false;

		playfield.addScriptedModifier(normalized, new LuaModifier(playfield, normalized, funk, options));
		Manager.instance.requestRender();
		return true;
	}

	private static function setRawModifierValue(name:String, value:Float, player:Int = -1, ?field:Dynamic = -1):Void
	{
		if (Manager.instance == null)
			return;

		if (isNamedPlayfield(field))
		{
			final playfield = requireNamedPlayfield(field, 'setValue');
			if (playfield != null)
				playfield.setRawValue(name, value, player);
			return;
		}

		Manager.instance.setRawValue(name, value, player, resolveFieldIndex(field, -1));
	}

	private static function getRawModifierValue(name:String, player:Int = 0, ?field:Dynamic = 0):Float
	{
		if (Manager.instance == null)
			return 0;

		if (isNamedPlayfield(field))
		{
			final playfield = requireNamedPlayfield(field, 'getValue', false);
			return playfield != null ? playfield.getRawValue(name, player) : 0;
		}

		return Manager.instance.getRawValue(name, player, resolveFieldIndex(field, 0));
	}

	private static function queueSet(name:String, beat:Float, value:Float, player:Int = -1, ?field:Dynamic = -1):Void
	{
		if (isNamedPlayfield(field))
		{
			final playfield = requireNamedPlayfield(field, 'queueSet');
			if (playfield != null)
				playfield.set(name, beat, value, player);
			return;
		}

		Manager.instance.set(name, beat, value, player, resolveFieldIndex(field, -1));
	}

	private static function queueEase(name:String, beat:Float, length:Float, value:Float, ?easeName:String = 'linear', player:Int = -1,
			?field:Dynamic = -1):Void
	{
		final easeFunc = getEaseFunction(easeName);
		if (isNamedPlayfield(field))
		{
			final playfield = requireNamedPlayfield(field, 'queueEase');
			if (playfield != null)
				playfield.ease(name, beat, length, value, easeFunc, player);
			return;
		}

		Manager.instance.ease(name, beat, length, value, easeFunc, player, resolveFieldIndex(field, -1));
	}

	private static function scheduleLuaCallback(funk:FunkinLua, beat:Float, funcName:String, ?field:Dynamic = -1):Void
	{
		if (Manager.instance == null)
			return;

		if (isNamedPlayfield(field))
		{
			final playfield = requireNamedPlayfield(field, 'queueFuncOnce');
			if (playfield != null)
				playfield.scheduleCallback(beat, function(event) funk.call(funcName, []));
			return;
		}

		Manager.instance.scheduleCallback(beat, function(event) funk.call(funcName, []), resolveFieldIndex(field, -1));
	}

	private static function repeatLuaCallback(funk:FunkinLua, beat:Float, length:Float, funcName:String, ?field:Dynamic = -1):Void
	{
		if (Manager.instance == null)
			return;

		if (isNamedPlayfield(field))
		{
			final playfield = requireNamedPlayfield(field, 'queueFunc');
			if (playfield != null)
				playfield.repeater(beat, length, function(event) funk.call(funcName, []));
			return;
		}

		Manager.instance.repeater(beat, length, function(event) funk.call(funcName, []), resolveFieldIndex(field, -1));
	}

	private static function resolvePlayfield(field:Dynamic, defaultField:Int, context:String):Null<PlayField>
	{
		if (Manager.instance == null)
			return null;

		if (isNamedPlayfield(field))
			return requireNamedPlayfield(field, context);

		final fieldIndex = resolveFieldIndex(field, defaultField);
		if (fieldIndex < 0 || fieldIndex >= Manager.instance.playfields.length)
		{
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.value_invalid_playfield_index_value', "{1}: invalid playfield index: {2}", [context, fieldIndex]), 0xFFFF0000);
			return null;
		}

		final playfield = Manager.instance.playfields[fieldIndex];
		if (playfield == null && PlayState.instance != null)
			PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.value_removed_playfield_index_value', "{1}: removed playfield index: {2}", [context, fieldIndex]), 0xFFFF0000);
		return playfield;
	}

	private static inline function toFloat(value:Dynamic, defaultValue:Float = 0):Float
	{
		if (value == null)
			return defaultValue;
		if (Std.isOfType(value, Float) || Std.isOfType(value, Int))
			return value;
		final f = Std.parseFloat(Std.string(value));
		return Math.isNaN(f) ? defaultValue : f;
	}

	private static function normalizeGameplayControlName(value:String):Null<String>
	{
		if (value == null)
			return null;

		switch (value.toLowerCase())
		{
			case 'left', 'noteleft', 'note_left':
				return 'note_left';
			case 'down', 'notedown', 'note_down':
				return 'note_down';
			case 'up', 'noteup', 'note_up':
				return 'note_up';
			case 'right', 'noteright', 'note_right':
				return 'note_right';
			default:
				return null;
		}
	}

	private static function applyGameplayControlsSafe(bindings:Dynamic, context:String):Void
	{
		if (PlayState.instance == null || Controls.instance == null || bindings == null)
			return;

		try
		{
			final fields = Reflect.fields(bindings);
			if (fields == null || fields.length <= 0)
			{
				PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.value_invalid_bindings', "{1}: expected a table/object with left/down/up/right bindings", [context]), 0xFFFFAA00);
				return;
			}

			for (fieldName in fields)
			{
				final controlName = normalizeGameplayControlName(fieldName);
				if (controlName == null)
				{
					PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.value_invalid_control_value', "{1}: invalid control \"{2}\"", [context, fieldName]), 0xFFFF0000);
					continue;
				}

				final parsedKeys = parseLuaKeyList(Reflect.field(bindings, fieldName), fieldName, context);
				if (parsedKeys == null)
					continue;

				if (parsedKeys.length <= 0)
					Controls.instance.clearTemporaryKeyboardBind(controlName);
				else
					Controls.instance.setTemporaryKeyboardBind(controlName, parsedKeys);
			}
		}
		catch (e:Dynamic)
		{
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.value_failed_to_apply_controls_value', "{1}: failed to apply controls: {2}", [context, Std.string(e)]), 0xFFFF0000);
		}
	}

	private static function restoreGameplayControlsSafe():Void
	{
		try
		{
			if (Controls.instance != null)
				Controls.instance.clearTemporaryGameplayBinds();
		}
		catch (e:Dynamic)
		{
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.restoregameplaycontrols_restore_failed', "restoreGameplayControls: failed to restore controls: {1}", [Std.string(e)]), 0xFFFF0000);
		}
	}

	private static function collectLuaKeyValues(rawValue:Dynamic):Array<Dynamic>
	{
		if (rawValue == null)
			return [];
		if (Std.isOfType(rawValue, Array))
			return cast rawValue;

		final fields = Reflect.fields(rawValue);
		if (fields != null && fields.length > 0)
		{
			fields.sort(function(a:String, b:String):Int
			{
				final ai = Std.parseInt(a);
				final bi = Std.parseInt(b);
				if (ai != null && bi != null)
					return ai - bi;
				return Reflect.compare(a, b);
			});

			return [for (field in fields) Reflect.field(rawValue, field)];
		}

		return [rawValue];
	}

	private static function parseLuaKeyList(rawValue:Dynamic, fieldName:String, context:String = 'changeControls'):Null<Array<FlxKey>>
	{
		if (rawValue == null)
			return [];

		final values:Array<Dynamic> = collectLuaKeyValues(rawValue);
		final parsed:Array<FlxKey> = [];

		for (value in values)
		{
			if (value == null)
				continue;

			final text = Std.string(value).trim();
			if (text.length <= 0)
				continue;
			if (!isValidLuaKeyNameText(text))
			{
				if (PlayState.instance != null)
					PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.value_ignored_corrupt_key_value_for_value', "{1}: ignored corrupt key value for {2}", [context, fieldName]), 0xFFFFAA00);
				return null;
			}

			var key:FlxKey = NONE;
			try
			{
				key = FlxKey.fromString(text.toUpperCase());
			}
			catch (e:Dynamic)
			{
				if (PlayState.instance != null)
					PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.value_invalid_key_value_for_value_value', "{1}: invalid key \"{2}\" for {3} ({4})", [context, text, fieldName, Std.string(e)]), 0xFFFF0000);
				return null;
			}

			if (key == NONE)
			{
				if (PlayState.instance != null)
					PlayState.instance.addTextToDebug(Language.getPhrase('errors.script_debug.psychlua_modchartfunctions.value_invalid_key_value_for_value', "{1}: invalid key \"{2}\" for {3}", [context, text, fieldName]), 0xFFFF0000);
				return null;
			}

			if (!parsed.contains(key))
				parsed.push(key);
		}

		return parsed;
	}

	private static function isValidLuaKeyNameText(text:String):Bool
	{
		if (text == null || text.length <= 0 || text.length > 32)
			return false;

		for (i in 0...text.length)
		{
			final code = text.fastCodeAt(i);
			if (code < 32 || code > 126)
				return false;
		}
		return true;
	}

	private static function setPath(playfield:PlayField, modName:String, nodes:Array<PathNode>, lane:Int, context:String,
			reportMissing:Bool = true):Bool
	{
		if (playfield == null || modName == null)
			return false;

		final mod = playfield.modifiers.modifiers.get(modName.toLowerCase());
		if (mod == null || !Std.isOfType(mod, PathModifier))
		{
			if (reportMissing && PlayState.instance != null)
				PlayState.instance.addTextToDebug(context + ': PathModifier not found: ' + modName, 0xFFFF0000);
			return false;
		}

		final pathModifier:PathModifier = cast mod;
		if (lane >= 0)
			pathModifier.loadPathForLane(nodes, lane);
		else
			pathModifier.loadPath(nodes);
		return true;
	}

	private static function setPathOffset(playfield:PlayField, modName:String, x:Float, y:Float, z:Float, context:String):Bool
	{
		if (playfield == null || modName == null)
			return false;
		final mod = playfield.modifiers.modifiers.get(modName.toLowerCase());
		if (mod == null || !Std.isOfType(mod, PathModifier))
		{
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(context + ': PathModifier not found: ' + modName, 0xFFFF0000);
			return false;
		}
		cast(mod, PathModifier).pathOffset.setTo(x, y, z);
		return true;
	}

	private static function setBezier(playfield:PlayField, modName:String, start:PathNode, controlA:PathNode, controlB:PathNode, finish:PathNode,
			samples:Int, lane:Int, context:String, reportMissing:Bool = true):Bool
	{
		if (playfield == null || modName == null)
			return false;
		final mod = playfield.modifiers.modifiers.get(modName.toLowerCase());
		if (mod == null || !Std.isOfType(mod, PathModifier))
		{
			if (reportMissing && PlayState.instance != null)
				PlayState.instance.addTextToDebug(context + ': PathModifier not found: ' + modName, 0xFFFF0000);
			return false;
		}
		final path:PathModifier = cast mod;
		return lane >= 0
			? path.loadBezierForLane(start, controlA, controlB, finish, samples, lane)
			: path.loadBezier(start, controlA, controlB, finish, samples);
	}

	private static function setPathBound(playfield:PlayField, modName:String, bound:Float, context:String):Bool
	{
		if (playfield == null || modName == null)
			return false;
		final mod = playfield.modifiers.modifiers.get(modName.toLowerCase());
		if (mod == null || !Std.isOfType(mod, PathModifier))
		{
			if (PlayState.instance != null)
				PlayState.instance.addTextToDebug(context + ': PathModifier not found: ' + modName, 0xFFFF0000);
			return false;
		}
		cast(mod, PathModifier).setPathBound(bound);
		return true;
	}

	private static function clearPathLanes(playfield:PlayField, modName:String):Void
	{
		if (playfield == null || modName == null)
			return;
		final mod = playfield.modifiers.modifiers.get(modName.toLowerCase());
		if (mod != null && Std.isOfType(mod, PathModifier))
			cast(mod, PathModifier).clearLanePaths();
	}

	private static function parsePathNodes(nodes:Array<Dynamic>):Array<PathNode>
	{
		final out:Array<PathNode> = [];
		if (nodes == null)
			return out;

		for (node in nodes)
		{
			if (node == null)
				continue;

			var x = 0.0;
			var y = 0.0;
			var z = 0.0;

			if (Std.isOfType(node, Array))
			{
				final arr:Array<Dynamic> = cast node;
				// Try both 0-based and 1-based indexing (Lua tables can vary depending on bridge)
				x = toFloat(arr.length > 0 ? arr[0] : null, 0);
				y = toFloat(arr.length > 1 ? arr[1] : null, 0);
				z = toFloat(arr.length > 2 ? arr[2] : null, 0);
				if (x == 0 && y == 0 && z == 0 && arr.length >= 4)
				{
					x = toFloat(arr[1], 0);
					y = toFloat(arr[2], 0);
					z = toFloat(arr[3], 0);
				}
			}
			else
			{
				x = toFloat(Reflect.field(node, 'x'), 0);
				y = toFloat(Reflect.field(node, 'y'), 0);
				z = toFloat(Reflect.field(node, 'z'), 0);
			}

			out.push({x: x, y: y, z: z});
		}
		return out;
	}
}

