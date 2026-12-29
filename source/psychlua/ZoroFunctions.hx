package psychlua;

#if (LUA_ALLOWED && MODCHART_ALLOWED)
import llua.Lua.Lua_helper;
import psychlua.backend.FunkinLua;
import modchart.zoros.ModchartFuncs;
import modchart.zoros.ZoroRuntime;
import states.PlayState;

/** Modcharting Tools' Lua API, installed only for the selected Zoro backend. */
class ZoroFunctions {
    public static function implement(funk:FunkinLua):Void {
        var game = PlayState.instance;
        if (!ZoroRuntime.use(game)) return;
        var lua = funk.lua;
        Lua_helper.add_callback(lua, 'setModchartingToolsVersion', ZoroRuntime.setVersion);
        Lua_helper.add_callback(lua, 'startMod', function(name:String, cls:String, ?type:String = '', ?field:Int = -1) {
            ZoroRuntime.defer(game, function() { ModchartFuncs.startMod(name, cls, type, field, game); game.playfieldRenderer.modifierTable.reconstructTable(); });
        });
        Lua_helper.add_callback(lua, 'setMod', function(name:String, value:Float) ZoroRuntime.defer(game, function() ModchartFuncs.setMod(name, value, game)));
        Lua_helper.add_callback(lua, 'setSubMod', function(name:String, sub:String, value:Float) ZoroRuntime.defer(game, function() ModchartFuncs.setSubMod(name, sub, value, game)));
        Lua_helper.add_callback(lua, 'setModTargetLane', function(name:String, lane:Int) ZoroRuntime.defer(game, function() { ModchartFuncs.setModTargetLane(name, lane, game); game.playfieldRenderer.modifierTable.reconstructTable(); }));
        Lua_helper.add_callback(lua, 'setModPlayfield', function(name:String, field:Int) ZoroRuntime.defer(game, function() { ModchartFuncs.setModPlayfield(name, field, game); game.playfieldRenderer.modifierTable.reconstructTable(); }));
        Lua_helper.add_callback(lua, 'addPlayfield', function(?x:Float = 0, ?y:Float = 0, ?z:Float = 0) ZoroRuntime.defer(game, function() { ModchartFuncs.addPlayfield(x, y, z, game); game.playfieldRenderer.modifierTable.reconstructTable(); }));
        Lua_helper.add_callback(lua, 'removePlayfield', function(field:Int) ZoroRuntime.defer(game, function() { if (field > 0 && field < game.playfieldRenderer.playfields.length) { ModchartFuncs.removePlayfield(field, game); game.playfieldRenderer.modifierTable.reconstructTable(); } }));
        Lua_helper.add_callback(lua, 'tweenModifier', function(name:String, value:Float, time:Float, ease:String, ?tag:String) ZoroRuntime.defer(game, function() ModchartFuncs.tweenModifier(name, value, time, ease, game, tag)));
        Lua_helper.add_callback(lua, 'tweenModifierSubValue', function(name:String, sub:String, value:Float, time:Float, ease:String, ?tag:String) ZoroRuntime.defer(game, function() ModchartFuncs.tweenModifierSubValue(name, sub, value, time, ease, game, tag)));
        Lua_helper.add_callback(lua, 'setModEaseFunc', function(name:String, ease:String) ZoroRuntime.defer(game, function() ModchartFuncs.setModEaseFunc(name, ease, game)));
        Lua_helper.add_callback(lua, 'set', function(beat:Float, values:String) ZoroRuntime.defer(game, function() ModchartFuncs.set(beat, values, game)));
        Lua_helper.add_callback(lua, 'ease', function(beat:Float, duration:Float, ease:String, values:String, ?tag:String) ZoroRuntime.defer(game, function() ModchartFuncs.ease(beat, duration, ease, values, game, tag)));
    }
}
#end
