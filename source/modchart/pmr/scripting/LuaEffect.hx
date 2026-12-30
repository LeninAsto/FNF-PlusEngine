package modchart.pmr.scripting;

#if LUA_ALLOWED
import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.MotionModifier.MotionSample;
import psychlua.backend.FunkinLua;

class LuaEffect implements MotionModifier {
	final script:FunkinLua;
	final name:String;
	final render:String;
	final visuals:String;
	final mode:String;
	final parameters:Array<String>;
	public final always:Bool;

	public function new(script:FunkinLua, name:String, options:Dynamic, parameters:Array<String>) {
		this.script = script;
		this.name = name;
		this.parameters = parameters;
		render = options.render;
		visuals = options.visuals;
		mode = options.transformMode;
		always = options.alwaysRun == true;
	}

	public function apply(sample:MotionSample, value:Float, songTime:Float) {
		if (script.closed || script.lua == null || mode == 'note' && sample.receptor || mode == 'receptor' && !sample.receptor) return;
		var params:Dynamic = {
			percent:value, songTime:songTime, beat:sample.beat, distance:sample.distance,
			lane:sample.lane, player:sample.player, field:sample.field, isReceptor:sample.receptor,
			isSustain:sample.sustain, strumTime:sample.strumTime, sourceTime:sample.sourceTime,
			sampleTime:sample.sampleTime
		};
		for (key in parameters) {
			var layer = sample.view.layer(key);
			if (layer != null) Reflect.setField(params,key,layer.amount(sample.line));
		}
		if (render != null) {
			var position = script.call(render, [{x:sample.x,y:sample.y,z:sample.z},params,name]);
			sample.x = read(position,'x',sample.x);
			sample.y = read(position,'y',sample.y);
			sample.z = read(position,'z',sample.z);
		}
		if (visuals != null && sample.center) {
			var visual = script.call(visuals, [{alpha:sample.opacity},params,name]);
			sample.opacity = read(visual,'alpha',sample.opacity);
		}
	}

	static function read(result:Dynamic, key:String, fallback:Float):Float {
		if (result == null || !Reflect.isObject(result)) return fallback;
		var value = Reflect.field(result,key);
		return Std.isOfType(value,Float) && Math.isFinite(value) ? value : fallback;
	}
}
#end
