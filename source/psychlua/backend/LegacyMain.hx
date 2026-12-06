package psychlua.backend;

/**
 * Narrow compatibility view of the historic root `Main` class.
 *
 * Old Psych mods commonly use Main.fpsVar to hide or read the FPS counter.
 * Exposing the real boot class would also expose native/debug internals, so
 * HScript and Lua receive this facade through ClassResolver instead.
 */
class LegacyMain
{
	public static var fpsVar(get, never):LegacyFPSCounter;

	static final fpsCounter:LegacyFPSCounter = new LegacyFPSCounter();

	static inline function get_fpsVar():LegacyFPSCounter
		return fpsCounter;
}

class LegacyFPSCounter
{
	public var visible(get, set):Bool;
	public var currentFPS(get, never):Float;
	public var memoryMegas(get, never):Float;
	public var text(get, set):String;
	public var textColor(get, set):Int;
	public var updateText(get, set):Void->Void;
	public var x(get, set):Float;
	public var y(get, set):Float;
	public var alpha(get, set):Float;

	public function new() {}

	inline function get_visible():Bool
		return Main.fpsVar != null && Main.fpsVar.visible;

	inline function set_visible(value:Bool):Bool
	{
		if (Main.fpsVar != null)
			Main.fpsVar.visible = value;
		return value;
	}

	inline function get_currentFPS():Float
		return Main.fpsVar != null ? Main.fpsVar.currentFPS : 0;

	inline function get_memoryMegas():Float return Main.fpsVar != null ? Main.fpsVar.memoryMegas : 0;
	inline function get_x():Float return Main.fpsVar != null ? Main.fpsVar.x : 0;
	inline function set_x(value:Float):Float return Main.fpsVar != null ? (Main.fpsVar.x = value) : value;
	inline function get_y():Float return Main.fpsVar != null ? Main.fpsVar.y : 0;
	inline function set_y(value:Float):Float return Main.fpsVar != null ? (Main.fpsVar.y = value) : value;
	inline function get_alpha():Float return Main.fpsVar != null ? Main.fpsVar.alpha : 1;
	inline function set_alpha(value:Float):Float return Main.fpsVar != null ? (Main.fpsVar.alpha = value) : value;
	inline function get_text():String return Main.fpsVar != null ? Main.fpsVar.text : '';
	inline function set_text(value:String):String return Main.fpsVar != null ? (Main.fpsVar.text = value) : value;
	inline function get_textColor():Int return Main.fpsVar != null ? Main.fpsVar.textColor : 0xFFFFFF;
	inline function set_textColor(value:Int):Int return Main.fpsVar != null ? (Main.fpsVar.textColor = value) : value;
	inline function get_updateText():Void->Void return Main.fpsVar != null ? Main.fpsVar.updateText : null;
	inline function set_updateText(value:Void->Void):Void->Void
	{
		if (Main.fpsVar != null && value != null) Main.fpsVar.updateText = value;
		return value;
	}
}
