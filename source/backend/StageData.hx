package backend;

import backend.AssetLoader;
import backend.Song;
import psychlua.backend.ModchartSprite;

typedef StageFile =
{
	var directory:String;
	var defaultZoom:Float;
	@:optional var isPixelStage:Null<Bool>;
	var stageUI:String;

	var boyfriend:Array<Dynamic>;
	var girlfriend:Array<Dynamic>;
	var opponent:Array<Dynamic>;
	var hide_girlfriend:Bool;

	var camera_boyfriend:Array<Float>;
	var camera_opponent:Array<Float>;
	var camera_girlfriend:Array<Float>;
	var camera_speed:Null<Float>;

	@:optional var preload:Dynamic;
	@:optional var objects:Array<Dynamic>;
	@:optional var _editorMeta:Dynamic;
}

enum abstract LoadFilters(Int) from Int from UInt to Int to UInt
{
	var LOW_QUALITY:Int = (1 << 0);
	var HIGH_QUALITY:Int = (1 << 1);

	var STORY_MODE:Int = (1 << 2);
	var FREEPLAY:Int = (1 << 3);
}

class StageData
{
	public static inline var DEFAULT_STAGE:String = 'stage';
	public static inline var DEFAULT_STAGE_DIRECTORY:String = 'week1';

	public static function dummy():StageFile
	{
		return {
			directory: DEFAULT_STAGE_DIRECTORY,
			defaultZoom: 0.9,
			stageUI: "normal",

			boyfriend: [770, 100],
			girlfriend: [400, 130],
			opponent: [100, 100],
			hide_girlfriend: false,

			camera_boyfriend: [0, 0],
			camera_opponent: [0, 0],
			camera_girlfriend: [0, 0],
			camera_speed: 1,

			_editorMeta: {
				gf: "gf",
				dad: "dad",
				boyfriend: "bf"
			}
		};
	}

	public static var forceNextDirectory:String = null;

	public static function loadDirectory(SONG:SwagSong)
	{
		var stage:String = '';
		if (SONG.stage != null)
			stage = SONG.stage;
		else if (Song.loadedSongName != null)
			stage = vanillaSongStage(Paths.formatToSongPath(Song.loadedSongName));
		else
			stage = DEFAULT_STAGE;

		var stageFile:StageFile = getStageFile(stage);
		forceNextDirectory = (stageFile != null) ? stageFile.directory : DEFAULT_STAGE_DIRECTORY; // preventing crashes
	}

	public static function getStageFile(stage:String):StageFile
	{
		if (stage == null || stage.length < 1)
			stage = DEFAULT_STAGE;

		try
		{
			var path:String = Paths.getPath('stages/' + stage + '.json', TEXT, null, true);
			var rawJson:String = AssetLoader.loadText(path);
			if (rawJson != null && rawJson.length > 0)
				return cast jsonmod.Json.parse(rawJson);
		}
		catch (e:Dynamic)
		{
			trace('StageData error on "$stage": $e');
		}

		if (stage != DEFAULT_STAGE)
			return getStageFile(DEFAULT_STAGE);

		return dummy();
	}

	public static function vanillaSongStage(songName):String
	{
		switch (songName)
		{
			case 'spookeez' | 'south' | 'monster':
				return 'spooky';
			case 'pico' | 'blammed' | 'philly' | 'philly-nice':
				return 'philly';
			case 'milf' | 'satin-panties' | 'high':
				return 'limo';
			case 'cocoa' | 'eggnog':
				return 'mall';
			case 'winter-horrorland':
				return 'mallEvil';
			case 'senpai' | 'roses':
				return 'school';
			case 'thorns':
				return 'schoolEvil';
			case 'ugh' | 'guns' | 'stress':
				return 'tank';
		}
		return DEFAULT_STAGE;
	}

	public static var reservedNames:Array<String> = ['gf', 'gfGroup', 'dad', 'dadGroup', 'boyfriend', 'boyfriendGroup']; // blocks these names from being used on stage editor's name input text

	public static function addObjectsToState(objectList:Array<Dynamic>, gf:FlxSprite, dad:FlxSprite, boyfriend:FlxSprite, ?group:Dynamic = null,
			?ignoreFilters:Bool = false)
	{
		var addedObjects:Map<String, FlxSprite> = [];
		for (num => data in objectList)
		{
			if (addedObjects.exists(data))
				continue;

			switch (data.type)
			{
				case 'gf', 'gfGroup':
					if (gf != null)
					{
						gf.ID = num;
						if (group != null)
							group.add(gf);
						addedObjects.set('gf', gf);
					}
				case 'dad', 'dadGroup':
					if (dad != null)
					{
						dad.ID = num;
						if (group != null)
							group.add(dad);
						addedObjects.set('dad', dad);
					}
				case 'boyfriend', 'boyfriendGroup':
					if (boyfriend != null)
					{
						boyfriend.ID = num;
						if (group != null)
							group.add(boyfriend);
						addedObjects.set('boyfriend', boyfriend);
					}

				case 'square', 'sprite', 'animatedSprite':
					if (!ignoreFilters && !validateVisibility(data.filters))
						continue;

					var spr:ModchartSprite = new ModchartSprite(data.x, data.y);
					spr.ID = num;
					if (data.type != 'square')
					{
						if (data.type == 'sprite')
							spr.loadGraphic(Paths.image(data.image));
						else
							spr.frames = data.atlasFormat == 'packer' ? Paths.getPackerAtlas(data.image) : Paths.getAtlas(data.image);

						if (data.type == 'animatedSprite' && data.animations != null)
						{
							var anims:Array<objects.Character.AnimArray> = cast data.animations;
							for (key => anim in anims)
							{
								if (anim.indices == null || anim.indices.length < 1)
									spr.animation.addByPrefix(anim.anim, anim.name, anim.fps, anim.loop);
								else
									spr.animation.addByIndices(anim.anim, anim.name, anim.indices, '', anim.fps, anim.loop);

								if (anim.offsets != null)
									spr.addOffset(anim.anim, anim.offsets[0], anim.offsets[1]);

								if (spr.animation.curAnim == null || data.firstAnimation == anim.anim)
									spr.playAnim(anim.anim, true);
							}
						}
						for (varName in ['antialiasing', 'flipX', 'flipY'])
						{
							var dat:Dynamic = Reflect.getProperty(data, varName);
							if (dat != null)
								Reflect.setProperty(spr, varName, dat);
						}
						if (!ClientPrefs.data.antialiasing)
							spr.antialiasing = false;
					}
					else
					{
						spr.makeGraphic(1, 1, FlxColor.WHITE);
						spr.antialiasing = false;
					}

					if (data.scale != null && (data.scale[0] != 1.0 || data.scale[1] != 1.0))
					{
						spr.scale.set(data.scale[0], data.scale[1]);
						spr.updateHitbox();
					}
					spr.scrollFactor.set(data.scroll[0], data.scroll[1]);
					spr.color = CoolUtil.colorFromString(data.color);

					for (varName in ['alpha', 'angle'])
					{
						var dat:Dynamic = Reflect.getProperty(data, varName);
						if (dat != null)
							Reflect.setProperty(spr, varName, dat);
					}

					if (group != null)
						group.add(spr);
					addedObjects.set(data.name, spr);

				case 'animateSprite':
					#if flxanimate
					if (!ignoreFilters && !validateVisibility(data.filters)) continue;
					var spr = new psychlua.backend.ModchartAnimateSprite(data.x, data.y);
					spr.autoDeactivateOnFinish = false;
					Paths.loadAnimateAtlas(spr, data.image);
					if (data.animations != null)
					{
						var anims:Array<objects.Character.AnimArray> = cast data.animations;
						for (anim in anims)
						{
							if (anim.indices == null || anim.indices.length == 0)
								spr.anim.addBySymbol(anim.anim, anim.name, anim.fps, anim.loop);
							else
								spr.anim.addBySymbolIndices(anim.anim, anim.name, anim.indices, anim.fps, anim.loop);
							if (spr.anim.stageInstance != null && spr.anim.stageInstance.symbol != null
								&& anim.name == spr.anim.stageInstance.symbol.name)
							{
								@:privateAccess
								var instance = spr.anim.animsMap.get(anim.anim);
								if (instance != null) instance.instance.matrix.copyFrom(spr.anim.stageInstance.matrix);
							}
							if (anim.offsets != null) spr.addOffset(anim.anim, anim.offsets[0], anim.offsets[1]);
						}
						if (anims.length > 0) spr.playAnim(data.firstAnimation != null ? data.firstAnimation : anims[0].anim, true);
					}
					spr.ID = num;
					if (data.scale != null) spr.scale.set(data.scale[0], data.scale[1]);
					spr.scrollFactor.set(data.scroll[0], data.scroll[1]);
					if (data.alpha != null) spr.alpha = data.alpha;
					if (data.flipX != null) spr.flipX = data.flipX;
					if (data.flipY != null) spr.flipY = data.flipY;
					spr.antialiasing = ClientPrefs.data.antialiasing && data.antialiasing != false;
					if (group != null) group.add(spr);
					addedObjects.set(data.name, spr);
					#end

				default:
					var err = '[Stage .JSON file] Unknown sprite type detected: ${data.type}';
					trace(err);
					FlxG.log.error(err);
			}
		}
		return addedObjects;
	}

	public static function validateVisibility(filters:LoadFilters)
	{
		if ((filters & STORY_MODE) == STORY_MODE && !PlayState.isStoryMode)
			return false;

		if ((filters & FREEPLAY) == FREEPLAY && PlayState.isStoryMode)
			return false;

		return ((ClientPrefs.data.lowQuality && (filters & LOW_QUALITY) == LOW_QUALITY)
			|| (!ClientPrefs.data.lowQuality && (filters & HIGH_QUALITY) == HIGH_QUALITY));
	}
}

