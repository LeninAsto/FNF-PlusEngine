package modchart.pmr.modifiers;

class MotionVisual {
	public var angleX:Float;
	public var angleY:Float;
	public var angleZ:Float;
	public var scaleX:Float;
	public var scaleY:Float;
	public var planeXX:Float;
	public var planeXY:Float;
	public var planeXZ:Float;
	public var planeYX:Float;
	public var planeYY:Float;
	public var planeYZ:Float;
	public var fieldAngleX:Float;
	public var fieldAngleY:Float;
	public var fieldAngleZ:Float;
	public var holdWidth:Float;
	public var holdDirection:Int;
	public var holdAngle:Float;
	public function new() resetVisuals();

	public function resetVisuals() {
		angleX = angleY = angleZ = holdAngle = 0;
		fieldAngleX = fieldAngleY = fieldAngleZ = 0;
		holdWidth = 0;
		holdDirection = 0;
		scaleX = scaleY = planeXX = planeYY = 1;
		planeXY = planeXZ = planeYX = planeYZ = 0;
	}
}

typedef MotionSample = {
	var x:Float;
	var y:Float;
	var z:Float;
	var lane:Int;
	var distance:Float;
	var receptor:Bool;
	var sustain:Bool;
	var line:String;
	@:optional var sustainEnd:Bool;
	@:optional var mine:Bool;
	@:optional var player:Int;
	@:optional var field:String;
	@:optional var view:modchart.pmr.views.PlayfieldView;
	@:optional var center:Bool;
	@:optional var strumTime:Float;
	@:optional var sourceTime:Float;
	@:optional var sampleTime:Float;
	@:optional var songTime:Float;
	@:optional var noteOffset:Float;
	@:optional var beatDuration:Float;
	@:optional var laneOffset:Float;
	@:optional var laneCenterX:Float;
	@:optional var laneCenterY:Float;
	@:optional var reverseTravel:Float;
	@:optional var scrollSign:Float;
	@:optional var scrollAngle:Float;
	@:optional var scrollOffset:Float;
	@:optional var effectDistance:Float;
	@:optional var timeDistance:Float;
	@:optional var rawDistance:Float;
	@:optional var pixelsPerMs:Float;
	@:optional var depthFactor:Float;
	@:optional var pathProbe:Bool;
	@:optional var visual:MotionVisual;
	@:optional var reverseAmount:Float;
	@:optional var scrollPitch:Float;
	@:optional var scrollYaw:Float;
	@:optional var scrollRoll:Float;
	@:optional var scrollBaseY:Float;
	@:optional var flippedPairOffset:Float;
	@:optional var travelX:Float;
	@:optional var travelY:Float;
	@:optional var travelZ:Float;
	@:optional var receptorX:Float;
	@:optional var receptorY:Float;
	@:optional var arrowSize:Float;
	@:optional var laneCount:Int;
	@:optional var beat:Float;
	@:optional var swapOffset:Float;
	@:optional var centerOffset:Float;
	@:optional var localX:Float;
	@:optional var localY:Float;
	@:optional var localZ:Float;
	@:optional var centerX:Float;
	@:optional var centerY:Float;
	@:optional var flipOffset:Float;
	@:optional var invertOffset:Float;
	@:optional var opacity:Float;
	@:optional var glow:Float;
}

interface MotionModifier {
	function apply(sample:MotionSample, value:Float, songTime:Float):Void;
}
