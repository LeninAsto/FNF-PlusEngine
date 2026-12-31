package modchart.pmr;

import modchart.pmr.views.PlayfieldView;
import modchart.pmr.views.ViewRegistry;
import modchart.pmr.scene.SceneGraph;
import modchart.pmr.graph.EffectLayer;
import modchart.pmr.core.FrameContext;
import modchart.pmr.math.MotionVector3;
import modchart.pmr.modifiers.MotionModifier;
import modchart.pmr.modifiers.ChannelEffect;
import modchart.pmr.modifiers.PathEffect;
import modchart.pmr.modifiers.MotionModifier.MotionSample;
import modchart.pmr.modifiers.legacy.LegacyReverse;
import modchart.pmr.modifiers.legacy.LegacyDrunk;
import modchart.pmr.modifiers.legacy.LegacyTipsy;
import modchart.pmr.timeline.Timeline;

class MotionSession {
	public var holdSubdivisions:Int = 2;
	public final scene = new SceneGraph();
	public final frame = new FrameContext();
	public final registry:ViewRegistry;
	public final views:Map<String,PlayfieldView>;
	public var beat(default, null):Float = 0;
	public var songTime(default, null):Float = 0;
	public var disposed(default, null):Bool = false;
	var modifiers:Map<String,MotionModifier> = [];
	var modifierNames:Array<String> = [];
	var timeline:Timeline = new Timeline();

	public function new() {
		registry = new ViewRegistry(scene);
		views = registry.byId;
		registerModifier('path', new PathEffect());
		registerModifier('reverse', new LegacyReverse());
		registerModifier('drunk', new LegacyDrunk());
		registerModifier('tipsy', new LegacyTipsy());
		for (name in ['x','y','z','scale','scaleX','scaleY','tiny','confusion','alpha','stealth','xmod','bumpy','bounce',
			'flip','invert','alternate','split','cross','beat','tornado','square','zigzag','sawtooth','spiralaxis',
			'boost','brake','wave','vibrate','hidden','sudden','dark','skewX','skewY','opponentSwap','centered',
			'drunkY','drunkZ','tipsyX','tipsyZ','fieldX','fieldY','fieldZ','fieldPitch','fieldYaw','fieldRoll','fieldScaleX','fieldScaleY'])
			registerModifier(name, new ChannelEffect(name));
		createView('main', 'all', 0);
	}

	public function registerModifier(name:String, modifier:MotionModifier):Bool {
		if (disposed || name == null || name.length == 0 || name.indexOf('\x00') >= 0 || modifier == null || modifiers.exists(name)) return false;
		modifiers.set(name, modifier);
		modifierNames.push(name);
		for (view in registry.ordered) install(view, new EffectLayer(name, modifier, 0, 'add', 1, -1, 'all'));
		return true;
	}

	public function registerParameter(name:String):Bool {
		if (disposed || name == null || name.length == 0 || name.indexOf('\x00') >= 0 || modifiers.exists(name)) return false;
		modifiers.set(name, null);
		modifierNames.push(name);
		for (view in registry.ordered) install(view, new EffectLayer(name, null, 0, 'add', 1, -1, 'all'));
		return true;
	}

	public function createView(id:String, source:String, index:Int):Bool {
		return createField(id, [source], index);
	}

	public function createField(id:String, sources:Array<String>, index:Int):Bool {
		if (disposed || scene.nodes.exists(id)) return false;
		var view = registry.create(id, sources, index);
		if (view == null) return false;
		for (name in modifierNames) install(view, new EffectLayer(name, modifiers.get(name), 0, 'add', 1, -1, 'all'));
		return true;
	}

	public function addLayer(field:String, id:String, name:String, priority:Int, mode:String, weight:Float, lane:Int, target:String):Bool {
		var view = views.get(field);
		if (view == null || modifiers.get(name) == null || id == null || id.length == 0 || id.indexOf('\x00') >= 0
			|| !['add','replace','blend','multiply'].contains(mode) || !['all','note','hold','receptor'].contains(target)
			|| !Math.isFinite(weight) || weight < 0 || weight > 1 || lane < -1) return false;
		for (layer in view.graph.layers) if (layer.name == id) return false;
		install(view, new EffectLayer(id, modifiers.get(name), priority, mode, weight, lane, target));
		return true;
	}

	function install(view:PlayfieldView, layer:EffectLayer) {
		layer.parameter = layer.modifier == null;
		#if LUA_ALLOWED
		if (Std.isOfType(layer.modifier, modchart.pmr.scripting.LuaEffect))
			layer.always = cast(layer.modifier, modchart.pmr.scripting.LuaEffect).always;
		#end
		if (Std.isOfType(layer.modifier, PathEffect)) layer.modifier = new PathEffect();
		layer.track = key(view.id, 'effect:' + layer.name);
		if (Std.isOfType(layer.modifier, ChannelEffect)) layer.neutral = cast(layer.modifier, ChannelEffect).neutral;
		layer.value = layer.neutral;
		view.graph.add(layer);
	}

	public function removeView(id:String):Bool {
		if (disposed || id == null || id == 'main' || !views.exists(id)) return false;
		for (name in views.get(id).channels) timeline.remove(key(id, name));
		for (layer in views.get(id).graph.layers) {
			timeline.remove(layer.track);
			for (track in layer.lineTracks) timeline.remove(track);
		}
		registry.remove(id);
		return true;
	}

	public function schedule(name:String, field:String, at:Float, duration:Float, value:Float, ease:String = 'linear'):Bool {
		if (disposed || name == null || field == null || !views.exists(field)) return false;
		if (['x','y','z','pitch','yaw','roll','scale','alpha'].contains(name)) {
			if (name == 'scale' && value <= 0 || name == 'alpha' && (value < 0 || value > 1)) return false;
			return timeline.add(key(field, name), at, duration, value, ease, views.get(field).baseline(name));
		}
		for (layer in views.get(field).graph.layers)
			if (layer.name == name) return timeline.add(layer.track, at, duration, value, ease, layer.neutral);
		return false;
	}

	public function effect(view:PlayfieldView, name:String):EffectLayer {
		if (view == null || name == null) return null;
		return view.layer(name);
	}

	public function change(view:PlayfieldView, layer:EffectLayer, line:String, at:Float, duration:Float, value:Float,
			relative:Bool, immediate:Bool, curve:Float->Float):Bool {
		if (disposed || view == null || layer == null || !Math.isFinite(value) || !Math.isFinite(at)
			|| !Math.isFinite(duration) || duration < 0 || (line != null && !view.accepts(line))) return false;
		var track = layer.track;
		if (line != null) {
			if (!layer.lineTracks.exists(line)) {
				layer.lines.push(line);
				layer.lineTracks.set(line, key(track, line));
			}
			track = layer.lineTracks.get(line);
		}
		if (immediate) {
			var next = relative ? read(view, layer, line, at) + value : value;
			if (line == null) {
				layer.immediate = next;
				layer.immediateAt = at;
				layer.live.clear();
				for (id in layer.lines) {
					layer.live.set(id, next);
					layer.liveAt.set(id, at);
				}
			} else {
				layer.live.set(line, next);
				layer.liveAt.set(line, at);
			}
			return true;
		}
		if (line == null) {
			if (layer.immediate != null && at <= layer.immediateAt) layer.immediate = null;
			if (duration > 0 && layer.immediate != null && at >= layer.immediateAt)
				timeline.add(track, at, 0, layer.immediate, 'linear', layer.neutral);
			for (other in layer.lineTracks)
				timeline.add(other, at, duration, value, 'linear', layer.neutral, relative, curve);
		} else if (layer.live.exists(line)) {
			if (duration > 0 && at >= layer.liveAt.get(line))
				timeline.add(track, at, 0, layer.live.get(line), 'linear', layer.neutral);
			if (at <= layer.liveAt.get(line)) layer.live.remove(line);
		}
		var initial = line == null ? layer.neutral : timeline.value(layer.track, at, layer.neutral);
		return timeline.add(track, at, duration, value, 'linear', initial, relative, curve);
	}

	public function read(view:PlayfieldView, layer:EffectLayer, line:String, at:Float):Float {
		if (line != null && layer.live.exists(line) && timeline.start(layer.lineTracks.get(line), at) <= layer.liveAt.get(line))
			return layer.live.get(line);
		var base = layer.immediate != null && timeline.start(layer.track, at) <= layer.immediateAt
			? layer.immediate : timeline.value(layer.track, at, layer.neutral);
		return line == null ? base : timeline.value(layer.lineTracks.get(line), at, base);
	}

	public function update(time:Float, currentBeat:Float, seek:Bool = false):Void {
		if (disposed || !Math.isFinite(time) || !Math.isFinite(currentBeat)) return;
		seek = seek || time < songTime;
		frame.sample(time, currentBeat, time);
		scene.prepare();
		songTime = time;
		beat = currentBeat;
		for (view in registry.ordered) {
			view.tick(time, beat, seek);
			for (name in view.channels) view.setChannel(name, timeline.value(key(view.id, name), view.motionBeat, view.baseline(name)));
			view.prepare();
			for (layer in view.graph.layers) {
				if (seek) {
					layer.immediate = null;
					layer.live.clear();
				}
				layer.value = read(view, layer, null, view.motionBeat);
				for (line in layer.lines) {
					layer.overrides.set(line, read(view, layer, line, view.motionBeat));
				}
				view.values.set(layer.name, layer.value);
			}
			view.graph.prepare();
		}
	}

	public function evaluate(view:PlayfieldView, sample:MotionSample, point:MotionVector3):Float {
		if (disposed || view == null || views.get(view.id) != view || !view.accepts(sample.line)) return 0;
		return view.graph.evaluate(view, sample, point);
	}

	public function dispose():Void {
		if (disposed) return;
		disposed = true;
		timeline.clear();
		views.clear();
		registry.ordered.resize(0);
		modifiers.clear();
		modifierNames.resize(0);
	}

	static inline function key(field:String, name:String):String return field + '\x00' + name;
}
