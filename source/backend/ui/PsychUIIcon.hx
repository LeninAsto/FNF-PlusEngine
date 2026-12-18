package backend.ui;

class PsychUIIcon extends FlxSprite {
	static inline var FRAME_SIZE:Int = 50;
	static inline var TRANSITION_TIME:Float = 0.14;

	var iconScale:Float;
	var lastAnimation:String;
	var lastFrame:Int = 0;
	var transition:Float = 0;
	var previous:FlxSprite;

	public function new(x:Float, y:Float, asset:String, size:Int) {
		super(x, y);
		loadIcon(asset);
		setGraphicSize(size, size);
		updateHitbox();
		iconScale = scale.x;
		color = options.OptionsMenuTheme.current().accent;
		antialiasing = true;
	}

	public function loadIcon(asset:String):Void {
		loadGraphic(Paths.image('psych-ui/$asset', 'embed', false), true, FRAME_SIZE, FRAME_SIZE);
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		var current = animation.curAnim != null ? animation.curAnim.name : null;
		if (lastAnimation != null && current != lastAnimation) {
			if (previous == null) {
				previous = new FlxSprite().loadGraphic(graphic, true, FRAME_SIZE, FRAME_SIZE);
				previous.setGraphicSize(width, height);
				previous.updateHitbox();
				previous.antialiasing = antialiasing;
			}
			previous.animation.frameIndex = lastFrame;
			transition = TRANSITION_TIME;
		}
		lastAnimation = current;
		lastFrame = animation.frameIndex;
		if (transition > 0) {
			transition = Math.max(0, transition - elapsed);
			var factor = 1 - 0.12 * transition / TRANSITION_TIME;
			scale.set(iconScale * factor, iconScale * factor);
		}
	}

	override function draw() {
		super.draw();
		if (transition <= 0 || previous == null)
			return;
		previous.setPosition(x, y);
		previous.cameras = cameras;
		previous.scrollFactor.copyFrom(scrollFactor);
		previous.scale.copyFrom(scale);
		previous.color = color;
		previous.alpha = alpha * transition / TRANSITION_TIME;
		previous.angle = angle;
		previous.draw();
	}

	override function destroy() {
		if (previous != null)
			previous.destroy();
		super.destroy();
	}
}
