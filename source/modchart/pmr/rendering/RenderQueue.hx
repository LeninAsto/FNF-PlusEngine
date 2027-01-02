package modchart.pmr.rendering;

import modchart.pmr.views.PlayfieldView;
import modchart.pmr.core.NoteSnapshot;
import modchart.pmr.core.ReceptorSnapshot;

class RenderItem extends modchart.pmr.modifiers.MotionModifier.MotionVisual {
	public var view:PlayfieldView;
	public var sprite:FlxSprite;
	public var note:NoteSnapshot;
	public var receptor:ReceptorSnapshot;
	public var attachment:Bool;
	public var hold:RenderItem;
	public var depth:Float;
	public var baseX:Float;
	public var baseY:Float;
	public var baseZ:Float;
	public var holdRotation:modchart.pmr.math.MotionQuaternion;
	public var holdPivot:modchart.pmr.math.MotionVector3;
	public var rotateHold:Bool = false;
	public var holdLength:Float = 0;
	public var parent:FlxSprite;
	public var strum:FlxSprite;
	public var layer:Int;
	public var order:Int;
	public var opacity:Float;
	public var glow:Float;
	public function new() super();
}

class RenderQueue {
	public final items:Array<RenderItem> = [];
	final pool:Array<RenderItem> = [];
	final sprites:Map<PlayfieldView,Map<FlxSprite,RenderItem>> = [];
	final groupPool:Array<Map<FlxSprite,RenderItem>> = [];
	public function new() {}

	public function push(view:PlayfieldView, sprite:FlxSprite, receptor:ReceptorSnapshot, note:NoteSnapshot, attachment:Bool = false):RenderItem {
		var item = pool.length > 0 ? pool.pop() : new RenderItem();
		item.order = items.length;
		item.resetVisuals();
		item.rotateHold = false;
		item.holdLength = 0;
		item.view = view;
		item.sprite = sprite;
		item.note = note;
		item.receptor = receptor;
		item.attachment = attachment;
		item.layer = attachment ? 3 : note == null ? 0 : note.sustain ? 1 : 2;
		items.push(item);
		return item;
	}

	public function sort() {
		for (item in items) {
			if (item.layer != 0 && item.layer != 2) continue;
			var group = sprites.get(item.view);
			if (group == null) {
				group = groupPool.length > 0 ? groupPool.pop() : [];
				sprites.set(item.view, group);
			}
			group.set(item.sprite, item);
		}
		for (item in items) {
			if (item.layer != 1 || item.opacity <= 0) continue;
			var group = sprites.get(item.view);
			if (group == null) continue;
			var receptor = group.get(item.strum);
			if (receptor != null && receptor.depth < item.depth) receptor.depth = item.depth;
			var head = item.parent == null ? null : group.get(item.parent);
			if (head != null && head.depth > item.depth) head.depth = item.depth;
		}
		items.sort((a,b) -> {
			if (a.depth != b.depth) return a.depth > b.depth ? -1 : 1;
			if (a.layer != b.layer) return a.layer - b.layer;
			return a.order - b.order;
		});
	}

	public function clear() {
		for (group in sprites) {
			group.clear();
			groupPool.push(group);
		}
		sprites.clear();
		for (item in items) {
			item.sprite = null;
			item.note = null;
			item.receptor = null;
			item.hold = null;
			item.parent = null;
			item.strum = null;
			item.view = null;
			pool.push(item);
		}
		items.resize(0);
	}
}
