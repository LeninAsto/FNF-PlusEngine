package modchart.pmr.views;

import modchart.pmr.scene.SceneNode;

class LaneView extends SceneNode {
	public final line:String;
	public final lane:Int;
	public function new(line:String, lane:Int) {
		super(line + ':' + lane);
		this.line = line;
		this.lane = lane;
	}
}
