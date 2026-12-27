package objects;

import flixel.addons.display.FlxPieDial;
#if android
import mobile.backend.TouchUtil;
#end
#if hxvlc
import hxvlc.flixel.FlxVideoSprite;
#end

class VideoSprite extends FlxSpriteGroup
{
	#if VIDEOS_ALLOWED
	public var finishCallback:Void->Void = null;
	public var onSkip:Void->Void = null;

	final _timeToSkip:Float = 1;

	public var holdingTime:Float = 0;
	public var videoSprite:FlxVideoSprite;
	public var skipSprite:FlxPieDial;
	public var cover:FlxSprite;
	public var canSkip(default, set):Bool = false;

	public var videoName(default, null):String;
	var loaded:Bool = false;

	public var waiting:Bool = false;

	public function new(videoName:String, isWaiting:Bool, canSkip:Bool = false, shouldLoop:Dynamic = false)
	{
		super();

		this.videoName = videoName;
		scrollFactor.set();
		cameras = [FlxG.cameras.list[FlxG.cameras.list.length - 1]];

		waiting = isWaiting;
		if (!waiting)
		{
			cover = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
			cover.scale.set(FlxG.width + 100, FlxG.height + 100);
			cover.screenCenter();
			cover.scrollFactor.set();
			add(cover);
		}

		// initialize sprites
		videoSprite = new FlxVideoSprite();
		videoSprite.antialiasing = ClientPrefs.data.antialiasing;
		add(videoSprite);
		if (canSkip)
			this.canSkip = true;

		// callbacks
		if (!shouldLoop)
			videoSprite.bitmap.onEndReached.add(finishVideo);
		videoSprite.bitmap.onEncounteredError.add(function(error:String)
		{
			trace('Video playback failed "$videoName": $error');
			completeVideo(false);
		});

		videoSprite.bitmap.onVideoFormatSetup.add(function()
		{
			/*
				#if hxvlc
				var wd:Int = videoSprite.bitmap.formatWidth;
				var hg:Int = videoSprite.bitmap.formatHeight;
				trace('Video Resolution: ${wd}x${hg}');
				videoSprite.scale.set(FlxG.width / wd, FlxG.height / hg);
				#end
			 */
			videoSprite.setGraphicSize(FlxG.width);
			videoSprite.updateHitbox();
			videoSprite.screenCenter();
		});

		// start video and adjust resolution to screen size
		loaded = videoSprite.load(videoName, shouldLoop ? ['input-repeat=65545'] : null);
	}

	var alreadyDestroyed:Bool = false;
	var finishing:Bool = false;

	override function destroy()
	{
		if (alreadyDestroyed)
			return;
		alreadyDestroyed = true;

		trace('Video destroyed');
		if (cover != null)
		{
			remove(cover);
			cover.destroy();
		}

		finishCallback = null;
		onSkip = null;

		if (FlxG.state != null)
		{
			if (FlxG.state.members.contains(this))
				FlxG.state.remove(this);

			if (FlxG.state.subState != null && FlxG.state.subState.members.contains(this))
				FlxG.state.subState.remove(this);
		}
		super.destroy();
	}

	function finishVideo()
	{
		completeVideo(false);
	}

	function completeVideo(skipped:Bool):Void
	{
		if (alreadyDestroyed || finishing)
			return;

		finishing = true;
		var callback:Void->Void = skipped ? onSkip : finishCallback;
		finishCallback = null;
		onSkip = null;
		if (callback != null)
			callback();
		destroy();
	}

	override function update(elapsed:Float)
	{
		if (canSkip)
		{
			var holdingSkip:Bool = Controls.instance.pressed('accept');
			#if android
			holdingSkip = holdingSkip || TouchUtil.pressed;
			#end
			if (holdingSkip)
			{
				holdingTime = Math.max(0, Math.min(_timeToSkip, holdingTime + elapsed));
			}
			else if (holdingTime > 0)
			{
				holdingTime = Math.max(0, FlxMath.lerp(holdingTime, -0.1, FlxMath.bound(elapsed * 3, 0, 1)));
			}
			updateSkipAlpha();

			if (holdingTime >= _timeToSkip)
			{
				completeVideo(true);
				trace('Skipped video');
				return;
			}
		}
		super.update(elapsed);
	}

	public function canSkipFromPause():Bool
	{
		return canSkip && !alreadyDestroyed && videoSprite != null && videoSprite.bitmap != null;
	}

	public function skipFromPause():Bool
	{
		if (!skip())
			return false;
		trace('Skipped video from pause menu');
		return true;
	}

	public function skip():Bool
	{
		if (!canSkipFromPause())
			return false;
		completeVideo(true);
		return true;
	}

	function set_canSkip(newValue:Bool)
	{
		canSkip = newValue;
		if (canSkip)
		{
			if (skipSprite == null)
			{
				skipSprite = new FlxPieDial(0, 0, 40, FlxColor.WHITE, 40, true, 24);
				skipSprite.replaceColor(FlxColor.BLACK, FlxColor.TRANSPARENT);
				skipSprite.x = FlxG.width - (skipSprite.width + 80);
				skipSprite.y = FlxG.height - (skipSprite.height + 72);
				skipSprite.amount = 0;
				add(skipSprite);
			}
		}
		else if (skipSprite != null)
		{
			remove(skipSprite);
			skipSprite.destroy();
			skipSprite = null;
		}
		return canSkip;
	}

	function updateSkipAlpha()
	{
		if (skipSprite == null)
			return;

		skipSprite.amount = Math.min(1, Math.max(0, (holdingTime / _timeToSkip) * 1.025));
		skipSprite.alpha = FlxMath.remapToRange(skipSprite.amount, 0.025, 1, 0, 1);
	}

	public function play()
	{
		if (!loaded || videoSprite == null || !videoSprite.play())
		{
			trace('Could not start video "$videoName"');
			completeVideo(false);
		}
	}

	public function resume()
		videoSprite?.resume();

	public function pause()
		videoSprite?.pause();
	#end
}

