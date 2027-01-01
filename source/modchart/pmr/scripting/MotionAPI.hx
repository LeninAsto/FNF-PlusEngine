package modchart.pmr.scripting;

import modchart.pmr.scene.Transform3D;
import modchart.pmr.views.PlayfieldView;
import states.PlayState;

class MotionAPI {
	final session:MotionSession;
	final game:PlayState;

	public function new(game:PlayState, session:MotionSession) {
		this.game = game;
		this.session = session;
	}

	public function create(id:String, sources:String):Bool {
		if (sources == null) return false;
		var lines = [for (line in sources.split(',')) StringTools.trim(line).toLowerCase()];
		for (line in lines) if (line != 'all' && game.getStrumLine(line) == null) return false;
		var index = 1;
		for (view in session.registry.ordered) index = Std.int(Math.max(index, view.rendererIndex + 1));
		return session.createField(id, lines, index);
	}

	public function repeatX(id:String, spacing:Float, count:Int):Bool {
		var view = session.views.get(id);
		if (view == null || session.disposed || !Math.isFinite(spacing) || count < 0 || count > 16) return false;
		view.copiesX.resize(0);
		if (spacing != 0) {
			for (i in 1...count + 1) {
				view.copiesX.push(-i * spacing);
				view.copiesX.push(i * spacing);
			}
		}
		if (view.copiesX.length > 0) session.request();
		return true;
	}

	public function actor(id:String, parent:String):Bool {
		return !session.disposed && !session.views.exists(id) && session.scene.create(id, parent);
	}

	public function parent(id:String, parent:String):Bool {
		var view = session.views.get(id);
		return view != null && session.scene.nodes.exists(parent) && view.attach(session.scene.nodes.get(parent));
	}

	public function pivot(id:String, x:Float, y:Float):Bool {
		var node:Transform3D = session.views.get(id);
		if (node == null) node = session.scene.nodes.get(id);
		if (node == null || session.disposed || !Math.isFinite(x) || !Math.isFinite(y)) return false;
		if (node is PlayfieldView) cast(node, PlayfieldView).customPivot = true;
		node.pivotX = x;
		node.pivotY = y;
		return true;
	}

	public function remove(id:String):Bool return session.removeView(id);

	public function transform(id:String, x:Float, y:Float, z:Float, pitch:Float, yaw:Float, roll:Float, scale:Float, alpha:Float):Bool {
		var node:Transform3D = session.views.get(id);
		if (node == null) node = session.scene.nodes.get(id);
		if (node == null || session.disposed || scale <= 0 || alpha < 0 || alpha > 1) return false;
		for (v in [x,y,z,pitch,yaw,roll,scale,alpha]) if (!Math.isFinite(v)) return false;
		session.request();
		node.x = x;
		node.y = y;
		node.z = z;
		node.pitch = pitch;
		node.yaw = yaw;
		node.roll = roll;
		node.scale = scale;
		node.alpha = alpha;
		return true;
	}

	public function camera(id:String, fov:Float):Bool {
		var view = session.views.get(id);
		if (view == null || !Math.isFinite(fov) || fov < 1 || fov > 170) return false;
		session.request();
		view.camera.fov = fov;
		return true;
	}

	public function pause(id:String, paused:Bool):Bool {
		var view = session.views.get(id);
		if (view == null) return false;
		view.paused = paused;
		return true;
	}

	public function layer(id:String, name:String, effect:String, priority:Int, mode:String, weight:Float, lane:Int, target:String):Bool {
		return session.addLayer(id, name, effect, priority, mode, weight, lane, target);
	}

	public function set(id:String, name:String, at:Float, value:Float):Bool return session.schedule(name, id, at, 0, value);
	public function ease(id:String, name:String, at:Float, duration:Float, value:Float, curve:String):Bool {
		return session.schedule(name, id, at, duration, value, curve);
	}
}
