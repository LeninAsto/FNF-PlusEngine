package modchart.zoros;

import haxe.Json;
import openfl.net.FileReference;
import flixel.FlxG;
#if LUA_ALLOWED
import llua.Lua;
import llua.LuaL;
import llua.State;
import llua.Convert;
#end

#if LEATHER
import states.PlayState;
import game.Conductor;
#if linc_luajit
import modding.ModchartUtilities;
#end
import modding.scripts.languages.HScript;
#end

#if (PLUS_ZORO_PSYCH && PLUS_ZORO_VERSION >= "0.7")
#if LUA_ALLOWED
import psychlua.backend.FunkinLua;
import psychlua.backend.HScript as FunkinHScript;
#end
#end

import modchart.zoros.Modifier;
import modchart.zoros.PlayfieldRenderer;
import modchart.zoros.NoteMovement;
import modchart.zoros.ModchartUtil;

import openfl.events.Event;
import openfl.events.IOErrorEvent;

using StringTools;

//for lua and hscript
class ModchartFuncs
{


    
    #if HSCRIPT_ALLOWED
    public static function loadHScriptFunctions(parent:Dynamic):Void {
        var game = PlayState.instance;
        parent.set('setModchartingToolsVersion', ZoroRuntime.setVersion);
        parent.set('startMod', function(name:String, cls:String, ?type:String = '', ?field:Int = -1)
            ZoroRuntime.defer(game, function() { startMod(name, cls, type, field, game); game.playfieldRenderer.modifierTable.reconstructTable(); }));
        parent.set('setMod', function(name:String, value:Float) ZoroRuntime.defer(game, function() setMod(name, value, game)));
        parent.set('setSubMod', function(name:String, sub:String, value:Float) ZoroRuntime.defer(game, function() setSubMod(name, sub, value, game)));
        parent.set('setModTargetLane', function(name:String, lane:Int) ZoroRuntime.defer(game, function() { setModTargetLane(name, lane, game); game.playfieldRenderer.modifierTable.reconstructTable(); }));
        parent.set('setModPlayfield', function(name:String, field:Int) ZoroRuntime.defer(game, function() { setModPlayfield(name, field, game); game.playfieldRenderer.modifierTable.reconstructTable(); }));
        parent.set('addPlayfield', function(?x:Float = 0, ?y:Float = 0, ?z:Float = 0) ZoroRuntime.defer(game, function() { addPlayfield(x, y, z, game); game.playfieldRenderer.modifierTable.reconstructTable(); }));
        parent.set('removePlayfield', function(field:Int) ZoroRuntime.defer(game, function() { if (field > 0 && field < game.playfieldRenderer.playfields.length) { removePlayfield(field, game); game.playfieldRenderer.modifierTable.reconstructTable(); } }));
        parent.set('tweenModifier', function(name:String, value:Float, time:Float, ease:String, ?tag:String) ZoroRuntime.defer(game, function() tweenModifier(name, value, time, ease, game, tag)));
        parent.set('tweenModifierSubValue', function(name:String, sub:String, value:Float, time:Float, ease:String, ?tag:String) ZoroRuntime.defer(game, function() tweenModifierSubValue(name, sub, value, time, ease, game, tag)));
        parent.set('setModEaseFunc', function(name:String, ease:String) ZoroRuntime.defer(game, function() setModEaseFunc(name, ease, game)));
        parent.set('setModValue', function(beat:Float, values:String) ZoroRuntime.defer(game, function() set(beat, values, game)));
        parent.set('easeModValue', function(beat:Float, duration:Float, easeName:String, values:String, ?tag:String) ZoroRuntime.defer(game, function() ease(beat, duration, easeName, values, game, tag)));
    }
    #end

    public static function startMod(name:String, modClass:String, type:String = '', pf:Int = -1, ?instance:states.PlayState = null)
    {
        if (instance == null)
        {
            instance = PlayState.instance;
            if (instance.playfieldRenderer.modchart != null)
                if (instance.playfieldRenderer.modchart.scriptListen)
                {
                    instance.playfieldRenderer.modchart.data.modifiers.push([name, modClass, type, pf]);
                    trace(name,modClass,type,pf);
                }
        }

        if (instance.playfieldRenderer.modchart != null) {
            var custom:Dynamic = instance.playfieldRenderer.modchart.createCustom(modClass);
            if (custom != null) {
                var modifier = new Modifier(name, getModTypeFromString(type), pf);
                custom.call('initMod', [modifier]);
                instance.playfieldRenderer.modifierTable.add(modifier);
                return;
            }
        }

        var mod:Class<Dynamic> = null;
        if (ZoroRuntime.version() == 'original') {
            mod = Type.resolveClass('modchart.zoros.variants.original.' + modClass);
            if (mod == null) mod = Type.resolveClass('modchart.zoros.variants.original.' + modClass + 'Modifier');
        }
        if (mod == null) mod = Type.resolveClass('modchart.zoros.'+modClass);
        if (mod == null) {mod = Type.resolveClass('modchart.zoros.'+modClass+"Modifier");} //dont need to add "Modifier" to the end of every mod

        if (mod != null)
        {
            var modType = getModTypeFromString(type);
            var modifier = Type.createInstance(mod, [name, modType, pf]);
            instance.playfieldRenderer.modifierTable.add(modifier);
        }
    }
    public static function getModTypeFromString(type:String)
    {
        var modType = ModifierType.ALL;
        switch (type.toLowerCase())
        {
            case 'player':
                modType = ModifierType.PLAYERONLY;
            case 'opponent':
                modType = ModifierType.OPPONENTONLY;
            case 'lane' | 'lanespecific':
                modType = ModifierType.LANESPECIFIC;
        }
        return modType;
    }

    public static function setMod(name:String, value:Float, ?instance:states.PlayState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modchart != null)
            if (instance.playfieldRenderer.modchart.scriptListen)
            {
                instance.playfieldRenderer.modchart.data.events.push(["set", [0, value+","+name]]);
            }
        if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
            instance.playfieldRenderer.modifierTable.modifiers.get(name).currentValue = value;
    }
    public static function setSubMod(name:String, subValName:String, value:Float, ?instance:states.PlayState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modchart != null)
            if (instance.playfieldRenderer.modchart.scriptListen)
            {
                instance.playfieldRenderer.modchart.data.events.push(["set", [0, value+","+name+":"+subValName]]);
            }
        if (instance.playfieldRenderer.modifiers.exists(name))
            if (instance.playfieldRenderer.modifiers.get(name).subValues.exists(subValName))
                instance.playfieldRenderer.modifiers.get(name).subValues.get(subValName).value = value;
            else
                instance.playfieldRenderer.modifiers.get(name).subValues.set(subValName,new Modifier.ModifierSubValue(value));
    }
    public static function setModTargetLane(name:String, value:Int, ?instance:states.PlayState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
            instance.playfieldRenderer.modifierTable.modifiers.get(name).targetLane = value;
    }
    public static function setModPlayfield(name:String, value:Int, ?instance:states.PlayState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
            instance.playfieldRenderer.modifierTable.modifiers.get(name).playfield = value;
    }
    public static function addPlayfield(?x:Float = 0, ?y:Float = 0, ?z:Float = 0, ?instance:states.PlayState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        instance.playfieldRenderer.addNewPlayfield(x,y,z);
    }
    public static function removePlayfield(idx:Int, ?instance:states.PlayState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        instance.playfieldRenderer.playfields.remove(instance.playfieldRenderer.playfields[idx]);
    }

    public static function tweenModifier(modifier:String, val:Float, time:Float, ease:String, ?instance:states.PlayState = null, ?tag:String = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        instance.playfieldRenderer.modifierTable.tweenModifier(modifier, val, time, ease, Modifier.beat, tag);
    }

    public static function tweenModifierSubValue(modifier:String, subValue:String, val:Float, time:Float, ease:String, ?instance:states.PlayState = null, ?tag:String = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        instance.playfieldRenderer.modifierTable.tweenModifierSubValue(modifier, subValue, val, time, ease, Modifier.beat, tag);
    }

    public static function setModEaseFunc(name:String, ease:String, ?instance:states.PlayState = null)
    {
        if (instance == null)
            instance = PlayState.instance;
        if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
        {
            var mod = instance.playfieldRenderer.modifierTable.modifiers.get(name);
            if (Std.isOfType(mod, EaseCurveModifier))
            {
                var temp:Dynamic = mod;
                var castedMod:EaseCurveModifier = temp;
                castedMod.setEase(ease);
            }
        }
    }
    public static function set(beat:Float, argsAsString:String, ?instance:states.PlayState = null)
    {
        if (instance == null)
        {
            instance = PlayState.instance;
            if (instance.playfieldRenderer.modchart != null)
                if (instance.playfieldRenderer.modchart.scriptListen)
                {
                    instance.playfieldRenderer.modchart.data.events.push(["set", [beat, argsAsString]]);
                }
        }
        var args = [for (part in argsAsString.split(',')) part.trim()];

        instance.playfieldRenderer.eventManager.addEvent(beat, function(arguments:Array<String>) {
            for (i in 0...Math.floor(arguments.length/2))
            {
                var name:String = Std.string(arguments[1 + (i*2)]);
                var value:Float = Std.parseFloat(arguments[0 + (i*2)]);
                if(Math.isNaN(value))
                    value = 0;
                if (instance.playfieldRenderer.modifierTable.modifiers.exists(name))
                {
                    instance.playfieldRenderer.modifierTable.modifiers.get(name).currentValue = value;
                }
                else 
                {
                    var subModCheck = name.split(':');
                    if (subModCheck.length > 1)
                    {
                        var modName = subModCheck[0];
                        var subModName = subModCheck[1];
                        if (instance.playfieldRenderer.modifierTable.modifiers.exists(modName))
                            setSubMod(modName, subModName, value, instance);
                    }
                }
                    
            }
        }, args);
    }
    public static function ease(beat:Float, time:Float, ease:String, argsAsString:String, ?instance:states.PlayState = null, ?tag:String = null):Void
    {
        if (instance == null)
        {
            instance = PlayState.instance;
            if (instance.playfieldRenderer.modchart != null)
                if (instance.playfieldRenderer.modchart.scriptListen)
                {
                    instance.playfieldRenderer.modchart.data.events.push(["ease", [beat, time, ease, argsAsString, tag]]);
                }
        }
            
        if(Math.isNaN(time))
            time = 1;

        var args = [for (part in argsAsString.split(',')) part.trim()];

        var func = function(arguments:Array<String>) {
            
            for (i in 0...Math.floor(arguments.length/2))
            {
                var name:String = Std.string(arguments[1 + (i*2)]);
                var value:Float = Std.parseFloat(arguments[0 + (i*2)]);
                if(Math.isNaN(value))
                    value = 0;
                var subModCheck = name.split(':');
                if (subModCheck.length > 1)
                {
                    var modName = subModCheck[0];
                    var subModName = subModCheck[1];
                    //trace(subModCheck);
                    instance.playfieldRenderer.modifierTable.tweenModifierSubValue(modName, subModName, value, (Conductor.beatToSeconds(beat + time) - Conductor.beatToSeconds(beat)) * 0.001, ease, beat, tag);
                }
                else
                    instance.playfieldRenderer.modifierTable.tweenModifier(name, value, (Conductor.beatToSeconds(beat + time) - Conductor.beatToSeconds(beat)) * 0.001, ease, beat, tag);
                
            }
        };
        instance.playfieldRenderer.eventManager.addEvent(beat, func, args);
    }
    
}
