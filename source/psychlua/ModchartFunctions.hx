package psychlua;

#if (LUA_ALLOWED && MODCHART_ALLOWED)
import llua.Lua.Lua_helper;
import llua.LuaL;
import modchart.pmr.scripting.LuaBridge;
import psychlua.backend.FunkinLua;
import states.PlayState;

class ModchartFunctions {
	public static function implement(funk:FunkinLua, game:PlayState) {
		var lua = funk.lua;
		var commands = game.motionCommands;
		LuaBridge.install(funk, game.motionAPI);
		Lua_helper.add_callback(lua, '_pmrZoro', () -> game.playfieldRenderer != null);
		Lua_helper.add_callback(lua, '_pmrChange', commands.change);
		Lua_helper.add_callback(lua, '_pmrGet', commands.get);
		Lua_helper.add_callback(lua, '_pmrReset', commands.reset);
		Lua_helper.add_callback(lua, '_pmrCreateField', commands.create);
		Lua_helper.add_callback(lua, '_pmrRemoveField', commands.remove);
		Lua_helper.add_callback(lua, '_pmrHas', commands.has);
		Lua_helper.add_callback(lua, '_pmrAlias', commands.alias);
		Lua_helper.add_callback(lua, '_pmrApply', commands.applyModifiers);
		Lua_helper.add_callback(lua, '_pmrPath', commands.setPath);
		Lua_helper.add_callback(lua, '_pmrCustom', function(name:String, options:Dynamic, params:Array<String>, field:Dynamic)
			return commands.custom(funk, name, options, params, field));
		Lua_helper.add_callback(lua, '_pmrNode', function(inputs:Array<String>, outputs:Array<String>, func:String, field:Dynamic)
			return commands.node(funk, inputs, outputs, func, field));
		Lua_helper.add_callback(lua, '_pmrBound', function(name:String, bound:Float, field:Dynamic) {
			if (!Math.isFinite(bound) || bound <= 0) return false;
			return commands.path(name, field, path -> {
				path.bound = bound;
				return true;
			});
		});
		Lua_helper.add_callback(lua, '_pmrOffset', function(name:String, x:Float, y:Float, z:Float, field:Dynamic) {
			if (!Math.isFinite(x) || !Math.isFinite(y) || !Math.isFinite(z)) return false;
			return commands.path(name, field, path -> {
				path.offset.x = x;
				path.offset.y = y;
				path.offset.z = z;
				return true;
			});
		});
		Lua_helper.add_callback(lua, '_pmrClearPaths', function(name:String, field:Dynamic) {
			return commands.path(name, field, path -> {
				path.clearLanes();
				return true;
			});
		});
		Lua_helper.add_callback(lua, 'getCurrentBeat', commands.beat);
		Lua_helper.add_callback(lua, '_pmrChartTime', commands.chartTime);
		Lua_helper.add_callback(lua, 'getCurrentStep', () -> commands.beat() * 4);
		Lua_helper.add_callback(lua, 'getBPM', () -> Conductor.bpm);
		Lua_helper.add_callback(lua, 'getPlayerCount', () -> game.strumLines.length);
		Lua_helper.add_callback(lua, 'getPlayfieldCount', () -> game.motionSession.registry.ordered.length);
		Lua_helper.add_callback(lua, 'getPlayfieldIndex', function(name:String) {
			var view = commands.resolve(name);
			return view == null ? -1 : view.rendererIndex;
		});
		Lua_helper.add_callback(lua, 'getBaseX', function(lane:Int, player:Int) return base(game, lane, player, true));
		Lua_helper.add_callback(lua, 'getBaseY', function(lane:Int, player:Int) return base(game, lane, player, false));
		Lua_helper.add_callback(lua, 'getArrowSize', () -> objects.Note.swagWidth);
		Lua_helper.add_callback(lua, 'getHoldSize', () -> {
			for (note in game.notes.members) if (note != null && note.isSustainNote) return note.width;
			return objects.Note.swagWidth;
		});
		Lua_helper.add_callback(lua, 'getHoldSubdivisions', () -> game.motionSession.holdSubdivisions);
		Lua_helper.add_callback(lua, 'setHoldSubdivisions', function(count:Int) {
			if (count < 1 || count > 64) return false;
			game.motionSession.holdSubdivisions = count;
			return true;
		});
		Lua_helper.add_callback(lua, '_pmrCallback', function(beat:Float, duration:Float, name:String, field:Dynamic) {
			return commands.callback(beat, duration, field, function() {
				if (!funk.closed && funk.lua != null) funk.call(name, []);
			});
		});
		var status = LuaL.dostring(lua, prelude);
		if (status != 0) FunkinLua.luaTrace('[PMR] ' + funk.getErrorMessage(status), true);
	}

	static function base(game:PlayState, lane:Int, player:Int, horizontal:Bool):Float {
		if (player < 0 || player >= game.strumLines.length || lane < 0) return 0;
		var line = game.strumLines[player];
		var positions = horizontal ? line.defaultX : line.defaultY;
		if (lane < positions.length) return positions[lane];
		var receptor = line.receptor(lane);
		return receptor == null ? 0 : horizontal ? receptor.x : receptor.y;
	}

	static final prelude = "
local zoroSet,zoroEase,zoroCreate,zoroRemove = set,ease,addPlayfield,removePlayfield
local zoroSub = setSubMod
local function change(mods, beat, duration, value, curve, player, field, relative, immediate)
    if type(mods) == 'table' then
        local success = true
        for name, amount in pairs(mods) do
            success = change(name,beat,duration,amount,curve,player,field,relative,immediate) and success
        end
        return success
    end
    if type(mods) ~= 'string' or type(value) ~= 'number' or type(beat) ~= 'number' or type(duration) ~= 'number' then return false end
    return _pmrChange(mods,beat,duration,value,curve or 'linear',player or -1,field or -1,relative,immediate)
end

local function instant(mods, beat, value, player, field, relative, immediate)
    if type(mods) == 'table' then field,player = player,value end
    return change(mods,beat,0,value,'linear',player,field,relative,immediate)
end

local function tween(mods, beat, length, value, curve, player, field, relative)
    if type(mods) == 'table' then field,player,curve = player,curve,value end
    return change(mods,beat,length,value,curve,player,field,relative,false)
end

function set(mods,beat,value,player,field)
    if type(mods) == 'number' and type(beat) == 'string' and zoroSet then return zoroSet(mods,beat) end
    return instant(mods,beat,value,player,field,false,false)
end
function setAdd(mods,beat,value,player,field) return instant(mods,beat,value,player,field,true,false) end
function ease(mods,beat,length,value,curve,player,field)
    if type(mods) == 'number' and type(length) == 'string' and zoroEase then return zoroEase(mods,beat,length,value,curve) end
    return tween(mods,beat,length,value,curve,player,field,false)
end
function add(mods,beat,length,value,curve,player,field) return tween(mods,beat,length,value,curve,player,field,true) end
function setNow(mods,value,player,field) return instant(mods,getCurrentBeat(),value,player,field,false,true) end
function setAddNow(mods,value,player,field) return instant(mods,getCurrentBeat(),value,player,field,true,true) end
function easeNow(mods,...) return ease(mods,getCurrentBeat(),...) end
function addNow(mods,...) return add(mods,getCurrentBeat(),...) end
setPercent, setValue, setRawValue = setNow, setNow, setNow
function getPercent(name,player,field) return _pmrGet(name,player or 0,field or 0) end
getValue, getRawValue = getPercent, getPercent
function setSubModifier(name,sub,value,player,field) return setNow(name..':'..sub,value,player,field) end
function getSubModifier(name,sub,player,field) return getPercent(name..':'..sub,player,field) end
function easeSubModifier(name,sub,beat,duration,value,curve,player,field)
    return ease(name..':'..sub,beat,duration,value,curve,player,field)
end
function setSubMod(name,sub,value,player,field)
    if zoroSub and _pmrZoro() then return zoroSub(name,sub,value) end
    return setSubModifier(name,sub,value,player,field)
end
getSubMod = getSubModifier
pmr.setSub,pmr.getSub,pmr.easeSub = setSubModifier,getSubModifier,easeSubModifier
function resetMods(beat,player,field) return _pmrReset(beat,player or -1,field or -1,false) end
function resetModsNow(player,field) return _pmrReset(getCurrentBeat(),player or -1,field or -1,true) end
function queueSet(beat,name,value,player,field) return set(name,beat,value,player,field) end
function queueEase(beat,finish,name,value,curve,player,initial,field)
    if finish < beat then return false end
    if initial ~= nil then set(name,beat,initial,player,field) end
    return ease(name,beat,finish-beat,value,curve,player,field)
end
queueSetP, queueEaseP = queueSet, queueEase
function addPlayfield(name,beat,z)
    if (z ~= nil or (_pmrZoro() and type(name) ~= 'string')) and zoroCreate then return zoroCreate(name,beat,z) end
    return _pmrCreateField(name,beat)
end
function removePlayfield(field,beat)
    if type(field) == 'number' and beat == nil and zoroRemove and _pmrZoro() then return zoroRemove(field) end
    return _pmrRemoveField(field,beat)
end
function hasModifier(name,field) return _pmrHas(name,field or -1) end
addModifier = hasModifier
function alias(name,other,field) return _pmrAlias(name,other,field or -1) end
function callback(beat,name,field) return _pmrCallback(beat,0,name,field or -1) end
function repeater(beat,length,name,field) return _pmrCallback(beat,length,name,field or -1) end
scheduleCallback,queueFuncOnce = callback,callback
function queueFunc(beat,finish,name,field) return repeater(beat,finish-beat,name,field) end
function getBaseVisPosD(diff,speed) return 0.45 * diff * (speed or 1) end
function getVisPos(time,strumTime,speed) return getBaseVisPosD(strumTime-time,speed) end
function getArrowSizeDiv2() return getArrowSize() * 0.5 end
function getHoldSizeDiv2() return getHoldSize() * 0.5 end
local baseX,baseY = getBaseX,getBaseY
function getBaseX(lane,player) return baseX(lane,player or 0) end
function getBaseY(lane,player) return baseY(lane,player or 0) end
local function pathPoints(name,nodes,field,lane,steps)
    if type(nodes) ~= 'table' then return false end
    local points = {}
    for i,p in ipairs(nodes) do
        if type(p) ~= 'table' then return false end
        points[i] = {p.x or p[1] or 0,p.y or p[2] or 0,p.z or p[3] or 0}
    end
    return _pmrPath(name,points,field or -1,lane or -1,steps)
end
function setModifierPath(name,nodes,field,lane) return pathPoints(name,nodes,field,lane,0) end
function setBezierPath(name,a,b,c,d,samples,field,lane)
    return pathPoints(name,{a,b,c,d},field,lane,samples or 24)
end
function setModifierPathOffset(name,x,y,z,field) return _pmrOffset(name,x,y,z or 0,field or -1) end
function setModifierPathBound(name,bound,field) return _pmrBound(name,bound,field or -1) end
function clearModifierLanePaths(name,field) return _pmrClearPaths(name,field or -1) end
function makeVector3(x,y,z,w) return {x=x or 0,y=y or 0,z=z or 0,w=w or 0} end
function createModifier(name,options,field)
    if type(options) ~= 'table' then return false end
    return _pmrCustom(name,options,options.values or {},field or -1)
end
createLuaModifier,registerMod,registerModifier,quickRegister = createModifier,createModifier,createModifier,createModifier
function node(inputs,outputs,func,field) return _pmrNode(inputs,outputs,func,field or -1) end
function applyModifiers(text,player,field) return _pmrApply(text,player or 1,field or -1) end
pmr.applyModifiers = applyModifiers
pmr.chartTime = _pmrChartTime
pmr.get = getPercent
pmr.has = hasModifier
pmr.reset = resetModsNow
";
}
#end
