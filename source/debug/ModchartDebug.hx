package debug;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextBorderStyle;
import states.PlayState;

class ModchartDebug {
	public static var enabled:Bool = false;
	static var overlay:FlxText;
	static var background:FlxSprite;
	static var game:PlayState;
	static var fpsSum:Float = 0;
	static var fpsCount:Int = 0;
	static var avgFps:Float = 0;

	public static function toggle(target:PlayState):Void {
		game = target;
		enabled = !enabled;
		if (enabled) ensure();
		if (overlay != null) overlay.visible = enabled;
		if (background != null) background.visible = enabled;
	}

	static function ensure():Void {
		if (game == null || overlay != null) return;
		overlay = new FlxText(12, 12, 220, '', 12);
		overlay.setFormat(Paths.font('vcr.ttf'), 12, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		overlay.scrollFactor.set();
		overlay.fieldWidth = 220;
		overlay.autoSize = false;
		overlay.cameras = [game.camOther];
		background = new FlxSprite(12, 12).makeGraphic(220, 150, 0xAA000000);
		background.scrollFactor.set();
		background.cameras = [game.camOther];
		var right = game.camOther.width - 220 - 12;
		overlay.x = right;
		background.x = right;
		game.add(background);
		game.add(overlay);
	}

	public static function update(target:PlayState):Void {
		if (!enabled || overlay == null) return;
		game = target;
		var session = target.motionSession;
		var elapsed = Math.max(0.001, FlxG.elapsed);
		var fps = 1 / elapsed;
		fpsSum += fps;
		fpsCount++;
		avgFps = fpsSum / fpsCount;
		var video = psychlua.VideoFunctions.debugVideoStats();
		var dpf = modchart.pmr.MotionDebug.drawCalls + video.drawCalls;
		var dps = dpf * fps;
		var vpf = modchart.pmr.MotionDebug.triangles * 3 + video.vertices;
		var memory = openfl.system.System.totalMemory / 1048576;
		var line = '${Std.int(fps)} FPS\n';
		line += '${Std.int(avgFps)} av FPS\n';
		line += '$vpf VPF\n';
		line += '$dpf DPF\n';
		line += '${Std.int(dps)} DPS\n';
		line += '${Std.int(memory)} MB\n';
		line += 'OpenGL\n';
		overlay.text = line;
	}

	static inline function fmt(value:Float):String {
		return Std.string(Math.round(value * 100) / 100);
	}
}
