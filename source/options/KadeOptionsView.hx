package options;

import flixel.FlxBasic;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;

class KadeOptionsView extends FlxTypedGroup<FlxBasic>
{
	var rows:Array<FlxText> = [];
	var description:FlxText;
	var lastSignature:String = '';
	var firstVisible:Int = 0;

	public function new(title:String)
	{
		super();
		var panel = new FlxSprite(50, 40).makeGraphic(1180, 640, FlxColor.BLACK);
		panel.alpha = 0.75;
		add(panel);
		var header = new FlxSprite(50, 40).makeGraphic(1180, 64, FlxColor.WHITE);
		header.alpha = 0.2;
		add(header);
		var titleText = new FlxText(72, 55, 1100, title, 30);
		titleText.setFormat(Paths.font('vcr.ttf'), 30, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		titleText.borderSize = 2;
		add(titleText);
		for (i in 0...9)
		{
			var row = new FlxText(72, 115 + i * 53, 1100, '', 27);
			row.setFormat(Paths.font('vcr.ttf'), 27, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			row.borderSize = 2;
			add(row);
			rows.push(row);
		}
		var descBack = new FlxSprite(50, 615).makeGraphic(1180, 65, FlxColor.BLACK);
		descBack.alpha = 0.5;
		add(descBack);
		description = new FlxText(62, 623, 1156, '', 18);
		description.setFormat(Paths.font('vcr.ttf'), 18, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		description.borderSize = 2;
		add(description);
	}

	public function refresh(options:Array<Option>, selected:Int):Void
	{
		if (options == null || options.length == 0) return;
		var first = Std.int(Math.max(0, Math.min(selected - 4, options.length - rows.length)));
		firstVisible = first;
		var signature = '$selected:$first';
		for (i in first...Std.int(Math.min(options.length, first + rows.length)))
		{
			var option = options[i];
			signature += '|${option.name}:${option.text}:${Std.string(option.getValue())}:${option.isSelectable()}';
		}
		if (lastSignature == signature) return;
		lastSignature = signature;
		for (i in 0...rows.length)
		{
			var index = first + i;
			var row = rows[i];
			row.visible = index < options.length;
			if (!row.visible) continue;
			var option = options[index];
			var value = switch (option.type)
			{
				case BOOL: option.getValue() == true ? 'ON' : 'OFF';
				case ACTION: '';
				case KEYBIND: Std.string(option.getValue());
				default: option.text;
			};
			row.text = (index == selected ? '> ' : '') + option.name + (value != null && value.length > 0 ? ': ' + value : '');
			row.alpha = !option.isSelectable() ? 0.25 : (index == selected ? 1 : 0.5);
		}
		description.text = options[selected].description;
	}

	#if mobile
	public function touchedRow(touch:flixel.input.touch.FlxTouch):Int
	{
		for (i in 0...rows.length)
			if (rows[i].visible && touch.overlaps(rows[i])) return firstVisible + i;
		return -1;
	}
	#end
}
