package modchart.pmr.modifiers;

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
	@:optional var beatDuration:Float;
	@:optional var laneOffset:Float;
	@:optional var laneCenterX:Float;
	@:optional var laneCenterY:Float;
	@:optional var reverseTravel:Float;
	@:optional var scrollSign:Float;
	@:optional var scrollOffset:Float;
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
}

interface MotionModifier {
	function apply(sample:MotionSample, value:Float, songTime:Float):Void;
}
