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
	public var requested(default,null):Bool = false;
	public var holdSubdivisions:Int = 2;
	public var optimizeHolds:Bool = false;
	public var beatDuration:Float = 500;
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
		registerModifier('spline', new modchart.pmr.modifiers.SplineEffect());
		registerModifier('reverse', new LegacyReverse());
		registerModifier('drunk', new LegacyDrunk());
		registerModifier('tipsy', new LegacyTipsy());
		for (name in ['x','y','z','scale','scaleX','scaleY','mini','stretch','squish','zoom','localZoom','angleX','angleY','angleZ','confusionOffset','confusionOffsetX','confusionOffsetY','rotateX','rotateY','rotateZ','legacyRotateX','legacyRotateY','legacyRotateZ','centerRotateX','centerRotateY','centerRotateZ','legacyLocalRotateX','legacyLocalRotateY','legacyLocalRotateZ',
			'cubicX','cubicY','cubicZ','snapX','snapY','snapZ','bounceX','bounceY','bounceZ','blink','drunkTan','bumpyTan','bumpyTanX','bumpyTanY','carousel',
			'fieldSkewX','fieldSkewY','worldX','worldY','worldZ','worldPitch','worldYaw','worldRoll','worldScaleX','worldScaleY','worldScaleZ','worldViewX','worldViewY','worldViewZ','worldViewPitch','fieldDepth','fieldRotateX','fieldRotateY','fieldRotateZ','hallway','distant','incoming','space','perspectiveTilt','perspectiveSkew','scrollAngleX','scrollAngleY','scrollAngleZ','cmod','mmod','tiny','confusion','alpha','stealth','xmod','bumpy','bounce',
			'flip','invert','alternate','split','cross','beat','tornado','square','squareY','squareZ','zigzag','sawtooth','sawtoothY','sawtoothZ','spiralaxis','spiralX','spiralY','spiralZ',
			'boost','brake','wave','vibrate','hidden','sudden','dark','skewX','skewY','opponentSwap','centered','centered2',
			'drunkY','drunkZ','tipsyX','tipsyZ','dizzy','twirl','roll','tangent','radionic','pulse','pulseX','pulseY','pulseInner','pulseOuter','ellipse','expand','digital',
			'parabola','spiral','sway','wiggle','boomerang','attenuate','receptorScroll','curvedScrollX','curvedScrollY',
			'curvedScrollZ','confusionX','confusionY','tinyX','tinyY','tinyZ','bumpyX','bumpyY','beatY','beatZ','fieldX','fieldY','fieldZ','fieldPitch','fieldYaw','fieldRoll','fieldScaleX','fieldScaleY','fieldScale','laneSpacing'])
			registerModifier(name, new ChannelEffect(name));
		for (name in ['drunkSpeed','drunkSize','drunkPeriod','tipsySpeed','tipsySize','tipsyPeriod','beatSpeed','beatMult',
			'bumpyPeriod','bumpyOffset','wavePeriod','bounceSpeed','bounceOffset','snapXInterval','snapYInterval','snapZInterval',
			'blinkSpeed','blinkOffset','blinkDuty','drunkTanPeriod','drunkTanSpeed','drunkTanOffset','carouselSpeed','carouselStart','carouselEnd',
			'worldOriginX','worldOriginY','worldOriginZ','fieldOriginX','fieldOriginY','fieldOriginZ','scrollStopStart','scrollStopLength','scrollSlowStart','scrollSlowLength','scrollSlowRate','receptorScrollStart','spawnTime','orient','noteAlpha','holdAlpha','receptorAlpha','tornadoPeriod','hiddenOffset','suddenOffset','pathBound','pathTimeScale','pathMode','pathLocal','pathPreserveOffsets','pathCenter','pathCenterY','pathLaneCenter',
			'arrowPathAlpha','arrowPathThickness','pathCameraFollow','pathCameraFreezeX','pathCameraFreezeY','pathCameraFreezeZ','dizzyHolds',
			'holdGirth','attenuateXOffset','noteSkewX','noteSkewY','perspective','mineStealth','reverseOffset','unboundedReverse','beatOffset','drunkOffset','tipsyOffset','pathX','pathY','pathZ',
			'pathPhase','bumpyYOffset','bumpyYMult','bumpyZMult','tornadoSize','tornadoOffset','waveSize','waveOffset',
			'glow','alphaGlow','noteAlphaGlow','holdAlphaGlow','receptorAlphaGlow','stealthGlow','darkGlow','hiddenGlow','suddenGlow','mineStealthGlow','blinkGlow',
			'pulseSpeed','pulseOffset','pulseMin','pulseMax','pulsePeriod','pulsePathOffset','ellipseRadiusX','ellipseRadiusY','ellipsePhase','ellipseMode','ellipseSpeed',
			'pathRelative','pathDriveSpeed','tangentLimit','curvedScrollPeriod','sawtoothPeriod','sawtoothOffset','sawtoothYPeriod','sawtoothYOffset','sawtoothZPeriod','sawtoothZOffset','bumpyXMult','bumpyXOffset','bumpyXPeriod','bumpyYPeriod','arrowPathBoundary','arrowPathTail','dizzySpeed','twirlSpeed','rollSpeed','bumpyTanOffset','bumpyTanPeriod','bumpyTanXOffset','bumpyTanXPeriod','bumpyTanYOffset','bumpyTanYPeriod','cosecant','beatYMult','beatZMult','beatYOffset','beatZOffset','beatYSpeed','beatZSpeed','hiddenStart','hiddenEnd','suddenStart','suddenEnd'])
			registerParameter(name);
		for (axis in ['X','Y','Z']) {
			for (suffix in ['Period','Speed','Offset','Spacing']) registerParameter('spiral' + axis + suffix);
			var square = axis == 'X' ? 'square' : 'square' + axis;
			registerParameter(square + 'Period');
			registerParameter(square + 'Offset');
		}
		createView('main', 'all', 0);
	}

	public function registerModifier(name:String, modifier:MotionModifier):Bool {
		if (disposed || name == null || name.length == 0 || name.indexOf('\x00') >= 0 || modifier == null || modifiers.exists(name)) return false;
		modifiers.set(name, modifier);
		modifierNames.push(name);
		for (view in registry.ordered) install(view, new EffectLayer(name, modifier, priority(name), 'add', 1, -1, 'all'));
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
		if (id != 'main') requested = true;
		for (name in modifierNames) install(view, new EffectLayer(name, modifiers.get(name), priority(name), 'add', 1, -1, 'all'));
		return true;
	}

	public function addLaneLayer(view:PlayfieldView, id:String, base:String, lane:Int) {
		var source = view.layer(base);
		if (source == null || lane < 0 || view.layer(id) != null) return;
		var layer = new EffectLayer(id, source.modifier, source.priority, 'add', 1, lane, 'all');
		install(view, layer);
		if (source.modifier is PathEffect) layer.modifier = source.modifier;
		layer.neutral = source.neutral;
		layer.value = source.neutral;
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

	static function priority(name:String):Int {
		return switch (name) {
			case 'cmod': -5;
			case 'mmod': -4;
			case 'xmod': -3;
			case 'reverse': -2;
			case 'alternate','split','cross': -1;
			case 'angleZ','confusion','confusionOffset','dizzy': 1;
			case 'angleY','confusionY','confusionOffsetY','twirl': 2;
			case 'angleX','confusionX','confusionOffsetX','roll': 3;
			case 'scrollAngleX','scrollAngleY','scrollAngleZ','curvedScrollX','curvedScrollY','curvedScrollZ': 1;
			case 'path','spline': 2;
			case 'radionic','receptorScroll': 4;
			case 'carousel','snapX','snapY','snapZ': 6;
			case 'zoom','localZoom': 8;
			case 'rotateX','rotateY','rotateZ','legacyRotateX','legacyRotateY','legacyRotateZ',
				'centerRotateX','centerRotateY','centerRotateZ','legacyLocalRotateX','legacyLocalRotateY','legacyLocalRotateZ': 9;
			case 'fieldScaleX','fieldScaleY','fieldScale': 9;
			case 'fieldRoll','fieldRotateZ': 10;
			case 'fieldYaw','fieldRotateY': 11;
			case 'fieldPitch','fieldRotateX': 12;
			case 'fieldX','fieldY','fieldZ','fieldDepth': 13;
			case 'worldScaleX','worldScaleY','worldScaleZ': 13;
			case 'worldRoll': 14;
			case 'worldYaw': 15;
			case 'worldPitch','worldViewPitch': 16;
			case 'worldX','worldY','worldZ','worldViewX','worldViewY','worldViewZ': 17;
			default: 0;
		}
	}

	function install(view:PlayfieldView, layer:EffectLayer) {
		layer.parameter = layer.modifier == null;
		if (layer.parameter) layer.neutral = switch (layer.name) {
			case 'drunkSize','tipsySize','tipsyPeriod','beatSpeed','beatYSpeed','beatZSpeed',
				'perspective','wavePeriod','pathTimeScale','holdGirth','bumpyYMult','bumpyZMult','tornadoSize','waveSize','bumpyXMult': 1;
			case 'glow','alphaGlow','noteAlphaGlow','holdAlphaGlow','receptorAlphaGlow','stealthGlow','darkGlow','hiddenGlow','suddenGlow','mineStealthGlow','blinkGlow','pulseSpeed','ellipseSpeed': 1;
			case 'pulseMin': 0.75;
			case 'pulseMax': 1.25;
			case 'noteAlpha','holdAlpha','receptorAlpha','carouselSpeed','scrollSlowRate','receptorScrollStart','dizzyHolds': 1;
			case 'pathCameraFreezeX','pathCameraFreezeY','pathCameraFreezeZ': -1;
			case 'snapXInterval','snapYInterval','snapZInterval': 64;
			case 'arrowPathThickness': 2;
			case 'arrowPathTail': 64;
			case 'arrowPathBoundary': 0;
			case 'blinkSpeed': 8;
			case 'blinkDuty': 0.5;
			case 'tangentLimit': 4;
			case 'hiddenStart','suddenStart': 5;
			case 'hiddenEnd','suddenEnd': 3;
			case 'pathBound': 1000;
			default: 0;
		}
		#if LUA_ALLOWED
		if (layer.modifier is modchart.pmr.scripting.LuaEffect) {
			var effect:modchart.pmr.scripting.LuaEffect = cast layer.modifier;
			layer.always = effect.always && effect.accepts(view.id);
		}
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
			if (!timeline.add(key(field, name), at, duration, value, ease, views.get(field).baseline(name))) return false;
			requested = true;
			return true;
		}
		var layer = effect(views.get(field), name);
		if (layer == null || !timeline.add(layer.track, at, duration, value, ease, layer.neutral)) return false;
		requested = true;
		return true;
	}

	public function effect(view:PlayfieldView, name:String):EffectLayer {
		if (view == null || name == null) return null;
		return view.layer(name);
	}

	public function change(view:PlayfieldView, layer:EffectLayer, line:String, at:Float, duration:Float, value:Float,
			relative:Bool, immediate:Bool, curve:Float->Float):Bool {
		if (disposed || view == null || layer == null || !Math.isFinite(value) || !Math.isFinite(at)
			|| !Math.isFinite(duration) || duration < 0 || (line != null && !view.accepts(line))) return false;
		requested = true;
		if (StringTools.startsWith(layer.name, 'spline') && layer.parameter) view.layer('spline').always = true;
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
				if (layer.name == 'fieldOriginX' || layer.name == 'fieldOriginY' || layer.name == 'fieldOriginZ' || StringTools.startsWith(layer.name, 'arrowPathAlpha'))
					layer.assigned = layer.immediate != null || timeline.start(layer.track, view.motionBeat) != Math.NEGATIVE_INFINITY;
				for (line in layer.lines) {
					layer.overrides.set(line, read(view, layer, line, view.motionBeat));
				}
				view.values.set(layer.name, layer.value);
			}
			view.graph.prepare();
		}
	}

	public function spawnWindow(at:Float):Float {
		var window = 0.0;
		for (view in registry.ordered) {
			if (!view.activeAt(at)) continue;
			var layer = view.graph.byName.get('spawnTime');
			window = Math.max(window, read(view, layer, null, at));
			for (line in layer.lines) window = Math.max(window, read(view, layer, line, at));
		}
		return window;
	}

	public function evaluate(view:PlayfieldView, sample:MotionSample, point:MotionVector3, local:Bool = false):Float {
		if (disposed || view == null || views.get(view.id) != view || !view.accepts(sample.line)) return 0;
		sample.view = view;
		sample.field = view.id;
		sample.beat = view.motionBeat;
		if (sample.opacity == null) sample.opacity = 1;
		return view.graph.evaluate(view, sample, point, local);
	}

	public function request() {
		if (!disposed) requested = true;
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
