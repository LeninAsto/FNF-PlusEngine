package backend.ui;

import flixel.group.FlxSpriteGroup;

private typedef MenuRow = {
	var button:PsychUIButton;
	var gap:Float;
	var label:String;
	var height:Int;
}

class PsychUIVerticalMenu
{
	var menu:FlxSpriteGroup;
	var rows:Array<MenuRow> = [];
	public var contentHeight(default, null):Float = 0;

	public function new(menu:FlxSpriteGroup)
	{
		this.menu = menu;
		var previousBottom:Float = menu.y;
		for (member in menu.members)
		{
			if (!Std.isOfType(member, PsychUIButton)) continue;
			var button:PsychUIButton = cast member;
			rows.push({button: button, gap: Math.max(0, button.y - previousBottom), label: null, height: Std.int(button.bg.height)});
			previousBottom = button.y + button.bg.height;
		}
	}

	public function refresh():Bool
	{
		var changed = false;
		for (row in rows)
			if (row.label != row.button.text.text) { changed = true; break; }
		if (!changed) return false;

		var nextY:Float = menu.y;
		for (row in rows)
		{
			var button = row.button;
			row.label = button.text.text;
			button.text.updateHitbox();
			var height = Std.int(Math.ceil(Math.max(row.height, button.text.height + 4)));
			nextY += row.gap;
			button.y = nextY;
			button.resize(Std.int(button.bg.width), height);
			nextY += height;
		}
		contentHeight = nextY - menu.y;
		return true;
	}
}
