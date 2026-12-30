package modchart.pmr.rendering;

import modchart.pmr.views.PlayfieldView;
import modchart.pmr.core.NoteSnapshot;
import modchart.pmr.core.ReceptorSnapshot;

class RenderItem {
	public var view:PlayfieldView;
	public var sprite:FlxSprite;
	public var note:NoteSnapshot;
	public var receptor:ReceptorSnapshot;
	public var depth:Float;
	public var order:Int;
	public var opacity:Float;
	public function new() {}
}

class RenderQueue {
	public final items:Array<RenderItem> = [];
	final pool:Array<RenderItem> = [];
	public function new() {}

	public function push(view:PlayfieldView, sprite:FlxSprite, receptor:ReceptorSnapshot, note:NoteSnapshot):RenderItem {
		var item = pool.length > 0 ? pool.pop() : new RenderItem();
		item.order = items.length;
		item.view = view;
		item.sprite = sprite;
		item.note = note;
		item.receptor = receptor;
		items.push(item);
		return item;
	}

	public function sort() {
		items.sort((a,b) -> a.depth == b.depth ? a.order - b.order : a.depth > b.depth ? -1 : 1);
	}

	public function clear() {
		for (item in items) {
			item.sprite = null;
			item.note = null;
			item.receptor = null;
			item.view = null;
			pool.push(item);
		}
		items.resize(0);
	}
}
