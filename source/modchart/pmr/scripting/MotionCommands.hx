package modchart.pmr.scripting;

import modchart.pmr.graph.EffectLayer;
import modchart.pmr.views.PlayfieldView;
import states.PlayState;
import modchart.pmr.modifiers.PathEffect;
import modchart.pmr.math.MotionVector3;
import psychlua.backend.LuaUtils;

using StringTools;

class MotionCommands {
	final game:PlayState;
	final session:MotionSession;
	final aliases:Map<String,String> = [];
	final names:Map<String,String> = [];
	final warned:Map<String,Bool> = [];
	var nextIndex = 1;
	var lastBeat:Null<Float>;
	var callbacks:Array<{at:Float, duration:Float, view:PlayfieldView, run:Void->Void}> = [];

	public function callback(at:Float, duration:Float, field:Dynamic, run:Void->Void):Bool {
		if (!Math.isFinite(at) || !Math.isFinite(duration) || duration < 0 || session.disposed) return false;
		var view = field == -1 || field == 'all' ? null : resolve(field);
		if (view == null && field != -1 && field != 'all') return false;
		var index = callbacks.length;
		while (index > 0 && callbacks[index - 1].at > at) index--;
		callbacks.insert(index, {at:at, duration:duration, view:view, run:run});
		return true;
	}

	public function tick(seek:Bool) {
		var now = beat();
		var previous = lastBeat;
		lastBeat = now;
		if (seek || (previous != null && now <= previous)) return;
		var count = callbacks.length;
		for (i in 0...count) {
			var event = callbacks[i];
			if (event.at > now) break;
			if (event.view != null && (session.views.get(event.view.id) != event.view || !event.view.activeAt(now))) continue;
			if (event.duration > 0 ? now < event.at + event.duration : previous == null || previous < event.at) event.run();
		}
	}
	public function new(game:PlayState) {
		this.game = game;
		session = game.motionSession;
		for (layer in session.views.get('main').graph.layers) names.set(layer.name.toLowerCase(), layer.name);
		for (axis in ['x','y','z']) {
			aliases.set(axis + 'offset', axis);
			aliases.set('move' + axis, axis);
			aliases.set('transform' + axis, axis);
		}
		aliases.set('angle','angleZ');
		aliases.set('modspline','spline');
		aliases.set('swayx','sway');
		aliases.set('digitalx','digital');
		aliases.set('tandigitalx','tanDigital');
		aliases.set('parabolax','parabola');
		aliases.set('parabolaxoffset','parabolaOffset');
		aliases.set('zigzagxperiod','zigzagPeriod');
		aliases.set('zigzagxoffset','zigzagOffset');
		aliases.set('tornadoxperiod','tornadoPeriod');
		aliases.set('tornadoxoffset','tornadoOffset');
		aliases.set('drunktanx','drunkTan');
		aliases.set('tipsytany','tipsyTan');
		aliases.set('bumpytanz','bumpyTan');
		aliases.set('zigzagx','zigzag');
		aliases.set('tornadox','tornado');
		aliases.set('reverseunbounded','unboundedReverse');
		aliases.set('reverseoffset','reverseOffset');
		aliases.set('holdwidth','holdGirth');
		aliases.set('holdscale','holdGirth');
		aliases.set('noteskew','noteSkewX');
		aliases.set('bumpysize','bumpyZMult');
		aliases.set('bumpymult','bumpyZMult');
		aliases.set('drunkx','drunk');
		aliases.set('tipsyy','tipsy');
		aliases.set('attenuatex','attenuate');
		aliases.set('attenuateoffset','attenuateXOffset');
		aliases.set('cubic','cubicX');
		aliases.set('grouprotate','groupRotateZ');
		aliases.set('paradisecolumnswap','paradiseColumnSwap');
		aliases.set('noholds','noHolds');
		aliases.set('nofreeze','noHolds');
		aliases.set('localrotate','localRotateZ');
		aliases.set('legacyrotate','legacyRotateZ');
		aliases.set('legacylocalrotate','legacyLocalRotateZ');
		aliases.set('columnrotate','columnRotateZ');
		aliases.set('pitch','fieldPitch');
		aliases.set('yaw','fieldYaw');
		aliases.set('centerrotate','centerRotateZ');
		aliases.set('beatx','beat');
		aliases.set('snap','snapX');
		aliases.set('world','worldX');
		aliases.set('transform','x');
		aliases.set('field','fieldX');
		aliases.set('skew','skewX');
		aliases.set('confusionoffsetz','confusionOffset');
		aliases.set('confusionz','confusion');
		aliases.set('tanbumpy','bumpyTan');
		aliases.set('tandrunk','drunkTan');
		aliases.set('squarex','square');
		aliases.set('beatxmult','beatMult');
		aliases.set('beatxoffset','beatOffset');
		aliases.set('beatxspeed','beatSpeed');
		aliases.set('pathtail','arrowPathTail');
		for (axis in ['x','y','z']) {
			aliases.set('confusion' + axis + 'offset', axis == 'z' ? 'confusionOffset' : 'confusionOffset' + axis.toUpperCase());
		}
		aliases.set('worldviewyaw','worldYaw');
		aliases.set('worldviewroll','worldRoll');
		aliases.set('bumpyz','bumpy');
		aliases.set('bumpyzoffset','bumpyOffset');
		aliases.set('bumpyzperiod','bumpyPeriod');
		aliases.set('drunkmult','drunkSize');
		aliases.set('tipsymult','tipsySize');
		aliases.set('fieldrotate','fieldRotateZ');
		aliases.set('rotate','rotateZ');
		aliases.set('fieldscale','fieldScale');
		aliases.set('notescale','scale');
		aliases.set('notesize','scale');
		aliases.set('notespacing','laneSpacing');
		aliases.set('arrowscale','scale');
		aliases.set('perspectivestrength','perspective');
		aliases.set('pathspeed','pathTimeScale');
		aliases.set('pathalpha','arrowPathAlpha');
		aliases.set('paththickness','arrowPathThickness');
		aliases.set('pathtickness','arrowPathThickness');
		aliases.set('pathboundary','arrowPathBoundary');
		aliases.set('wavemult','wavePeriod');
		aliases.set('pathlockreceptor','pathCameraFollow');
		aliases.set('pathlength','pathBound');
		aliases.set('pathoffset','pathPhase');
		aliases.set('luapath','path');
		aliases.set('glowstrength','glow');
		aliases.set('pathoffsetx','pathX');
		aliases.set('pathoffsety','pathY');
		aliases.set('pathoffsetz','pathZ');
	}

	public function resolve(field:Dynamic):PlayfieldView {
		if (field == null) return session.views.get('main');
		if (Std.isOfType(field,String)) return session.views.get(field);
		for (view in session.registry.ordered) if (view.rendererIndex == field) return view;
		return null;
	}

	function fields(field:Dynamic):Array<PlayfieldView> {
		if (field == null || field == -1 || field == 'all') return session.registry.ordered;
		var view = resolve(field);
		return view == null ? [] : [view];
	}

	function effect(view:PlayfieldView, name:String):EffectLayer {
		if (name == null) return null;
		var direct = session.effect(view, name);
		if (direct != null) return direct;
		var key = name.trim().toLowerCase();
		var separator = key.indexOf(':');
		if (separator > 0) {
			var parent = key.substr(0,separator);
			var sub = key.substr(separator + 1);
			var laneMatch = ~/^([a-z]+)([0-9]+)$/;
			if (laneMatch.match(parent)) key = laneMatch.matched(1) + sub + laneMatch.matched(2);
			else key = parent + sub;
		}
		if (key.startsWith('luapath')) key = key.substr(3);
		if (key.startsWith('modspline')) key = key.substr(3);
		var pathControl = ~/^path([0-9]+)(alpha|bound|thickness|tickness)$/;
		if (pathControl.match(key)) key = 'path' + pathControl.matched(2) + pathControl.matched(1);
		var columnRotation = ~/^([0-9]+)rotate([xyz])$/;
		if (columnRotation.match(key)) key = 'columnrotate' + columnRotation.matched(2) + columnRotation.matched(1);
		var transformAxis = ~/^transform([0-9]+)([xyz])$/;
		if (transformAxis.match(key)) key = transformAxis.matched(2) + transformAxis.matched(1);
		var id = aliases.get(key);
		if (id == null) id = names.get(key);
		if (id != null) return session.effect(view, id);
		if (StringTools.startsWith(key, 'spline') && ~/^spline[0-9]*[xyz]((offset)?[0-9]+|type|reset)$/.match(key)) {
			if (session.registerParameter(key)) names.set(key,key);
			return session.effect(view,key);
		}
		var suffix = ~/^([a-z]+)([0-9]+)$/;
		if (suffix.match(key)) {
			var base = suffix.matched(1);
			var lane = Std.parseInt(suffix.matched(2));
			var effectName = aliases.exists(base) ? aliases.get(base) : names.get(base);
			if (effectName != null && lane != null && lane >= 0) {
				var id = effectName + lane;
				if (session.effect(view, id) == null)
					session.addLaneLayer(view, id, effectName, lane);
				return session.effect(view, id);
			}
		}
		if (!warned.exists(key)) {
			warned.set(key, true);
			trace('[PMR] Unknown modifier: $name');
		}
		return null;
	}

	public function alias(name:String, alias:String, field:Dynamic):Bool {
		if (alias == null || alias.length == 0 || names.exists(alias.toLowerCase())) return false;
		var view = field == -1 ? session.views.get('main') : resolve(field);
		var layer = effect(view, name);
		if (layer == null) return false;
		aliases.set(alias.toLowerCase(), layer.name);
		return true;
	}

	public function has(name:String, field:Dynamic):Bool {
		var list = fields(field);
		return list.length > 0 && effect(list[0], name) != null;
	}

	public function chartTime():Float return game.motionSongPosition() - ClientPrefs.data.noteOffset;

	public function beat():Float return Conductor.getBeat(chartTime());

	public function change(name:String, at:Float, duration:Float, value:Float, ease:String, player:Int, field:Dynamic, relative:Bool, immediate:Bool):Bool {
		if (game.playfieldRenderer != null || player < -1 || player >= game.strumLines.length) return false;
		var list = fields(field);
		if (list.length == 0) return false;
		var curve = LuaUtils.getTweenEaseByString(ease);

		var changed = false;
		for (view in list) {
			var layer = effect(view, name);
			if (layer == null) return false;
			var position = immediate && view.paused ? view.motionBeat : at;
			if (player >= 0) {
				var line = game.strumLines[player].id;
				if (view.accepts(line)) changed = session.change(view, layer, line, position, duration, value, relative, immediate, curve) || changed;
			} else {
				changed = session.change(view, layer, null, position, duration, value, relative, immediate, curve) || changed;
			}
		}
		return changed;
	}

	public function get(name:String, player:Int, field:Dynamic):Null<Float> {
		var view = resolve(field);
		if (view == null || player < -1 || player >= game.strumLines.length) return null;
		var line = player < 0 ? null : game.strumLines[player].id;
		if (line != null && !view.accepts(line)) return null;
		var layer = effect(view, name);
		if (layer == null) return null;
		return session.read(view, layer, line, view.paused ? view.motionBeat : beat());
	}

	public function reset(at:Float, player:Int, field:Dynamic, immediate:Bool):Bool {
		var list = fields(field);
		if (list.length == 0 || player < -1 || player >= game.strumLines.length) return false;
		var line = player < 0 ? null : game.strumLines[player].id;
		for (view in list)
			for (layer in view.graph.layers)
				session.change(view, layer, line, at, 0, layer.neutral, false, immediate, null);
		return true;
	}

	public function create(name:Dynamic, at:Null<Float>):Int {
		if (game.playfieldRenderer != null) return -1;
		if (name != null && !Std.isOfType(name,String)) {
			at = name;
			name = null;
		}
		if (at != null && !Math.isFinite(at)) return -1;
		while (resolve(nextIndex) != null) nextIndex++;
		var id = name == null ? 'field' + nextIndex : Std.string(name);
		var existing = session.views.get(id);
		if (existing != null) return at != null && existing.reopen(at) ? existing.rendererIndex : -1;
		if (!session.createView(id, 'all', nextIndex)) return -1;
		if (at != null) session.views.get(id).startBeat = at;
		return nextIndex++;
	}

	public function remove(field:Dynamic, at:Null<Float>):Bool {
		var view = resolve(field);
		if (view == null || view.id == 'main') return false;
		if (at == null) return session.removeView(view.id);
		if (!Math.isFinite(at)) return false;
		view.endBeat = at;
		return true;
	}

	#if LUA_ALLOWED
	public function custom(script:psychlua.backend.FunkinLua, name:String, options:Dynamic, parameters:Array<String>, field:Dynamic):Bool {
		if (options == null || name == null || name.length == 0 || names.exists(name.toLowerCase()) || fields(field).length == 0) return false;
		if (options.render == null && options.visuals == null) return false;
		if (parameters == null) parameters = [];
		for (param in parameters) if (param == null || param.length == 0 || param == name) return false;
		var owner = field == -1 || field == 'all' || field == null ? null : resolve(field).id;
		if (!session.registerModifier(name, new LuaEffect(script, name, options, parameters, owner))) return false;
		if (options.audioClock == true) session.audioClock = true;
		if (options.alwaysRun == true) session.request();
		names.set(name.toLowerCase(), name);
		for (param in parameters) if (session.registerParameter(param)) names.set(param.toLowerCase(), param);
		return true;
	}

	public function node(script:psychlua.backend.FunkinLua, inputs:Array<String>, outputs:Array<String>, func:String, field:Dynamic):Bool {
		var list = fields(field);
		if (list.length == 0 || inputs == null || outputs == null || outputs.length == 0 || func == null || func.length == 0) return false;
		for (view in list) {
			var from = [for (name in inputs) effect(view, name)];
			var to = [for (name in outputs) effect(view, name)];
			if (from.contains(null) || to.contains(null)) return false;
			session.request();
			view.graph.nodes.push(function() {
				if (script.closed || script.lua == null) return;
				var result:Dynamic = script.call(func, [[for (layer in from) layer.value]]);
				if (!Std.isOfType(result, Array)) return;
				var values:Array<Dynamic> = cast result;
				for (i in 0...to.length) {
					if (i < values.length && Std.isOfType(values[i],Float) && Math.isFinite(values[i])) {
						to[i].value = values[i];
						view.values.set(to[i].name, values[i]);
					}
				}
			});
		}
		return true;
	}
	#end

	public function path(name:String, field:Dynamic, action:PathEffect->Bool):Bool {
		var list = fields(field);
		if (list.length == 0) return false;
		for (view in list) {
			var layer = effect(view, name);
			if (layer == null || !Std.isOfType(layer.modifier, PathEffect) || !action(cast layer.modifier)) return false;
		}
		return true;
	}

	public function setPath(name:String, data:Array<Dynamic>, field:Dynamic, lane:Int, samples:Int):Bool {
		if (data == null || data.length < 2 || samples < 0 || samples > 1024 || lane < -1) return false;
		var points:Array<MotionVector3> = [];
		for (entry in data) {
			if (entry == null || !Std.isOfType(entry, Array)) return false;
			var values:Array<Dynamic> = cast entry;
			if (values.length != 3) return false;
			for (value in values) if (!Std.isOfType(value, Float) || !Math.isFinite(value)) return false;
			points.push(new MotionVector3(values[0], values[1], values[2]));
		}
		if (samples > 0) {
			if (points.length != 4) return false;
			points = PathEffect.bezier(points, samples);
		}
		return path(name, field, effect -> effect.setPath(points, lane));
	}

	public function applyModifiers(text:String, player:Int, field:Dynamic):Bool {
		if (text == null || player < 1) return false;
		var applied = true;
		for (entry in text.split(',')) {
			var parts = ~/[ \t]+/g.split(entry.trim());
			if (parts[0] == '*-1') parts.shift();
			if (parts.length != 2) return false;
			var name = parts[1].toLowerCase();
			var value = Std.parseFloat(parts[0]);
			if (name != 'xmod' && !name.startsWith('xoffset') && !name.startsWith('yoffset') && !name.startsWith('zoffset')
				&& !name.startsWith('transform') && !name.startsWith('confusionoffset')) value /= 100;
			applied = change(name, beat(), 0, value, 'linear', player - 1, field, false, true) && applied;
		}
		return applied;
	}
}
