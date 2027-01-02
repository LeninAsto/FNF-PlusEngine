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
	final field:String;
	final chartTime:Bool;
	final targets:Array<String>;
	final parameters:Array<String>;
	public final always:Bool;
	public final centerline:Bool;

	public function new(script:FunkinLua, name:String, options:Dynamic, parameters:Array<String>, field:String) {
		this.script = script;
		this.name = name;
		this.parameters = parameters;
		this.field = field;
		chartTime = options.chartTime == true;
		var target:String = options.target;
		targets = target == null ? ['all'] : [for (part in target.split(',')) StringTools.trim(part).toLowerCase()];
		render = options.render;
		visuals = options.visuals;
		mode = options.transformMode;
		always = options.alwaysRun == true;
		centerline = options.centerline == true && render != null;
	}

	public function accepts(id:String):Bool return field == null || field == id;

	public function apply(sample:MotionSample, value:Float, songTime:Float) {
		if (!accepts(sample.field) || script.closed || script.lua == null || mode == 'note' && sample.receptor || mode == 'receptor' && !sample.receptor) return;
		if (!targets.contains('all') && !targets.contains(sample.receptor ? 'receptor' : 'note')
			&& !(sample.sustain && targets.contains('hold'))) return;
		var offset = chartTime && sample.noteOffset != null ? sample.noteOffset : 0;
		var params:Dynamic = {
			percent:value, songTime:songTime - offset, beat:sample.beat, distance:sample.timeDistance, isTapArrow:!sample.receptor,
			pixelsPerMs:sample.pixelsPerMs, isPath:sample.pathProbe == true, isHoldBody:sample.sustain && sample.sustainEnd != true,
			lane:sample.lane, player:sample.player, field:sample.field, isReceptor:sample.receptor,
			isSustain:sample.sustain, isSustainEnd:sample.sustainEnd == true,
			strumTime:sample.strumTime - offset, sourceTime:sample.sourceTime - offset,
			sampleTime:sample.sampleTime - offset
		};
		for (key in parameters) {
			var layer = sample.view.layer(key);
			if (layer != null) Reflect.setField(params,key,layer.amount(sample.line));
		}
		if (render != null) {
			var dx = sample.localX == null ? 0 : sample.localX;
			var dy = sample.localY == null ? 0 : sample.localY;
			var dz = sample.localZ == null ? 0 : sample.localZ;
			var position = script.call(render, [{x:sample.x - dx,y:sample.y - dy,z:sample.z - dz},params,name]);
			sample.x = read(position,'x',sample.x - dx) + dx;
			sample.y = read(position,'y',sample.y - dy) + dy;
			sample.z = read(position,'z',sample.z - dz) + dz;
		}
		if (visuals != null && sample.center) {
			var item = sample.visual;
			if (item == null) return;
			var visual = script.call(visuals, [{alpha:sample.opacity,glow:sample.glow,angleX:item.angleX,angleY:item.angleY,
				angleZ:item.angleZ,scaleX:item.scaleX,scaleY:item.scaleY,planeXX:item.planeXX,planeXY:item.planeXY,
				planeXZ:item.planeXZ,planeYX:item.planeYX,planeYY:item.planeYY,planeYZ:item.planeYZ,
				fieldAngleX:item.fieldAngleX,fieldAngleY:item.fieldAngleY,fieldAngleZ:item.fieldAngleZ,
				holdDirection:item.holdDirection,holdAngle:item.holdAngle,holdWidth:item.holdWidth},params,name]);
			item.angleX = read(visual,'angleX',item.angleX);
			item.angleY = read(visual,'angleY',item.angleY);
			item.angleZ = read(visual,'angleZ',item.angleZ);
			item.scaleX = read(visual,'scaleX',item.scaleX);
			item.scaleY = read(visual,'scaleY',item.scaleY);
			item.planeXX = read(visual,'planeXX',item.planeXX);
			item.planeXY = read(visual,'planeXY',item.planeXY);
			item.planeXZ = read(visual,'planeXZ',item.planeXZ);
			item.planeYX = read(visual,'planeYX',item.planeYX);
			item.planeYY = read(visual,'planeYY',item.planeYY);
			item.planeYZ = read(visual,'planeYZ',item.planeYZ);
			item.fieldAngleX = read(visual,'fieldAngleX',item.fieldAngleX);
			item.fieldAngleY = read(visual,'fieldAngleY',item.fieldAngleY);
			item.fieldAngleZ = read(visual,'fieldAngleZ',item.fieldAngleZ);
			item.holdWidth = read(visual,'holdWidth',item.holdWidth);
			item.holdDirection = Std.int(read(visual,'holdDirection',item.holdDirection));
			item.holdAngle = read(visual,'holdAngle',item.holdAngle);
			sample.opacity = read(visual,'alpha',sample.opacity);
			sample.glow = read(visual,'glow',sample.glow);
		}
	}

	static function read(result:Dynamic, key:String, fallback:Float):Float {
		if (result == null || !Reflect.isObject(result)) return fallback;
		var value = Reflect.field(result,key);
		return Std.isOfType(value,Float) && Math.isFinite(value) ? value : fallback;
	}
}
#end
