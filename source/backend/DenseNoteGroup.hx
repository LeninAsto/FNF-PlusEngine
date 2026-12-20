package backend;

import flixel.group.FlxGroup.FlxTypedGroup;
import haxe.ds.ObjectMap;
import objects.Note;

@:access(flixel.group.FlxGroup.FlxTypedGroup)
class DenseNoteGroup extends FlxTypedGroup<Note>
{
	var indices:ObjectMap<Note, Int> = new ObjectMap();
	var freeSlots:Array<Int> = [];

	public function indexOf(note:Note):Int
	{
		if (note == null || members == null) return -1;
		var index = indices.get(note);
		if (index != null && index >= 0 && index < length && members[index] == note) return index;
		return members.indexOf(note);
	}

	override public function add(note:Note):Note
	{
		if (note == null || (indices.exists(note) && indexOf(note) >= 0)) return note;
		var index = -1;
		while (freeSlots.length > 0)
		{
			var candidate = takeFreeSlot();
			if (candidate < length && members[candidate] == null) { index = candidate; break; }
		}
		if (index < 0)
		{
			if (maxSize > 0 && length >= maxSize) return note;
			index = length;
			members.push(note);
			length++;
		}
		else members[index] = note;
		indices.set(note, index);
		onMemberAdd(note);
		return note;
	}

	override public function remove(note:Note, splice:Bool = false):Note
	{
		var index = indexOf(note);
		if (index < 0) return null;
		indices.remove(note);
		if (splice)
		{
			members.splice(index, 1);
			length--;
			rebuild();
		}
		else
		{
			members[index] = null;
			addFreeSlot(index);
		}
		onMemberRemove(note);
		return note;
	}

	override public function insert(position:Int, note:Note):Note
	{
		var result = super.insert(position, note);
		rebuild();
		return result;
	}

	override public function replace(oldObject:Note, newObject:Note):Note
	{
		var result = super.replace(oldObject, newObject);
		rebuild();
		return result;
	}

	override public function clear():Void
	{
		super.clear();
		indices.clear();
		freeSlots.resize(0);
	}

	override public function destroy():Void
	{
		indices.clear();
		freeSlots.resize(0);
		super.destroy();
	}

	function rebuild():Void
	{
		indices.clear();
		freeSlots.resize(0);
		for (i in 0...length)
			if (members[i] == null) freeSlots.push(i); else indices.set(members[i], i);
	}

	public inline function refreshIndices():Void
		rebuild();

	function addFreeSlot(index:Int):Void
	{
		var pos = freeSlots.length;
		freeSlots.push(index);
		while (pos > 0)
		{
			var parent = (pos - 1) >> 1;
			if (freeSlots[parent] <= index) break;
			freeSlots[pos] = freeSlots[parent];
			pos = parent;
		}
		freeSlots[pos] = index;
	}

	function takeFreeSlot():Int
	{
		var result = freeSlots[0];
		var last = freeSlots.pop();
		if (freeSlots.length > 0)
		{
			var pos = 0;
			while (true)
			{
				var child = pos * 2 + 1;
				if (child >= freeSlots.length) break;
				if (child + 1 < freeSlots.length && freeSlots[child + 1] < freeSlots[child]) child++;
				if (freeSlots[child] >= last) break;
				freeSlots[pos] = freeSlots[child];
				pos = child;
			}
			freeSlots[pos] = last;
		}
		return result;
	}
}
