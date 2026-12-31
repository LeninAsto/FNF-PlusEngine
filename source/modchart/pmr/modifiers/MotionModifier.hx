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
	@:optional var player:Int;
	@:optional var field:String;
	@:optional var view:modchart.pmr.views.PlayfieldView;
	@:optional var center:Bool;
	@:optional var strumTime:Float;
	@:optional var sourceTime:Float;
	@:optional var sampleTime:Float;
	@:optional var laneCount:Int;
	@:optional var beat:Float;
	@:optional var swapOffset:Float;
	@:optional var centerOffset:Float;
	@:optional var localX:Float;
	@:optional var localY:Float;
	@:optional var centerX:Float;
	@:optional var centerY:Float;
	@:optional var flipOffset:Float;
	@:optional var invertOffset:Float;
	@:optional var opacity:Float;
}

interface MotionModifier {
	function apply(sample:MotionSample, value:Float, songTime:Float):Void;
}
