package modchart.pmr.scene;

class SceneGraph {
	public final world = new SceneNode('world');
	public final hud = new SceneNode('hud');
	public final nodes:Map<String,SceneNode> = [];
	public function new() {
		nodes.set(world.id, world);
		nodes.set(hud.id, hud);
	}

	public function create(id:String, parent:String):Bool {
		if (id == null || id.length == 0 || nodes.exists(id) || !nodes.exists(parent)) return false;
		var node = new SceneNode(id);
		node.attach(nodes.get(parent));
		nodes.set(id, node);
		return true;
	}

	public function prepare() {
		for (node in nodes) node.prepare();
	}
}
