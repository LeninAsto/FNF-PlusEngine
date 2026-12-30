package modchart.pmr.core;

class ReceptorSnapshot {
	public var player:Int = 0;
	public var count:Int = 0;
	public var swapOffset:Float = 0;
	public var flipOffset:Float = 0;
	public var invertOffset:Float = 0;
	public final line:String;
	public final lane:Int;
	public final x:Float;
	public final y:Float;
	public final width:Float;
	public final height:Float;
	public final alpha:Float;
	public function new(line:String, lane:Int, x:Float, y:Float, width:Float, height:Float, alpha:Float) {
		this.line = line;
		this.lane = lane;
		this.x = x;
		this.y = y;
		this.width = width;
		this.height = height;
		this.alpha = alpha;
	}
}
