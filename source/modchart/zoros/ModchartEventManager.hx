package modchart.zoros;
import modchart.zoros.Modifier;

#if LEATHER
import game.Conductor;
#end

class ModchartEventManager
{
    private var renderer:PlayfieldRenderer;
    public function new(renderer:PlayfieldRenderer)
    {
        this.renderer = renderer;
    }
    private var events:Array<ModchartEvent> = [];
    private var dirty:Bool = false;
    public function update(elapsed:Float)
    {
        Modifier.beat = Conductor.getBeat(Conductor.songPosition);
        if (dirty && events.length > 1)
        {
            haxe.ds.ArraySort.sort(events, function(a, b){
                if (a.time < b.time)
                    return -1;
                else if (a.time > b.time)
                    return 1;
                else
                    return 0;
            });
        }
        dirty = false;
		while(events.length > 0) {
			var event:ModchartEvent = events[0];
			if(Conductor.songPosition < event.time) {
				break;
			}
            //Reflect.callMethod(this, event.func, event.args);
            event.func(event.args);
			events.shift();
		}
    }
    public function addEvent(beat:Float, func:Array<String>->Void, args:Array<String>)
    {
        var time = ModchartUtil.getTimeFromBeat(beat);
        events.push(new ModchartEvent(time, func, args));
        dirty = true;
    }
    public function clearEvents()
    {
        events = [];
        dirty = false;
    }
}