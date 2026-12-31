package modchart.pmr.scene;

import modchart.pmr.math.MotionVector3;

class SceneNode extends Transform3D {
	public final id:String;
	public var parent(default,null):SceneNode;
	public var visible:Bool = true;
	public function new(id:String) {
		super();
		this.id = id;
	}

	public function attach(target:SceneNode):Bool {
		var node = target;
		while (node != null) {
			if (node == this) return false;
			node = node.parent;
		}
		parent = target;
		return true;
	}

	public function world(point:MotionVector3):Float {
		var node = this;
		var opacity = 1.0;
		while (node != null) {
			if (!node.visible) return 0;
			node.apply(point);
			opacity *= node.alpha;
			node = node.parent;
		}
		return opacity;
	}
}
