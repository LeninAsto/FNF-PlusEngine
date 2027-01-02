package psychlua;

#if VIDEOS_ALLOWED
import hxvlc.flixel.FlxVideoSprite;
#end

class VideoFunctions
{
	public static function debugVideoStats():{drawCalls:Int, vertices:Int} {
		#if (LUA_ALLOWED && VIDEOS_ALLOWED)
		var drawCalls = 0;
		var vertices = 0;
		for (video in activeVideos) {
			if (video == null || !video.exists || !video.alive || !video.visible || video.bitmap == null) continue;
			drawCalls++;
			vertices += 6;
		}
		return {drawCalls: drawCalls, vertices: vertices};
		#else
		return {drawCalls: 0, vertices: 0};
		#end
	}

	#if LUA_ALLOWED
	private static var activeVideos:Map<String, FlxVideoSprite> = new Map();
	private static var videoVolumes:Map<String, Float> = new Map();
	private static var videoFronts:Map<String, Bool> = new Map();
	private static var pausedByGameplay:Map<String, Bool> = new Map();

	public static function implement(funk:FunkinLua)
	{
		var lua = funk.lua;

		#if VIDEOS_ALLOWED
		Lua_helper.add_callback(lua, "precacheLuaVideoSprite",
			function(tag:String, path:String, ?x:Float = 0, ?y:Float = 0, ?cameraOrVolume:Dynamic = "camHUD", ?volumeOrFront:Dynamic = 1.0, ?front:Bool = false)
			{
				if (tag == null || tag.trim() == '')
				{
					FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.precacheluavideosprite_tag_cannot_be_empty', "precacheLuaVideoSprite: tag cannot be empty!"), false, false, FlxColor.RED);
					return;
				}

				if (path == null || path.trim() == '')
				{
					FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.precacheluavideosprite_path_cannot_be_empty', "precacheLuaVideoSprite: path cannot be empty!"), false, false, FlxColor.RED);
					return;
				}

				var options = parseLuaVideoArgs(cameraOrVolume, volumeOrFront, front);
				LuaUtils.destroyObject(tag);
				createLuaVideo(tag, path, x, y, options.camera, options.volume, options.front, funk, false);
			});

		Lua_helper.add_callback(lua, "playLuaVideoSprite",
			function(tag:String, ?path:String = null, ?x:Float = 0, ?y:Float = 0, ?cameraOrVolume:Dynamic = "camHUD", ?volumeOrFront:Dynamic = 1.0, ?front:Bool = false)
			{
				if (tag == null || tag.trim() == '')
				{
					FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.playluavideosprite_tag_cannot_be_empty', "playLuaVideoSprite: tag cannot be empty!"), false, false, FlxColor.RED);
					return;
				}

				var variables = MusicBeatState.getVariables();
				var existingVideo = variables.get(tag);
				var options = parseLuaVideoArgs(cameraOrVolume, volumeOrFront, front);

				if (existingVideo != null && Std.isOfType(existingVideo, FlxVideoSprite))
				{
					var videoSprite:FlxVideoSprite = cast existingVideo;
					var playFront:Bool = videoFronts.exists(tag) ? videoFronts.get(tag) : options.front;
					if (path != null && path.trim() != '')
					{
						videoVolumes.set(tag, options.volume);
						videoFronts.set(tag, options.front);
						videoSprite.x = x;
						videoSprite.y = y;
						applyLuaVideoCamera(videoSprite, options.camera);
						playFront = options.front;
					}
					playStoredLuaVideo(tag, videoSprite, playFront);
					return;
				}

				if (path == null || path.trim() == '')
				{
					FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.playluavideosprite_path_cannot_be_empty', "playLuaVideoSprite: path cannot be empty!"), false, false, FlxColor.RED);
					return;
				}

				if (existingVideo != null)
				{
					LuaUtils.destroyObject(tag);
				}

				createLuaVideo(tag, path, x, y, options.camera, options.volume, options.front, funk, true);
			});

		Lua_helper.add_callback(lua, "pauseLuaVideoSprite", function(tag:String)
		{
			var video = getLuaVideo(tag);
			if (video != null)
			{
				video.pause();
			}
		});

		Lua_helper.add_callback(lua, "resumeLuaVideoSprite", function(tag:String)
		{
			var video = getLuaVideo(tag);
			if (video != null)
			{
				video.resume();
			}
		});

		Lua_helper.add_callback(lua, "removeLuaVideoSprite", function(tag:String)
		{
			destroyLuaVideoSprite(tag);
		});

		Lua_helper.add_callback(lua, "forceRemoveLuaVideoSprite", function(tag:String)
		{
			destroyLuaVideoSprite(tag);
		});

		Lua_helper.add_callback(lua, "luaVideoSpriteExists", function(tag:String):Bool
		{
			return getLuaVideo(tag) != null;
		});

		Lua_helper.add_callback(lua, "isLuaVideoSpritePlaying", function(tag:String):Bool
		{
			var video = getLuaVideo(tag);
			if (video != null)
			{
				return video.bitmap.isPlaying;
			}
			return false;
		});

		Lua_helper.add_callback(lua, "setLuaVideoSpriteVolume", function(tag:String, volume:Float)
		{
			setLuaVideoVolume(tag, volume);
		});

		Lua_helper.add_callback(lua, "getLuaVideoSpriteVolume", function(tag:String):Float
		{
			return getLuaVideoVolume(tag);
		});

		Lua_helper.add_callback(lua, "getLuaVideoSpriteDuration", function(tag:String):Float
		{
			var video = getLuaVideo(tag);
			if (video != null)
			{
				return haxe.Int64.toInt(video.bitmap.duration) / 1000.0;
			}
			return 0;
		});

		Lua_helper.add_callback(lua, "getLuaVideoSpriteTime", function(tag:String):Float
		{
			var video = getLuaVideo(tag);
			if (video != null)
			{
				return haxe.Int64.toInt(video.bitmap.time) / 1000.0;
			}
			return 0;
		});
		#else
		Lua_helper.add_callback(lua, "playLuaVideoSprite",
			function(tag:String, path:String, ?x:Float = 0, ?y:Float = 0, ?volume:Float = 1.0, ?front:Bool = false)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.playluavideosprite_video_support_is_not_enabled', "playLuaVideoSprite: Video support is not enabled!"), false, false, FlxColor.RED);
			});
		#end
	}

	#if VIDEOS_ALLOWED
	public static inline function isLuaVideoSprite(object:Dynamic):Bool
	{
		return object != null && Std.isOfType(object, FlxVideoSprite);
	}

	/** Internal bridge for makeLuaSprite(tag, path, x, y, 'video'). */
	public static function createLuaVideoSprite(tag:String, path:String, x:Float, y:Float, funk:FunkinLua):Bool
	{
		if (tag == null || tag.trim() == '' || path == null || path.trim() == '')
			return false;

		LuaUtils.destroyObject(tag);
		createLuaVideo(tag, path, x, y, "camGame", 1.0, false, funk, false);
		return isLuaVideoSprite(MusicBeatState.getVariables().get(tag));
	}

	/** Used by the generic sprite Lua helpers so videos share their lifecycle. */
	public static function addLuaVideoSprite(tag:String, ?inFront:Bool = false):Bool
	{
		var object = MusicBeatState.getVariables().get(tag);
		if (!isLuaVideoSprite(object))
			return false;

		playStoredLuaVideo(tag, cast object, inFront);
		return true;
	}

	/** Removes metadata and the VLC object too; safe replacement for direct destroy(). */
	public static function destroyLuaVideoSprite(tag:String):Bool
	{
		if (!isLuaVideoSprite(MusicBeatState.getVariables().get(tag)))
			return false;

		removeLuaVideo(tag);
		return true;
	}

	private static function parseLuaVideoArgs(cameraOrVolume:Dynamic, volumeOrFront:Dynamic, front:Bool):Dynamic
	{
		var camera:String = "camHUD";
		var volume:Float = 1.0;

		if (Std.isOfType(cameraOrVolume, String))
		{
			var cameraName = Std.string(cameraOrVolume).trim();
			if (cameraName != '')
				camera = cameraName;

			if (Std.isOfType(volumeOrFront, Bool))
				front = cast volumeOrFront;
			else if (volumeOrFront != null)
			{
				volume = Std.parseFloat(Std.string(volumeOrFront));
				if (Math.isNaN(volume))
					volume = 1.0;
			}
		}
		else if (Std.isOfType(cameraOrVolume, Bool))
		{
			front = cast cameraOrVolume;
		}
		else if (cameraOrVolume != null)
		{
			volume = Std.parseFloat(Std.string(cameraOrVolume));
			if (Math.isNaN(volume))
				volume = 1.0;

			if (Std.isOfType(volumeOrFront, Bool))
				front = cast volumeOrFront;
		}

		return {camera: camera, volume: clampVideoVolume(volume), front: front};
	}

	private static function createLuaVideo(tag:String, path:String, x:Float, y:Float, camera:String, volume:Float, front:Bool, funk:FunkinLua, autoPlay:Bool):Void
	{
		videoVolumes.set(tag, volume);
		videoFronts.set(tag, front);

		var videoSprite:FlxVideoSprite = new FlxVideoSprite();
		videoSprite.active = false;
		videoSprite.visible = autoPlay;
		videoSprite.antialiasing = ClientPrefs.data.antialiasing;
		applyLuaVideoCamera(videoSprite, camera);
		videoSprite.x = x;
		videoSprite.y = y;

		videoSprite.bitmap.onVideoFormatSetup.add(function()
		{
			videoSprite.updateHitbox();
			videoSprite.x = x;
			videoSprite.y = y;
			applySongRate(videoSprite);
			applyStoredLuaVideoVolume(tag, videoSprite);
			trace('Video "$tag" loaded successfully');
		});

		videoSprite.bitmap.onPlaying.add(function()
		{
			applySongRate(videoSprite);
			pulseLuaVideoVolume(tag, videoSprite);
		});

		videoSprite.bitmap.onEndReached.add(function()
		{
			funk.call('onVideoFinished', [tag]);
			removeLuaVideo(tag);
		});

		var videoOptions:Array<String> = [
			':drop-late-frames',
			':skip-frames',
			':avcodec-fast',
			':avcodec-skiploopfilter=4'
		];
		if (volume <= 0)
		{
			videoOptions.push(':no-audio');
		}

		if (!videoSprite.load(backend.Paths.video(path), videoOptions))
		{
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.luavideo_could_not_load_video_value', "LuaVideo: could not load video \"{1}\"", [path]), false, false, FlxColor.RED);
			videoSprite.destroy();
			videoVolumes.remove(tag);
			videoFronts.remove(tag);
			return;
		}
		applyStoredLuaVideoVolume(tag, videoSprite);
		applySongRate(videoSprite);

		var variables = MusicBeatState.getVariables();
		variables.set(tag, videoSprite);
		activeVideos.set(tag, videoSprite);

		if (autoPlay)
		{
			playStoredLuaVideo(tag, videoSprite, front);
		}
	}

	private static function playStoredLuaVideo(tag:String, videoSprite:FlxVideoSprite, front:Bool):Void
	{
		if (videoSprite == null || videoSprite.bitmap == null)
			return;

		videoSprite.visible = true;
		addLuaVideoToState(videoSprite, front);
		applyStoredLuaVideoVolume(tag, videoSprite);

		new flixel.util.FlxTimer().start(0.001, function(tmr:flixel.util.FlxTimer)
		{
			if (videoSprite != null && videoSprite.bitmap != null)
			{
				videoSprite.play();
				applySongRate(videoSprite);
				pulseLuaVideoVolume(tag, videoSprite);
			}
		});
	}

	public static function setPlaybackRate(rate:Float):Void
	{
		#if VIDEOS_ALLOWED
		if (Math.isNaN(rate) || rate <= 0)
			rate = 1;
		for (video in activeVideos)
			if (video != null && video.bitmap != null)
				video.bitmap.rate = rate;
		#end
	}

	private static function applySongRate(video:FlxVideoSprite):Void
	{
		if (video == null || video.bitmap == null)
			return;
		var rate:Float = PlayState.instance != null ? PlayState.instance.playbackRate : 1;
		video.bitmap.rate = rate > 0 && !Math.isNaN(rate) ? rate : 1;
	}

	private static function addLuaVideoToState(videoSprite:FlxVideoSprite, front:Bool):Void
	{
		final instance = psychlua.backend.LuaUtils.getTargetInstance();
		if (instance == null || instance.members == null)
			return;
		if (instance.members.contains(videoSprite))
			return;

		if (front)
		{
			instance.add(videoSprite);
		}
		else
		{
			if (PlayState.instance == null || !PlayState.instance.isDead)
				instance.insert(instance.members.indexOf(psychlua.backend.LuaUtils.getLowestCharacterGroup()), videoSprite);
			else
				substates.GameOverSubstate.instance.insert(substates.GameOverSubstate.instance.members.indexOf(substates.GameOverSubstate.instance.boyfriend), videoSprite);
		}
	}

	private static function applyLuaVideoCamera(videoSprite:FlxVideoSprite, camera:String):Void
	{
		if (videoSprite == null)
			return;

		videoSprite.cameras = [psychlua.backend.LuaUtils.cameraFromString(camera)];
	}

	private static function getLuaVideo(tag:String):FlxVideoSprite
	{
		var variables = MusicBeatState.getVariables();
		var sprite = variables.get(tag);
		if (sprite != null && Std.isOfType(sprite, FlxVideoSprite))
		{
			return cast sprite;
		}

		if (sprite == null)
		{
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.getluavideo_video_value_does_not_exist', "getLuaVideo: Video \"{1}\" does not exist!", [tag]), false, false, FlxColor.RED);
		}
		else
		{
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.getluavideo_value_is_not_a_video', "getLuaVideo: \"{1}\" is not a video!", [tag]), false, false, FlxColor.RED);
		}

		return null;
	}

	private static function removeLuaVideo(tag:String):Void
	{
		var variables = MusicBeatState.getVariables();
		var video = variables.get(tag);

		if (video == null || !Std.isOfType(video, FlxVideoSprite))
		{
			activeVideos.remove(tag);
			videoVolumes.remove(tag);
			videoFronts.remove(tag);
			pausedByGameplay.remove(tag);
			return;
		}

		var videoSprite:FlxVideoSprite = cast video;

		variables.remove(tag);
		activeVideos.remove(tag);
		videoVolumes.remove(tag);
		videoFronts.remove(tag);
		pausedByGameplay.remove(tag);

		if (videoSprite.bitmap != null)
		{
			videoSprite.bitmap.onEndReached.removeAll();
			videoSprite.bitmap.onVideoFormatSetup.removeAll();
			videoSprite.bitmap.onPlaying.removeAll();
		}

		var instance = psychlua.backend.LuaUtils.getTargetInstance();
		if (instance != null && instance.members != null)
		{
			if (instance.members.contains(videoSprite))
			{
				instance.remove(videoSprite);
			}
		}

		videoSprite.destroy();

		trace('Video "$tag" destroyed');
	}

	private static function setLuaVideoVolume(tag:String, volume:Float):Void
	{
		var video = getLuaVideo(tag);
		if (video != null)
		{
			volume = clampVideoVolume(volume);
			videoVolumes.set(tag, volume);
			pulseLuaVideoVolume(tag, video);
			if (volume <= 0)
			{
				if (video.bitmap != null && video.bitmap.isPlaying)
				{
					video.pause();
					video.resume();
					pulseLuaVideoVolume(tag, video);
				}
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_videofunctions.setluavideovolume_muted', "setLuaVideoVolume: \"{1}\" muted. For safest silence, use playLuaVideoSprite(\"{2}\", \"videoName\", x, y, 0) so VLC loads without audio.", [tag, tag]),
					false, false, FlxColor.YELLOW);
			}
		}
	}

	private static function getLuaVideoVolume(tag:String):Float
	{
		var video = getLuaVideo(tag);
		if (video != null)
		{
			if (videoVolumes.exists(tag))
				return videoVolumes.get(tag);
			if (video.bitmap != null)
				return clampVideoVolume(video.bitmap.volumeAdjust);
		}
		return 0;
	}

	private static function applyStoredLuaVideoVolume(tag:String, video:FlxVideoSprite):Void
	{
		applyLuaVideoVolume(video, videoVolumes.exists(tag) ? videoVolumes.get(tag) : 1);
	}

	private static function pulseLuaVideoVolume(tag:String, video:FlxVideoSprite):Void
	{
		applyStoredLuaVideoVolume(tag, video);

		new flixel.util.FlxTimer().start(0.05, function(tmr:flixel.util.FlxTimer)
		{
			if (video == null || video.bitmap == null || !videoVolumes.exists(tag))
			{
				tmr.cancel();
				return;
			}
			applyStoredLuaVideoVolume(tag, video);
		}, 20);
	}

	private static function applyLuaVideoVolume(video:FlxVideoSprite, volume:Float):Void
	{
		if (video == null || video.bitmap == null)
			return;

		volume = clampVideoVolume(volume);
		video.bitmap.volumeAdjust = volume;
		video.bitmap.volume = (flixel.FlxG.sound.muted ? 0 : flixel.FlxG.sound.volume) * volume;

		if (volume <= 0)
		{
			video.bitmap.audioTrack = -1;
		}
		else if (video.bitmap.audioTrack < 0 && video.bitmap.audioTrackCount > 0)
		{
			video.bitmap.audioTrack = 1;
		}
	}

	private static function clampVideoVolume(volume:Float):Float
	{
		if (Math.isNaN(volume))
			return 1;
		return Math.max(0, Math.min(1, volume));
	}

	public static function hasPlayingVideo():Bool
	{
		#if VIDEOS_ALLOWED
		for (video in activeVideos)
			if (video != null && video.bitmap != null && video.bitmap.isPlaying) return true;
		#end
		return false;
	}

	public static function pauseAll():Void
	{
		#if VIDEOS_ALLOWED
		pausedByGameplay.clear();
		for (tag => video in activeVideos)
		{
			if (video != null && video.bitmap != null && video.bitmap.isPlaying)
			{
				video.pause();
				pausedByGameplay.set(tag, true);
			}
		}
		#end
	}

	public static function resumeAll():Void
	{
		#if VIDEOS_ALLOWED
		for (tag in pausedByGameplay.keys())
		{
			final video = activeVideos.get(tag);
			if (video != null && video.bitmap != null && !video.bitmap.isPlaying)
			{
				video.resume();
			}
		}
		pausedByGameplay.clear();
		#end
	}

	public static function clearAll():Void
	{
		#if VIDEOS_ALLOWED
		var tags:Array<String> = [];
		for (tag in activeVideos.keys())
		{
			tags.push(tag);
		}

		for (tag in tags)
		{
			removeLuaVideo(tag);
		}

		activeVideos.clear();
		videoVolumes.clear();
		videoFronts.clear();
		pausedByGameplay.clear();
		#end
	}
	#end
	#end
}

