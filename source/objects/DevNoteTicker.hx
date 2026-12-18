package objects;

import flixel.group.FlxSpriteGroup;
import flixel.text.FlxText;
import StringTools;

class DevNoteTicker extends FlxSpriteGroup
{
	static inline var URL:String = 'https://raw.githubusercontent.com/LeninAsto/LeninAsto.github.io/main/devnote.txt';
	static inline var SPEED:Float = 110;
	static inline var NOTE_DURATION:Float = 8.0;
	static inline var FADE_DURATION:Float = 0.5;

	var noteTimer:Float = 0;
	var background:FlxSprite;
	var label:FlxText;
	var notes:Array<String> = [];
	var noteIndex:Int = 0;
	var elapsedTime:Float = 0;
	var started:Bool = false;
	var fading:Bool = false;
	#if (target.threaded && sys)
	var results:sys.thread.Deque<String> = new sys.thread.Deque();
	#else
	var result:String;
	#end

	public function new()
	{
		super();
		scrollFactor.set();
		background = new FlxSprite(0, 0).makeGraphic(FlxG.width, 38, FlxColor.BLACK);
		background.scrollFactor.set();
		background.alpha = 0;
		add(background);
		label = new FlxText(FlxG.width, 5, 0, '', 20);
		label.setFormat(Paths.font('vcr.ttf'), 20, FlxColor.WHITE);
		label.scrollFactor.set();
		label.visible = false;
		add(label);

		#if (target.threaded && sys)
		var queue = results;
		backend.ThreadUtil.execAsync(function() {
			try {
				var request = new haxe.Http(URL);
				request.cnxTimeout = 8;
				request.onData = function(data) queue.add(data);
				request.request(false);
			} catch (_:Dynamic) {}
		});
		#else
		try {
			var request = new haxe.Http(URL);
			request.onData = function(data) result = data;
			request.request(false);
		} catch (_:Dynamic) {}
		#end
	}

	override function update(elapsed:Float):Void
	{
		super.update(elapsed);
		elapsedTime += elapsed;
		#if (target.threaded && sys)
		var data = results.pop(false);
		#else
		var data = result;
		result = null;
		#end
		if (data != null)
			for (line in data.split('\n')) {
				var note = StringTools.trim(line);
				if (note.length > 0) notes.push(note);
			}
		if (!started && elapsedTime >= 2 && notes.length > 0)
		{
			started = true;
			FlxTween.tween(background, { alpha: 0.8 }, 0.5, { ease: FlxEase.circOut });
			showNext();
		}
		if (started && !fading)
		{
		    label.x -= SPEED * elapsed;
		    noteTimer += elapsed;
		
		    if (noteTimer >= NOTE_DURATION)
		    {
		        fading = true;
			
		        FlxTween.tween(label, {alpha: 0}, FADE_DURATION, {
		            ease: FlxEase.sineInOut,
		            onComplete: function(_) {
		                if (noteIndex < notes.length)
		                {
		                    showNext();
		                }
		                else
		                {
		                    FlxTween.tween(background, {alpha: 0}, FADE_DURATION, {
		                        ease: FlxEase.sineInOut,
		                        onComplete: function(_) {
		                            visible = false;
		                            active = false;
		                        }
		                    });
		                }
		            }
		        });
		    }
		}
		else if (fading && label.alpha > 0)
		{
		    label.x -= SPEED * elapsed;
		}
	}

	function showNext():Void
	{
	    label.text = notes[noteIndex++];
	    label.x = FlxG.width;
	    label.alpha = 0;
	    label.visible = true;
	
	    noteTimer = 0;
	    fading = false;
	
	    FlxTween.tween(label, {alpha: 1}, FADE_DURATION, {
	        ease: FlxEase.sineInOut
	    });
	}
}
