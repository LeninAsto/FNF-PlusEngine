package states;

#if ((windows || linux) && MODS_ALLOWED)
import backend.Language;
import backend.MusicBeatState;
import backend.window.SongDesktopRisk;
import flixel.FlxG;
import flixel.FlxState;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.util.FlxColor;
import objects.GlobalLoadingOverlay;

class SongDesktopWarningState extends FlxState
{
	var target:PlayState;
	var findings:Array<String>;
	var list:Array<String>;
	var listText:FlxText;
	var choiceText:FlxText;
	var scroll:Int = 0;
	var accept:Bool = false;
	var leaving:Bool = false;
	static inline var VISIBLE_LINES:Int = 10;

	public function new(target:PlayState, findings:Array<String>)
	{
		super();
		this.target = target;
		this.findings = findings;
	}

	override function create():Void
	{
		super.create();
		GlobalLoadingOverlay.stateReady();
		FlxG.camera.visible = true;
		var bg = new FlxSprite().makeGraphic(1, 1, 0xFF151821);
		bg.scale.set(FlxG.width, FlxG.height);
		bg.updateHitbox();
		add(bg);
		#if linux
		var title = new FlxText(60, 40, FlxG.width - 120, tr('linux_title', 'Desktop and native code warning'), 28);
		#else
		var title = new FlxText(60, 40, FlxG.width - 120, tr('title', 'Windows capabilities warning'), 28);
		#end
		title.setFormat(Language.getFontForText(title.text, 'vcr.ttf'), 28, 0xFFFFD166, CENTER);
		add(title);
		#if DISCORD_ALLOWED
		DiscordClient.changePresence(title.text);
		#end
		#if linux
		var body = new FlxText(90, 100, FlxG.width - 180, tr('linux_body', 'This song references desktop functions or native code. Windows-only functions may be unavailable.\nNative libraries can execute code outside the game. Continue only if you trust this mod.'), 17);
		#else
		var body = new FlxText(90, 100, FlxG.width - 180, tr('body', 'This song may use advanced Windows functions. They can affect your desktop, windows or files.\nNative libraries can execute code outside the game. Continue only if you trust this mod.'), 17);
		#end
		body.setFormat(Language.getFontForText(body.text, 'vcr.ttf'), 17, FlxColor.WHITE, LEFT);
		add(body);
		list = [tr('detected', 'Detected references:')];
		for (finding in findings) list.push('  ' + finding);
		var libraries = SongDesktopRisk.libraries();
		if (libraries.length > 0)
		{
			list.push('');
			list.push(tr('libraries', 'Native libraries present (not necessarily loaded):'));
			for (library in libraries) list.push('  ' + library);
		}
		listText = new FlxText(105, 220, FlxG.width - 210, '', 16);
		listText.setFormat(Language.getFontForText(list.join(''), 'vcr.ttf'), 16, 0xFFDDDDDD, LEFT);
		add(listText);
		choiceText = new FlxText(45, FlxG.height - 115, FlxG.width - 90, '', 20);
		choiceText.setFormat(Language.getFontForText(tr('continue', '') + tr('back', ''), 'vcr.ttf'), 20, FlxColor.WHITE, CENTER);
		add(choiceText);
		var hint = new FlxText(45, FlxG.height - 50, FlxG.width - 90, tr('hint', 'Left/Right: choose   |   Enter: confirm   |   Up/Down: scroll   |   Esc: back'), 14);
		hint.setFormat(Language.getFontForText(hint.text, 'vcr.ttf'), 14, 0xFFAAAAAA, CENTER);
		add(hint);
		refresh();
	}

	static function tr(key:String, fallback:String):String
		return Language.getPhrase('states.song_windows_warning.' + key, fallback);

	function refresh():Void
	{
		listText.text = list.slice(scroll, scroll + VISIBLE_LINES).join('\n');
		choiceText.text = (accept ? '[ ' : '  ') + tr('continue', 'CONTINUE AND ACCEPT') + (accept ? ' ]' : '  ')
			+ '       ' + (!accept ? '[ ' : '  ') + tr('back', 'BACK TO MENU') + (!accept ? ' ]' : '  ');
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		if (leaving) return;
		var controls = backend.Controls.instance;
		if (controls.UI_LEFT_P || controls.UI_RIGHT_P) accept = !accept;
		if (controls.UI_UP_P) scroll = Std.int(Math.max(0, scroll - 1));
		if (controls.UI_DOWN_P) scroll = Std.int(Math.min(Math.max(0, list.length - VISIBLE_LINES), scroll + 1));
		if (controls.BACK)
		{
			leaving = true;
			MusicBeatState.switchState(PlayState.isStoryMode ? new StoryMenuState() : FreeplayStateSelector.create());
		}
		else if (controls.ACCEPT)
		{
			leaving = true;
			if (accept)
			{
				SongDesktopRisk.approve(target);
				MusicBeatState.switchState(target);
			}
			else MusicBeatState.switchState(PlayState.isStoryMode ? new StoryMenuState() : FreeplayStateSelector.create());
		}
		else refresh();
	}
}
#end
