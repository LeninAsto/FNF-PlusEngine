package modchart.pmr.core;

class FrameContext {
	public var songTime(default,null):Float = 0;
	public var beat(default,null):Float = 0;
	public var motionTime(default,null):Float = 0;
	public var frame(default,null):Int = 0;
	public function new() {}

	public function sample(time:Float, beat:Float, motion:Float) {
		songTime = time;
		this.beat = beat;
		motionTime = motion;
		frame++;
	}
}
