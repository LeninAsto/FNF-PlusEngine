package states;

import objects.AttachedSprite;
import flixel.effects.FlxFlicker;
import flixel.util.FlxColor;
import flixel.math.FlxMath;
import flixel.text.FlxText;
import flixel.tweens.FlxTween;
import flixel.tweens.FlxEase;
import mobile.input.TouchScrollHandler;

class CreditsState extends MusicBeatState
{
	var curSelected:Int = -1;

	private var grpOptions:FlxTypedGroup<Alphabet>;
	private var iconArray:Array<AttachedSprite> = [];
	private var creditsStuff:Array<Array<String>> = [];

	public var bg:FlxSprite;
	public var descText:FlxText;
	public var descBg:FlxSprite;
	public var intendedColor:FlxColor;
	public var colorTween:FlxTween;
	var touchHandler:TouchScrollHandler = new TouchScrollHandler();

	public var offsetThing:Float = -75;

	override function create()
	{
		#if MODS_ALLOWED
		// A launched mod must remain the active asset context while CreditsState
		// probes credit files and icons from other enabled mods.
		var previousModDirectory:String = Mods.currentModDirectory;
		var launchedModDirectory:String = Mods.launchedMod;
		if (launchedModDirectory != null && launchedModDirectory.length > 0)
			Mods.currentModDirectory = launchedModDirectory;
		#end

		#if DISCORD_ALLOWED
		DiscordClient.changePresence(Language.getPhrase('states.credits.presence', 'In the Menus'), null);
		#end

		persistentUpdate = true;

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.antialiasing = ClientPrefs.data.antialiasing;
		// menuDesat is meant to receive the exact credit tint. Lowering its alpha
		// blends every configured colour with the camera background and makes the
		// displayed value darker than the hex stored in credits.txt.
		bg.color = FlxColor.WHITE;
		bg.alpha = 1;
		add(bg);
		bg.screenCenter();

		grpOptions = new FlxTypedGroup<Alphabet>();
		add(grpOptions);

		#if MODS_ALLOWED
		for (mod in Mods.parseList().enabled)
			pushModCreditsToList(mod);
		#end

		var defaultList:Array<Array<String>> = [
			// Name - Icon name - Description - Link - BG Color
			[Language.getPhrase('states.credits.sections.plus_engine', 'Plus Engine Team')],
			[
				'Lenin Asto',
				"len",
				Language.getPhrase('states.credits.roles.lenin_asto', 'Programmer of Plus Engine'),
				"https://www.youtube.com/@Lenin_Anonimo_Of",
				"6D7C9F"
			],
			[
				'sirthegamercoder',
				'sir',
				Language.getPhrase('states.credits.roles.sirthegamercoder', 'Indonesian translation and Helper coder of Plus Engine'),
				'https://bsky.app/profile/stgmd.bsky.social',
				'FF0000'
			],
			[
				'Andres',
				'slushi',
				Language.getPhrase('states.credits.roles.andres', 'Creator and owner of several codes used based on the Slushi Engine'),
				'https://github.com/Slushi-Github',
				'91E0DB'
			],
			[
				'TheoDev',
				"",
				Language.getPhrase('states.credits.roles.theodev', 'Owner, Lead coder of Funkin Modchart'),
				"https://github.com/dotaxel/FunkinModchart",
				"FFB347"
			],
			[
				'TheZoroForce240',
				'', 
				'Creator of FNF Modcharting Tools', 
				'https://github.com/TheZoroForce240/FNF-Modcharting-Tools', 
				'FFB347'
			],
			[
				'EdwhakKB', 
				'', 
				'Modcharting Tools fork and renderer contributions', 
				'https://github.com/EdwhakKB/FNF-Modcharting-Tools', 
				'FFB347'
			],
			[
				'Glowsoony', 
				'', 
				'Modcharting Tools fork contributions', 
				'https://github.com/glowsoony/FNF-Modcharting-Tools', 
				'FFB347'
			],
			[
				"Rozebud",
				"",
				Language.getPhrase('states.credits.roles.rozebud', "Creator of the Chart Editor's Lil' Buddies"),
				"https://github.com/ThatRozebudDude/FPS-Plus-Public",
				"E08B40"
			],
			[
				"AutisticLulu",
				"lulu",
				Language.getPhrase('states.credits.roles.autistic_lulu', 'Psych Engine 1.0.x fixes and maintenance'),
				"https://github.com/MeguminBOT/FNF-PsychEngine",
				"8F8CBD"
			],
			[
				"Jordan Santiago",
				"jor",
				Language.getPhrase('states.credits.roles.jordan_santiago', 'Creator of JS Engine; code from JS Engine was used in Plus Engine.'),
				"https://twitter.com/JordansTweetsYT",
				"34A943"
			],
			[''],
			[Language.getPhrase('states.credits.sections.mobile', 'Mobile Porting Team')],
			[
				'HomuHomu833',
				'homura',
				Language.getPhrase('states.credits.roles.homuhomu833', 'Head Porter of Psych Engine and Author of linc_luajit-rewriten'),
				'https://youtube.com/@HomuHomu833',
				'6D686A'
			],
			[
				'Karim Akra',
				'karim',
				Language.getPhrase('states.credits.roles.karim_akra', 'Second Porter of Psych Engine'),
				'https://youtube.com/@Karim0690',
				'E4E4E4'
			],
			[
				'Moxie',
				'moxie',
				Language.getPhrase('states.credits.roles.moxie', 'Helper of Psych Engine Mobile'),
				'https://twitter.com/moxie_specalist',
				'979D99'
			],
			[''],
			[Language.getPhrase('states.credits.sections.psych_engine', 'Psych Engine Team')],
			[
				"Shadow Mario",
				"shadowmario",
				Language.getPhrase('states.credits.roles.shadow_mario', 'Main Programmer and Head of Psych Engine'),
				"https://ko-fi.com/shadowmario",
				"444444"
			],
			[
				"Riveren",
				"riveren",
				Language.getPhrase('states.credits.roles.riveren', 'Main Artist/Animator of Psych Engine'),
				"https://x.com/riverennn",
				"14967B"
			],
			[
				"bb-panzu",
				"bb",
				Language.getPhrase('states.credits.roles.bb_panzu', 'Ex-Programmer of Psych Engine'),
				"https://x.com/bbsub3",
				"3E813A"
			],
			[""],
			[Language.getPhrase('states.credits.sections.contributors', 'Engine Contributors')],
			[
				"crowplexus",
				"crowplexus",
				Language.getPhrase('states.credits.roles.crowplexus', 'Linux Support, HScript Iris, Input System v3, and Other PRs'),
				"https://twitter.com/IamMorwen",
				"CFCFCF"
			],
			[
				"Kamizeta",
				"kamizeta",
				Language.getPhrase('states.credits.roles.kamizeta', "Creator of Pessy, Psych Engine's mascot."),
				"https://www.instagram.com/cewweey/",
				"D21C11"
			],
			[
				"MaxNeton",
				"maxneton",
				Language.getPhrase('states.credits.roles.maxneton', 'Loading Screen Easter Egg Artist/Animator.'),
				"https://bsky.app/profile/maxneton.bsky.social",
				"3C2E4E"
			],
			[
				"Keoiki",
				"keoiki",
				Language.getPhrase('states.credits.roles.keoiki', 'Note Splash Animations and Latin Alphabet'),
				"https://x.com/Keoiki_",
				"D2D2D2"
			],
			[
				"SqirraRNG",
				"sqirra",
				Language.getPhrase('states.credits.roles.sqirrarng', "Crash Handler and Base code for\nChart Editor's Waveform"),
				"https://x.com/gedehari",
				"E1843A"
			],
			[
				"EliteMasterEric",
				"mastereric",
				Language.getPhrase('states.credits.roles.elitemastereric', 'Runtime Shaders support and Other PRs'),
				"https://x.com/EliteMasterEric",
				"FFBD40"
			],
			[
				"MAJigsaw77",
				"majigsaw",
				Language.getPhrase('states.credits.roles.majigsaw77', '.MP4 Video Loader Library (hxvlc)'),
				"https://x.com/MAJigsaw77",
				"5F5F5F"
			],
			[
				"iFlicky",
				"flicky",
				Language.getPhrase('states.credits.roles.iflicky', 'Composer of Psync and Tea Time\nAnd some sound effects'),
				"https://x.com/flicky_i",
				"9E29CF"
			],
			[
				"KadeDev",
				"kade",
				Language.getPhrase('states.credits.roles.kadedev', 'Fixed some issues on Chart Editor and Other PRs'),
				"https://x.com/kade0912",
				"64A250"
			],
			[
				"superpowers04",
				"superpowers04",
				Language.getPhrase('states.credits.roles.superpowers04', 'LUA JIT Fork'),
				"https://x.com/superpowers04",
				"B957ED"
			],
			[
				"CheemsAndFriends",
				"cheems",
				Language.getPhrase('states.credits.roles.cheems_and_friends', 'Creator of FlxAnimate'),
				"https://x.com/CheemsnFriendos",
				"E1E1E1"
			],
			[""],
			[Language.getPhrase('states.credits.sections.funkin', "Funkin' Crew")],
			[
				"ninjamuffin99",
				"ninjamuffin99",
				Language.getPhrase('states.credits.roles.ninjamuffin99', "Programmer of Friday Night Funkin'"),
				"https://x.com/ninja_muffin99",
				"CF2D2D"
			],
			[
				"PhantomArcade",
				"phantomarcade",
				Language.getPhrase('states.credits.roles.phantom_arcade', "Animator of Friday Night Funkin'"),
				"https://x.com/PhantomArcade3K",
				"FADC45"
			],
			[
				"evilsk8r",
				"evilsk8r",
				Language.getPhrase('states.credits.roles.evilsk8r', "Artist of Friday Night Funkin'"),
				"https://x.com/evilsk8r",
				"5ABD4B"
			],
			[
				"kawaisprite",
				"kawaisprite",
				Language.getPhrase('states.credits.roles.kawaisprite', "Composer of Friday Night Funkin'"),
				"https://x.com/kawaisprite",
				"378FC7"
			],
			[""],
			[Language.getPhrase('states.credits.sections.psych_discord', 'Psych Engine Discord')],
			[Language.getPhrase('states.credits.psych_discord_join', 'Join the Psych Ward!'), "discord", "", "https://discord.gg/2ka77eMXDv", "5165F6"]
		];

		for (i in defaultList)
			creditsStuff.push(i);

		for (i => credit in creditsStuff)
		{
			var isSelectable:Bool = !unselectableCheck(i);
			var optionText:Alphabet = new Alphabet(FlxG.width / 2, 300, credit[0], !isSelectable);
			optionText.isMenuItem = true;
			optionText.targetY = i;
			optionText.changeX = false;
			optionText.snapToPosition();
			grpOptions.add(optionText);

			if (isSelectable)
			{
				if (credit[5] != null)
					Mods.currentModDirectory = credit[5];

				var str:String = 'credits/missing_icon';
				if (credit[1] != null && credit[1].length > 0)
				{
					var fileName = 'credits/' + credit[1];
					if (Paths.fileExists('images/$fileName.png', IMAGE))
						str = fileName;
					else if (Paths.fileExists('images/$fileName-pixel.png', IMAGE))
						str = fileName + '-pixel';
				}

				if (credit[1] != null && credit[1].length > 0)
				{
					var icon:AttachedSprite = new AttachedSprite(str);
					if (StringTools.endsWith(str, '-pixel'))
						icon.antialiasing = false;
					icon.xAdd = optionText.width + 10;
					icon.sprTracker = optionText;

					iconArray.push(icon);
					add(icon);
				}
				#if MODS_ALLOWED
				Mods.currentModDirectory = (Mods.launchedMod != null && Mods.launchedMod.length > 0) ? Mods.launchedMod : previousModDirectory;
				#end

				if (curSelected == -1)
					curSelected = i;
			}
			else
				optionText.alignment = CENTERED;
		}

		descBg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		descBg.alpha = 0.8;
		descBg.antialiasing = ClientPrefs.data.antialiasing;
		add(descBg);

		descText = new FlxText(50, FlxG.height + offsetThing - 25, 1180, "", 32);
		descText.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER);
		descText.scrollFactor.set();
		descText.borderStyle = OUTLINE;
		descText.borderColor = FlxColor.BLACK;
		descText.borderSize = 2;
		add(descText);

		bg.color = CoolUtil.colorFromString(creditsStuff[curSelected][4]);
		intendedColor = bg.color;
		changeSelection();

		super.create();

		addTouchPad('UP_DOWN', 'A_B');
		addTouchPadCamera();

		#if MODS_ALLOWED
		Mods.currentModDirectory = (Mods.launchedMod != null && Mods.launchedMod.length > 0) ? Mods.launchedMod : previousModDirectory;
		#end
	}

	var quitting:Bool = false;
	var holdTime:Float = 0;

	override function update(elapsed:Float)
	{
		super.update(elapsed);

		if (FlxG.sound.music != null && FlxG.sound.music.volume < 0.7)
		{
			FlxG.sound.music.volume += 0.5 * elapsed;
		}

		if (!quitting)
		{
			var btnUp = (touchPad != null) ? touchPad.buttonUp : null;
			var btnDown = (touchPad != null) ? touchPad.buttonDown : null;
			var btnA = (touchPad != null) ? touchPad.buttonA : null;
			var btnB = (touchPad != null) ? touchPad.buttonB : null;

			if (creditsStuff.length > 1)
			{
				var shiftMult:Int = 1;
				if (FlxG.keys.pressed.SHIFT)
					shiftMult = 3;

				var upP = controls.UI_UP_P || (btnUp != null && btnUp.justPressed);
				var downP = controls.UI_DOWN_P || (btnDown != null && btnDown.justPressed);

				if (upP)
				{
					changeSelection(-shiftMult);
					holdTime = 0;
				}
				if (downP)
				{
					changeSelection(shiftMult);
					holdTime = 0;
				}

				if (controls.UI_DOWN || controls.UI_UP || (btnDown != null && btnDown.pressed) || (btnUp != null && btnUp.pressed))
				{
					var checkLastHold:Int = Math.floor((holdTime - 0.5) * 10);
					holdTime += elapsed;
					var checkNewHold:Int = Math.floor((holdTime - 0.5) * 10);

					if (holdTime > 0.5 && checkNewHold - checkLastHold > 0)
					{
						var isUp = controls.UI_UP || (btnUp != null && btnUp.pressed);
						changeSelection((checkNewHold - checkLastHold) * (isUp ? -shiftMult : shiftMult));
					}
				}
			}

			if ((controls.ACCEPT || (btnA != null && btnA.justPressed))
				&& (creditsStuff[curSelected][3] == null || creditsStuff[curSelected][3].length > 4))
			{
				var selectedText = grpOptions.members[curSelected];
				if (selectedText != null)
				{
					FlxFlicker.flicker(selectedText, 0.5, 0.06, true);
					FlxG.sound.play(Paths.sound('confirmMenu'));
				}

				new FlxTimer().start(0.3, function(tmr:FlxTimer)
				{
					CoolUtil.browserLoad(creditsStuff[curSelected][3]);
				});
			}
			if (controls.BACK || (btnB != null && btnB.justPressed))
			{
				if (colorTween != null)
					colorTween.cancel();

				FlxG.sound.play(Paths.sound('cancelMenu'));
				quitting = true;
				MusicBeatState.switchState(MainMenuStateSelector.create());
			}
		}

		for (item in grpOptions.members)
		{
			if (item != null && !item.bold)
			{
				var lerpVal:Float = Math.exp(-elapsed * 12);
				if (item.targetY == 0)
				{
					var lastX:Float = item.x;
					item.screenCenter(X);
					item.x = FlxMath.lerp(item.x - 70, lastX, lerpVal);
				}
				else
				{
					item.x = FlxMath.lerp(200 + -40 * Math.abs(item.targetY), item.x, lerpVal);
				}
			}
		}
	}

	var moveTween:FlxTween = null;

	function getTouchCreditAt(x:Float, y:Float):Int
	{
		for (index => item in grpOptions.members)
			if (item != null && !unselectableCheck(index) && x >= 0 && x <= FlxG.width
				&& y >= item.y - 18 && y <= item.y + Math.max(item.height, 68) + 18)
				return index;
		return TouchScrollHandler.NO_TARGET;
	}

	function onTouchCredit(index:Int, x:Float, y:Float):Void
	{
		if (index != curSelected)
		{
			changeSelection(index - curSelected);
			return;
		}
		var link = creditsStuff[curSelected][3];
		if (link != null && link.length > 4)
			CoolUtil.browserLoad(link);
	}

	function changeSelection(change:Int = 0)
	{
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.4);
		do
		{
			curSelected = FlxMath.wrap(curSelected + change, 0, creditsStuff.length - 1);
		}
		while (unselectableCheck(curSelected));

		var newColor:FlxColor = CoolUtil.colorFromString(creditsStuff[curSelected][4]);
		if (newColor != intendedColor)
		{
			intendedColor = newColor;
			if (colorTween != null)
				colorTween.cancel();

			colorTween = FlxTween.color(bg, 0.8, bg.color, intendedColor, {
				onComplete: function(twn:FlxTween) colorTween = null
			});
		}

		for (num => item in grpOptions.members)
		{
			item.targetY = num - curSelected;
			if (!unselectableCheck(num))
			{
				item.alpha = 0.6;
				if (item.targetY == 0)
				{
					item.alpha = 1;
				}
			}
		}

		descText.text = creditsStuff[curSelected][2];
		if (StringTools.trim(descText.text).length > 0)
		{
			descText.visible = true;
			descBg.visible = true;
			descText.y = FlxG.height - descText.height + offsetThing - 60;

			descBg.setPosition(descText.x - 10, descText.y - 10);
			descBg.scale.set(descText.width + 20, descText.height + 20);
			descBg.updateHitbox();

			if (moveTween != null)
				moveTween.cancel();
			moveTween = FlxTween.tween(descText, {y: descText.y + 75}, 0.25, {ease: FlxEase.sineOut});
			FlxTween.tween(descBg, {y: descText.y + 75 - 10}, 0.25, {ease: FlxEase.sineOut});
		}
		else
		{
			descText.visible = false;
			descBg.visible = false;
		}
	}

	#if MODS_ALLOWED
	function pushModCreditsToList(folder:String)
	{
		var creditsFile:String = Paths.mods(folder + '/data/credits.txt');

		#if TRANSLATIONS_ALLOWED
		var translatedCredits:String = Paths.mods(folder + '/data/credits-${ClientPrefs.data.language}.txt');
		#end

		if (#if TRANSLATIONS_ALLOWED (FileSystem.exists(translatedCredits) && (creditsFile = translatedCredits) == translatedCredits)
			|| #end FileSystem.exists(creditsFile))
		{
			var firstarray:Array<String> = File.getContent(creditsFile).split('\n');
			for (i in firstarray)
			{
				var arr:Array<String> = StringTools.replace(i, '\\n', '\n').split("::");
				if (arr.length >= 5)
					arr.push(folder);
				creditsStuff.push(arr);
			}
			creditsStuff.push(['']);
		}
	}

	#end

	private function unselectableCheck(num:Int):Bool
	{
		return creditsStuff[num].length <= 1;
	}
}

