package modchart.theoh.backend.graphics.renderers;

import flixel.FlxBasic;
import flixel.FlxCamera;
import flixel.util.FlxSignal;
import flixel.util.FlxSort;

@:allow(modchart.theoh.backend.graphics.CtxRenderer)
class BaseRenderer<T:FlxBasic> extends FlxBasic {
	public static inline function noteScriptOffsetX(note:objects.Note):Float {
		return note.offsetX - note.modchartBaseOffsetX + (note.modchartFollowValid ? note.x - note.modchartFollowX + note.modchartDirectionX : 0);
	}

	public static inline function noteScriptOffsetY(note:objects.Note):Float {
		return note.offsetY - note.modchartBaseOffsetY + (note.modchartFollowValid ? note.y - note.modchartFollowY + note.modchartDirectionY : 0);
	}
	private var parent:Null<PlayField>;

	private var view(get, never):View3D;

	function get_view()
		return parent.view;

	public function new(parent:PlayField) {
		super();

		this.parent = parent;
	}

	// Renderer-side
	public function prepare(item:T):Null<DrawCommand> {
		return null;
	}

	public function dispose() {}
}
