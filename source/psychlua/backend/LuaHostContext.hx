#if LUA_ALLOWED
package psychlua.backend;

class LuaHostContext
{
	public var host:Dynamic;
	public var parentState:Dynamic;
	public var name:String;
	public var kind:LuaHostKind;
	public var modFolder:String;
	public var luaMode:String;
	public var variables:Map<String, Dynamic>;
	public var scriptList:Array<FunkinLua>;
	public var preview:Bool = false;
	public var previewDispatch:FunkinLua->String->Array<Dynamic>->Dynamic;
	public var previewDispatching:Bool = false;
	var previewProperties:Array<{target:Dynamic, field:String, value:Dynamic, allowMaps:Bool}> = [];

	public function new(kind:LuaHostKind, name:String, host:Dynamic, ?parentState:Dynamic,
			?variables:Map<String, Dynamic>, ?scriptList:Array<FunkinLua>, ?modFolder:String, ?luaMode:String = 'compat')
	{
		this.kind = kind;
		this.name = name;
		this.host = host;
		this.parentState = parentState;
		this.modFolder = modFolder;
		this.luaMode = luaMode;
		this.variables = variables != null ? variables : new Map<String, Dynamic>();
		this.scriptList = scriptList;
	}

	public inline function isPlayState():Bool
		return kind == PLAYSTATE;

	public function rememberPreviewProperty(target:Dynamic, field:String, allowMaps:Bool):Void
	{
		if (!preview || target == null) return;
		for (entry in previewProperties) if (entry.target == target && entry.field == field) return;
		previewProperties.push({target: target, field: field, value: LuaUtils.getVarInArray(target, field, allowMaps), allowMaps: allowMaps});
	}

	public function restorePreviewProperties():Void
	{
		for (entry in previewProperties) try LuaUtils.setVarInArray(entry.target, entry.field, entry.value, entry.allowMaps) catch (_:Dynamic) {}
		previewProperties.resize(0);
	}
}
#end
