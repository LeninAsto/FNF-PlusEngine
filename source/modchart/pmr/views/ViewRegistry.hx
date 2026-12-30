package modchart.pmr.views;

import modchart.pmr.scene.SceneGraph;

class ViewRegistry {
	public final byId:Map<String,PlayfieldView> = [];
	public final ordered:Array<PlayfieldView> = [];
	final scene:SceneGraph;
	public function new(scene:SceneGraph) {
		this.scene = scene;
	}

	public function create(id:String, sources:Array<String>, index:Int):PlayfieldView {
		if (id == null || id.length == 0 || id.indexOf('\x00') >= 0 || byId.exists(id) || index < 0 || sources == null || sources.length == 0) return null;
		for (source in sources) if (source == null || source.length == 0) return null;
		for (view in ordered) if (view.rendererIndex == index) return null;
		var view = new PlayfieldView(id, sources, index);
		view.attach(scene.world);
		byId.set(id, view);
		ordered.push(view);
		return view;
	}

	public function remove(id:String) {
		ordered.remove(byId.get(id));
		byId.remove(id);
	}
}
