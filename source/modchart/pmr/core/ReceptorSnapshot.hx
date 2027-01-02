package modchart.pmr.core;

class ReceptorSnapshot {
	public var player:Int = 0;
	public var laneOffset:Float = 0;
	public var laneCenterX:Float;
	public var laneCenterY:Float;
	public var scrollSign:Float = 1;
	public var scrollAngle:Float = 0;
	public var reverseTravel:Float = 0;
	public var count:Int = 0;
	public var swapOffset:Float = 0;
	public var flipOffset:Float = 0;
	public var invertOffset:Float = 0;
	public var flippedPairOffset:Float = 0;
	public var pixelsPerMs:Float = 0.45;
	public var line(default,null):String;
	public var lane(default,null):Int;
	public var x(default,null):Float;
	public var y(default,null):Float;
	public var width(default,null):Float;
	public var height(default,null):Float;
	public var alpha(default,null):Float;
	public function new(line:String, lane:Int, x:Float, y:Float, width:Float, height:Float, alpha:Float) {
		capture(line,lane,x,y,width,height,alpha);
	}

	public function capture(line:String, lane:Int, x:Float, y:Float, width:Float, height:Float, alpha:Float) {
		this.line = line;
		this.lane = lane;
		this.x = x;
		this.y = y;
		this.width = width;
		this.height = height;
		this.alpha = alpha;
		laneCenterX = x + width * 0.5;
		laneCenterY = y + height * 0.5;
		laneOffset = swapOffset = flipOffset = invertOffset = flippedPairOffset = 0;
	}
}
