package modchart.pmr.scripting;

#if LUA_ALLOWED
import psychlua.backend.FunkinLua;
import llua.Lua.Lua_helper;
import llua.LuaL;

class LuaBridge {
	public static function install(funk:FunkinLua, api:MotionAPI) {
		var lua = funk.lua;
		Lua_helper.add_callback(lua, '_pmrActor', api.actor);
		Lua_helper.add_callback(lua, '_pmrParent', api.parent);
		Lua_helper.add_callback(lua, '_pmrPivot', api.pivot);
		Lua_helper.add_callback(lua, '_pmrCreate', api.create);
		Lua_helper.add_callback(lua, '_pmrRepeatX', api.repeatX);
		Lua_helper.add_callback(lua, '_pmrRemove', api.remove);
		Lua_helper.add_callback(lua, '_pmrTransform', api.transform);
		Lua_helper.add_callback(lua, '_pmrCamera', api.camera);
		Lua_helper.add_callback(lua, '_pmrPause', api.pause);
		Lua_helper.add_callback(lua, '_pmrLayer', api.layer);
		Lua_helper.add_callback(lua, '_pmrSet', api.set);
		Lua_helper.add_callback(lua, '_pmrEase', api.ease);
		LuaL.dostring(lua, 'pmr = {actor=_pmrActor,parent=_pmrParent,pivot=_pmrPivot,create=_pmrCreate,repeatX=_pmrRepeatX,remove=_pmrRemove,transform=_pmrTransform,camera=_pmrCamera,pause=_pmrPause,layer=_pmrLayer,set=_pmrSet,ease=_pmrEase}');
	}
}
#end
