package states;

import backend.WeekData;
import backend.Mods;
import backend.ScriptableState;
import flixel.FlxBasic;
import flixel.graphics.FlxGraphic;
import flash.geom.Rectangle;
import flixel.util.FlxSpriteUtil;
import objects.AttachedSprite;
import options.ModSettingsSubState;
import openfl.display.BitmapData;
import lime.utils.Assets;


class ModsMenuState extends MusicBeatState {
	static final FILTER_KEYS:Array<String> = ['all', 'enabled', 'disabled', 'launchable'];

	var bg:FlxSprite;
	var modsList:ModsList;
	var modsGroup:FlxTypedGroup<ModItem>; // every installed mod
	var view:Array<ModItem> = []; // the filtered/searched subset shown in the list
	var curSel:Int = 0;
	var scrollOffset:Int = 0; // index of the first visible row (top-anchored)

	// header
	var headerBar:FlxSprite;
	var titleTxt:Alphabet;
	var searchTxt:FlxText;
	var filterTxt:FlxText;

	// left list
	var bgList:FlxSprite;
	var noModsTxt:FlxText;
	var noModsSine:Float = 0;
	var nextAttempt:Float = 1;

	// right: hero banner + content
	var bgBanner:FlxSprite;
	var bannerImg:FlxSprite;
	var modName:Alphabet;
	var modLogo:FlxSprite; // shown instead of modName when the mod has a logo.png
	var contentTopY:Float; // top of the content sections (for dynamic reflow)
	var bgContent:FlxSprite;
	var descHeader:FlxText;
	var descTxt:FlxText;
	var featHeader:FlxText;
	var featTxt:FlxText;
	var clHeader:FlxText;
	var clTxt:FlxText;
	var modRestartText:FlxText;
	var launchStatus:FlxText;

	// bottom action bar
	var launchBtn:MenuButton;
	var enableBtn:MenuButton;
	var settingsBtn:MenuButton;
	var reloadBtn:MenuButton;
	var hintBar:FlxText;

	// state
	var searching:Bool = false;
	var query:String = '';
	var filterMode:Int = 0;
	var waitingToRestart:Bool = false;
	var holdTime:Float = 0;
	var startMod:String = null;
	var _lastControllerMode:Bool = false;

	// geometry (computed in create)
	var listX:Float;
	var listY:Float;
	var listW:Float;
	var listH:Float;
	var rowH:Float = 92;

	public function new(startMod:String = null) {
		this.startMod = startMod;
		super();
	}

	override function create() {
		Paths.clearStoredMemory();
		Paths.clearUnusedMemory();
		persistentUpdate = false;

		modsList = Mods.parseList();
		Mods.loadTopMod();
		backend.Language.reloadPhrases();

		#if DISCORD_ALLOWED
		DiscordClient.changePresence(Language.getPhrase('states.mods_menu.presence', 'In the Mod Browser'), null);
		#end

		var margin = 20.0;
		var headerH = 56.0;
		var bottomH = 70.0;

		bg = new FlxSprite().loadGraphic(Paths.image('menuDesat'));
		bg.color = 0xFF808080;
		bg.antialiasing = ClientPrefs.data.antialiasing;
		add(bg);
		bg.screenCenter();

		// ---- Header ----
		headerBar = FlxSpriteUtil.drawRoundRect(new FlxSprite(margin,
			margin).makeGraphic(Std.int(FlxG.width - margin * 2), Std.int(headerH), FlxColor.TRANSPARENT), 0, 0,
			Std.int(FlxG.width - margin * 2), Std.int(headerH), 15, 15, FlxColor.BLACK);
		headerBar.alpha = 0.6;
		add(headerBar);

		titleTxt = new Alphabet(margin + 18, margin + 8, Language.getPhrase('states.mods_menu.title', 'MODS'), true);
		titleTxt.setScale(0.6);
		add(titleTxt);

		filterTxt = new FlxText(0, margin + 16, 0, filterText(), 22);
		filterTxt.setFormat(Paths.font("vcr.ttf"), 22, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		filterTxt.borderSize = 1.5;
		add(filterTxt);

		searchTxt = new FlxText(0, margin + 16, 0, searchText(), 22);
		searchTxt.setFormat(Paths.font("vcr.ttf"), 22, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		searchTxt.borderSize = 1.5;
		add(searchTxt);

		// ---- Left list ----
		listX = margin;
		listY = margin + headerH + 14;
		listW = 330;
		listH = FlxG.height - listY - bottomH - margin - 8;
		var panelH = listH;
		#if mobile
		listH = Math.max(rowH, Math.min(listH, FlxG.height - 315 - listY));
		panelH = Math.max(220, Math.min(panelH, FlxG.height - 150 - listY));
		#end

		bgList = FlxSpriteUtil.drawRoundRect(new FlxSprite(listX, listY).makeGraphic(Std.int(listW), Std.int(listH), FlxColor.TRANSPARENT), 0, 0,
			Std.int(listW), Std.int(listH), 15, 15, FlxColor.BLACK);
		bgList.alpha = 0.6;
		add(bgList);

		modsGroup = new FlxTypedGroup<ModItem>();
		for (mod in modsList.all)
			modsGroup.add(new ModItem(mod));

		// ---- Right: Banner ----
		var rightX = listX + listW + 16;
		var rightW = FlxG.width - rightX - margin;
		var bannerH = 196.0;
		#if mobile
		bannerH = 150.0;
		#end

		bgBanner = FlxSpriteUtil.drawRoundRect(new FlxSprite(rightX, listY).makeGraphic(Std.int(rightW), Std.int(bannerH), FlxColor.TRANSPARENT), 0, 0,
			Std.int(rightW), Std.int(bannerH), 15, 15, FlxColor.BLACK);
		bgBanner.alpha = 0.55;
		add(bgBanner);

		bannerImg = new FlxSprite(rightX, listY);
		bannerImg.antialiasing = ClientPrefs.data.antialiasing;
		add(bannerImg);

		modName = new Alphabet(rightX + 18, listY + bannerH - 64, "", true);
		modName.setScale(0.9);
		add(modName);

		modLogo = new FlxSprite(rightX + 18, listY);
		modLogo.antialiasing = ClientPrefs.data.antialiasing;
		modLogo.visible = false;
		add(modLogo);

		// ---- Right: content (Description / Features / Changelog) ----
		var contentY = listY + bannerH + 12;
		var contentH = panelH - bannerH - 12;
		bgContent = FlxSpriteUtil.drawRoundRect(new FlxSprite(rightX, contentY).makeGraphic(Std.int(rightW), Std.int(contentH), FlxColor.TRANSPARENT), 0, 0,
			Std.int(rightW), Std.int(contentH), 15, 15, FlxColor.BLACK);
		bgContent.alpha = 0.55;
		add(bgContent);

		var cx = rightX + 18;
		var cw = rightW - 36;
		var cy = contentY + 14;
		contentTopY = cy;

		descHeader = sectionHeader(cx, cy, Language.getPhrase('states.mods_menu.sections.description', 'DESCRIPTION'));
		cy += 28;
		descTxt = sectionBody(cx, cy, cw, 78);
		cy += 84;
		featHeader = sectionHeader(cx, cy, Language.getPhrase('states.mods_menu.sections.features', 'FEATURES'));
		cy += 28;
		featTxt = sectionBody(cx, cy, cw, 66);
		cy += 72;
		clHeader = sectionHeader(cx, cy, Language.getPhrase('states.mods_menu.sections.changelog', 'CHANGELOG'));
		cy += 28;
		clTxt = sectionBody(cx, cy, cw, Std.int(contentY + contentH - cy - 30));

		modRestartText = new FlxText(cx, contentY + contentH - 24, cw,
			Language.getPhrase('states.mods_menu.restart_notice', '* Moving/Toggling this mod will restart the game.'), 14);
		modRestartText.setFormat(Paths.font("vcr.ttf"), 14, FlxColor.WHITE, RIGHT);
		modRestartText.alpha = 0.8;
		add(modRestartText);

		launchStatus = new FlxText(rightX + 18, listY + 12, rightW - 36, "", 22);
		launchStatus.setFormat(Paths.font("vcr.ttf"), 22, FlxColor.WHITE, RIGHT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		launchStatus.borderSize = 1.5;
		add(launchStatus);

		// ---- Bottom action bar ----
		var barY = FlxG.height - bottomH - margin + 4;
		var barW = FlxG.width - margin * 2;
		var barX = margin;
		#if mobile
		barW = Math.min(barW, FlxG.width * 0.5);
		barX = (FlxG.width - barW) * 0.5;
		#end
		var btnW = Std.int((barW - 30) / 4);
		var bh = Std.int(bottomH - 8);

		launchBtn = new MenuButton(barX, barY, btnW, bh,
			Language.getPhrase('states.mods_menu.buttons.launch', Language.getPhrase('launch_button', 'LAUNCH')), launchSelected);
		launchBtn.bg.color = FlxColor.GREEN;
		launchBtn.focusChangeCallback = function(f) if (!f)
			launchBtn.bg.color = FlxColor.GREEN;
		add(launchBtn);

		enableBtn = new MenuButton(barX + (btnW + 10), barY, btnW, bh,
			Language.getPhrase('states.mods_menu.buttons.enable', Language.getPhrase('enable_button', 'ENABLE')), toggleSelected);
		add(enableBtn);

		settingsBtn = new MenuButton(barX + (btnW + 10) * 2, barY, btnW, bh,
			Language.getPhrase('states.mods_menu.buttons.settings', Language.getPhrase('settings_button', 'SETTINGS')), openSelectedSettings);
		add(settingsBtn);

		reloadBtn = new MenuButton(barX + (btnW + 10) * 3, barY, btnW, bh,
			Language.getPhrase('states.mods_menu.buttons.reload', Language.getPhrase('reload_button', 'RELOAD')), reload);
		add(reloadBtn);

		add(modsGroup);

		hintBar = new FlxText(margin, FlxG.height - 18, FlxG.width - margin * 2,
			Language.getPhrase('states.mods_menu.hint',
				'UP/DOWN Select   L/R Reorder   ENTER Launch   SPACE On/Off (SHIFT=All)   TAB Settings   Y Security   F Filter   / Search   ESC Exit'),
			15);
		hintBar.setFormat(Paths.font("vcr.ttf"), 15, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		hintBar.alpha = 0.7;
		#if mobile
		hintBar.visible = false;
		#end
		add(hintBar);

		// align right-aligned header labels
		searchTxt.x = FlxG.width - margin - 18 - filterWidthOf(filterText(3)) - 120 - searchTxt.width;
		filterTxt.x = FlxG.width - margin - 18 - filterTxt.width;

		// no-mods overlay
		if (modsList.all.length < 1) {
			noModsTxt = new FlxText(rightX, 0, rightW, Language.getPhrase('states.mods_menu.empty',
				Language.getPhrase('no_mods_installed', 'NO MODS INSTALLED\nPRESS BACK TO EXIT OR INSTALL A MOD')), 32);
			noModsTxt.setFormat(Paths.font("vcr.ttf"), 32, FlxColor.WHITE, CENTER, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
			noModsTxt.borderSize = 2;
			noModsTxt.screenCenter(Y);
			add(noModsTxt);
		}

		// initial selection (respect startMod from a reload)
		applyView();
		if (startMod != null) {
			for (i in 0...view.length)
				if (view[i].folder == startMod) {
					curSel = i;
					break;
				}
		}
		layoutList();
		updateDetail();
		_lastControllerMode = controls.controllerMode;
		super.create();

		#if mobile
		addTouchPad('FULL', 'A_B');
		addTouchPadCamera();
		#end
	}

	inline function filterWidthOf(s:String):Float {
		var t = new FlxText(0, 0, 0, s, 22);
		t.setFormat(Paths.font("vcr.ttf"), 22);
		var w = t.width;
		t.destroy();
		return w;
	}

	inline function filterLabel(?mode:Int):String {
		var index:Int = mode == null ? filterMode : mode;
		var key:String = FILTER_KEYS[index];
		var fallback:String = switch (index) {
			case 1: 'ENABLED';
			case 2: 'DISABLED';
			case 3: 'LAUNCHABLE';
			default: 'ALL';
		};
		return Language.getPhrase('states.mods_menu.filters.$key', fallback);
	}

	inline function filterText(?mode:Int):String
		return Language.getPhrase('states.mods_menu.filter', 'FILTER: {1}', [filterLabel(mode)]);

	inline function searchText(?editing:Bool = false):String {
		if (query.length == 0 && !editing)
			return Language.getPhrase('states.mods_menu.search', 'SEARCH');
		return Language.getPhrase('states.mods_menu.search_query', 'SEARCH: {1}{2}', [query, editing ? '_' : '']);
	}

	function sectionHeader(x:Float, y:Float, label:String):FlxText {
		var t = new FlxText(x, y, 0, label, 20);
		t.setFormat(Paths.font("vcr.ttf"), 20, 0xFFFFD24A, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		t.borderSize = 1;
		add(t);
		return t;
	}

	function sectionBody(x:Float, y:Float, w:Float, h:Int):FlxText {
		var t = new FlxText(x, y, w, "", 18);
		t.setFormat(Paths.font("vcr.ttf"), 18, FlxColor.WHITE, LEFT);
		t.height = h;
		add(t);
		return t;
	}

	// ───────────────────────────────────────────────────────── update ──
	override function update(elapsed:Float) {
		var touchBack:Bool = touchPad != null && touchPad.buttonB.justPressed;
		var touchDown:Bool = touchPad != null && touchPad.buttonDown.justPressed;
		var touchUp:Bool = touchPad != null && touchPad.buttonUp.justPressed;
		var touchLeft:Bool = touchPad != null && touchPad.buttonLeft.justPressed;
		var touchRight:Bool = touchPad != null && touchPad.buttonRight.justPressed;
		var touchAccept:Bool = touchPad != null && touchPad.buttonA.justPressed;

		if (Math.abs(FlxG.mouse.deltaX) > 10 || Math.abs(FlxG.mouse.deltaY) > 10) {
			controls.controllerMode = false;
			if (!FlxG.mouse.visible)
				FlxG.mouse.visible = true;
		}
		if (controls.controllerMode != _lastControllerMode) {
			if (controls.controllerMode)
				FlxG.mouse.visible = false;
			_lastControllerMode = controls.controllerMode;
		}

		// Search text entry takes priority over shortcuts.
		if (searching) {
			handleSearchInput();
			#if android
			if (controls.BACK || touchBack #if android || FlxG.android.justReleased.BACK #end) {
				endSearch();
				super.update(elapsed);
				return;
			}
			#end
			if (view.length > 0) {
				if (controls.UI_DOWN_P || touchDown)
					changeSel(1);
				else if (controls.UI_UP_P || touchUp)
					changeSel(-1);
			}
			super.update(elapsed);
			return;
		}

		// Header mouse clicks (Search / Filter).
		#if !mobile
		if (FlxG.mouse.justPressed && FlxG.mouse.visible) {
			if (FlxG.mouse.overlaps(searchTxt))
				beginSearch();
			else if (FlxG.mouse.overlaps(filterTxt))
				cycleFilter();
		}
		#else
		if (handleMobileTouches()) {
			super.update(elapsed);
			return;
		}
		#end

		var backPressed:Bool = controls.BACK || touchBack;
		#if android
		backPressed = backPressed || FlxG.android.justReleased.BACK;
		#end

		if (backPressed) {
			if (query.length > 0 || filterMode != 0) {
				// first BACK clears the filter/search, second leaves
				query = '';
				filterMode = 0;
				searchTxt.text = searchText();
				applyView();
				FlxG.sound.play(Paths.sound('cancelMenu'));
				return;
			}
			exitMenu();
			return;
		}

		if (modsList.all.length > 0 && view.length > 0) {
			var shiftMult:Int = (FlxG.keys.pressed.SHIFT
				|| FlxG.gamepads.anyPressed(LEFT_SHOULDER)
				|| FlxG.gamepads.anyPressed(RIGHT_SHOULDER)) ? 4 : 1;

			if (controls.UI_DOWN_P || touchDown)
				changeSel(shiftMult);
			else if (controls.UI_UP_P || touchUp)
				changeSel(-shiftMult);
			else if (FlxG.mouse.wheel != 0)
				changeSel(-FlxG.mouse.wheel * shiftMult);
			else if (controls.UI_UP || controls.UI_DOWN) {
				var last:Float = holdTime;
				holdTime += elapsed;
				if (holdTime > 0.5 && Math.floor(last * 8) != Math.floor(holdTime * 8))
					changeSel(shiftMult * (controls.UI_UP ? -1 : 1));
			} else
				holdTime = 0;

			// Mouse: click a row to select it.
			#if !mobile
			if (FlxG.mouse.justPressed && FlxG.mouse.visible) {
				for (vi in 0...view.length) {
					var item = view[vi];
					if (item.visible && FlxG.mouse.overlaps(item)) {
						if (curSel != vi) {
							curSel = vi;
							layoutList();
							updateDetail();
							FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
						}
						break;
					}
				}
			}
			#end

			// Reorder (only meaningful in the unfiltered/un-searched ALL view).
			if (filterMode == 0 && query.length == 0) {
				if (controls.UI_LEFT_P || touchLeft)
					moveSelected(-1);
				else if (controls.UI_RIGHT_P || touchRight)
					moveSelected(1);
			}

			// Actions. Space/Y (toggle) is checked BEFORE Accept (launch): ACCEPT
			// is bound to both Enter AND Space, so otherwise Space would launch and
			// never toggle.
			if (FlxG.keys.justPressed.SPACE || FlxG.gamepads.anyJustPressed(Y)) {
				if (FlxG.keys.pressed.SHIFT)
					toggleAll();
				else
					toggleSelected();
			} else if (controls.ACCEPT || touchAccept)
				launchSelected();
			else if (FlxG.keys.justPressed.TAB || FlxG.gamepads.anyJustPressed(X))
				openSelectedSettings();
			else if (FlxG.keys.justPressed.Y)
				openSelectedSecurity();
			else if (FlxG.keys.justPressed.F)
				cycleFilter();
			else if (FlxG.keys.justPressed.SLASH)
				beginSearch();
		} else if (modsList.all.length < 1) {
			noModsSine += 180 * elapsed;
			if (noModsTxt != null)
				noModsTxt.alpha = 1 - Math.sin((Math.PI * noModsSine) / 180);

			nextAttempt -= elapsed;
			if (nextAttempt < 0) {
				nextAttempt = 1;
				@:privateAccess Mods.updateModList();
				modsList = Mods.parseList();
				if (modsList.all.length > 0) {
					trace('mod(s) found! reloading');
					reload();
				}
			}
		}

		super.update(elapsed);
	}

	#if mobile
	function handleMobileTouches():Bool {
		if (FlxG.touches == null || FlxG.touches.list == null) return false;
		for (touch in FlxG.touches.list) {
			if (touch == null || !touch.justPressed) continue;
			var overPad = false;
			if (touchPad != null && touchPad.members != null)
				for (button in touchPad.members)
					if (button != null && button.visible && touch.overlaps(button, touchPadCam)) {
						overPad = true;
						break;
					}
			if (overPad) continue;
			if (touch.overlaps(searchTxt)) { beginSearch(); return true; }
			if (touch.overlaps(filterTxt)) { cycleFilter(); return true; }
			for (button in [launchBtn, enableBtn, settingsBtn, reloadBtn])
				if (button.enabled && button.onClick != null && touch.overlaps(button.bg)) {
					button.onClick();
					return true;
				}
			for (i in 0...view.length) {
				var item = view[i];
				if (item.visible && touch.overlaps(item)) {
					if (curSel != i) {
						curSel = i;
						layoutList();
						updateDetail();
						FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
					}
					return true;
				}
			}
		}
		return false;
	}
	#end

	// ──────────────────────────────────────────────────── navigation ──
	inline function currentMod():ModItem
		return (curSel >= 0 && curSel < view.length) ? view[curSel] : null;

	inline function isLaunchedMod(folder:String):Bool
		return folder != null && Mods.launchedMod != null && Mods.launchedMod == folder;

	function changeSel(add:Int) {
		if (view.length < 1)
			return;
		curSel += add;
		if (curSel < 0)
			curSel = 0;
		else if (curSel > view.length - 1)
			curSel = view.length - 1;
		layoutList();
		updateDetail();
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
	}

	// Rebuilds `view` from the filter mode + search query.
	function applyView() {
		var prev = currentMod();
		view = [];
		var q = query.toLowerCase();
		for (item in modsGroup.members) {
			var enabled = !modsList.disabled.contains(item.folder);
			var passFilter = switch (filterMode) {
				case 1: enabled;
				case 2: !enabled;
				case 3: item.launchable;
				default: true;
			}
			if (!passFilter)
				continue;
			if (q.length > 0 && item.name.toLowerCase().indexOf(q) < 0 && item.folder.toLowerCase().indexOf(q) < 0)
				continue;
			view.push(item);
		}

		// keep the same mod selected if it's still visible
		curSel = 0;
		if (prev != null) {
			var idx = view.indexOf(prev);
			if (idx >= 0)
				curSel = idx;
		}
		if (curSel > view.length - 1)
			curSel = Std.int(Math.max(0, view.length - 1));

		filterTxt.text = filterText();
		layoutList();
		updateDetail();
	}

	// Positions the visible rows top-anchored, scrolling only to keep the
	// selection on screen.
	function layoutList() {
		var rows = Std.int(listH / rowH);

		if (curSel < scrollOffset)
			scrollOffset = curSel;
		else if (curSel >= scrollOffset + rows)
			scrollOffset = curSel - rows + 1;
		if (scrollOffset > view.length - rows)
			scrollOffset = view.length - rows;
		if (scrollOffset < 0)
			scrollOffset = 0;

		for (item in modsGroup.members)
			item.visible = item.active = false;

		for (vi in 0...view.length) {
			var item = view[vi];
			var slot = vi - scrollOffset;
			item.visible = item.active = (slot >= 0 && slot < rows);
			if (item.visible)
				item.ensureIconLoaded();
			item.x = listX + 6;
			item.y = listY + 6 + slot * rowH;
			item.alpha = (vi == curSel) ? 1 : 0.55;
			item.selectBg.visible = (vi == curSel && item.visible);

			var enabled = !modsList.disabled.contains(item.folder);
			var launched = isLaunchedMod(item.folder);
			item.selectBg.color = FlxColor.WHITE;
			item.icon.color = launched ? 0xFF66FF66 : (enabled ? FlxColor.WHITE : 0xFFFF6666);
			item.text.color = launched ? 0xFF66FF66 : (enabled ? FlxColor.WHITE : FlxColor.GRAY);
		}
	}

	function updateDetail() {
		var m = currentMod();
		if (m == null) {
			modName.text = '';
			modLogo.visible = false;
			descTxt.text = featTxt.text = clTxt.text = '';
			descHeader.visible = featHeader.visible = clHeader.visible = false;
			descTxt.visible = featTxt.visible = clTxt.visible = false;
			launchStatus.text = '';
			bannerImg.visible = false;
			launchBtn.enabled = settingsBtn.enabled = false;
			return;
		}
		m.ensureIconLoaded();

		FlxTween.cancelTweensOf(bg);
		FlxTween.color(bg, 0.5, bg.color, m.bgColor);

		bannerImg.clipRect = null;
		if (m.bannerPath != null) {
			// Mods live on disk, not in the OpenFL asset manifest, so load the
			// file directly (cached per-mod so we don't re-read it every scroll).
			if (m.bannerGraphic == null)
				m.bannerGraphic = Paths.cacheBitmap(m.bannerPath, #if mobile mobile.backend.AssetUtil.getBitmap(m.bannerPath) #else BitmapData.fromFile(m.bannerPath) #end);
			bannerImg.loadGraphic(m.bannerGraphic);

			// Cover the whole panel, then clip the overflow to the panel rect.
			var fw = bannerImg.frameWidth, fh = bannerImg.frameHeight;
			var sc = Math.max(bgBanner.width / fw, bgBanner.height / fh);
			bannerImg.setGraphicSize(Std.int(fw * sc), Std.int(fh * sc));
			bannerImg.updateHitbox();

			var cw = bgBanner.width / sc, ch = bgBanner.height / sc;
			var crx = (fw - cw) / 2, cry = (fh - ch) / 2;
			bannerImg.clipRect = new flixel.math.FlxRect(crx, cry, cw, ch);
			bannerImg.x = bgBanner.x - crx * sc;
			bannerImg.y = bgBanner.y - cry * sc;
		} else {
			// No banner art: show the (square) pack icon centred, not stretched.
			bannerImg.loadGraphic(m.icon.graphic, true, 150, 150);
			if (m.totalFrames > 0) {
				bannerImg.animation.add('b', [for (i in 0...m.totalFrames) i], m.iconFps);
				bannerImg.animation.play('b');
			}
			var sc = (bgBanner.height - 70) / 150;
			bannerImg.setGraphicSize(Std.int(150 * sc), Std.int(150 * sc));
			bannerImg.updateHitbox();
			bannerImg.x = bgBanner.x + (bgBanner.width - bannerImg.width) / 2;
			bannerImg.y = bgBanner.y + 12;
		}
		bannerImg.antialiasing = m.icon.antialiasing;
		bannerImg.visible = true;

		// Logo (logo.png) replaces the mod-name text when present.
		if (m.logoPath != null) {
			if (m.logoGraphic == null)
				m.logoGraphic = Paths.cacheBitmap(m.logoPath, #if mobile mobile.backend.AssetUtil.getBitmap(m.logoPath) #else BitmapData.fromFile(m.logoPath) #end);
			modLogo.loadGraphic(m.logoGraphic);
			var sc = Math.min(64 / modLogo.frameHeight, (bgBanner.width - 36) / modLogo.frameWidth);
			modLogo.setGraphicSize(Std.int(modLogo.frameWidth * sc), Std.int(modLogo.frameHeight * sc));
			modLogo.updateHitbox();
			modLogo.x = bgBanner.x + 18;
			modLogo.y = bgBanner.y + bgBanner.height - modLogo.height - 12;
			modLogo.visible = true;
			modName.text = '';
		} else {
			modLogo.visible = false;
			if (modName.scaleX != 0.9)
				modName.setScale(0.9);
			modName.text = m.name;
			var newScale = Math.min((bgBanner.width - 40) / (modName.width / 0.9), 0.9);
			modName.setScale(newScale);
			modName.x = bgBanner.x + 18;
			modName.y = bgBanner.y + bgBanner.height - modName.height - 14;
		}

		// Content sections, reflowed top-down; empty Features/Changelog are hidden.
		var cy:Float = contentTopY;
		descHeader.visible = descTxt.visible = true;
		descHeader.y = cy;
		cy += 28;
		descTxt.text = trimTo(m.desc, 320);
		descTxt.y = cy;
		cy += descTxt.height + 16;

		var hasFeat = m.features != null && m.features.length > 0;
		featHeader.visible = featTxt.visible = hasFeat;
		if (hasFeat) {
			featHeader.y = cy;
			cy += 28;
			featTxt.text = trimTo(m.features, 260);
			featTxt.y = cy;
			cy += featTxt.height + 16;
		}

		var hasCl = m.changelog != null && m.changelog.length > 0;
		clHeader.visible = clTxt.visible = hasCl;
		if (hasCl) {
			clHeader.y = cy;
			cy += 28;
			clTxt.text = trimTo(m.changelog, 360);
			clTxt.y = cy;
		}
		modRestartText.visible = m.mustRestart;

		var lockedGlobal:Bool = Mods.isRequiredGlobalMod(m.folder);
		var enabled = lockedGlobal || !modsList.disabled.contains(m.folder);
		enableBtn.setText(lockedGlobal
			? Language.getPhrase('states.mods_menu.buttons.enabled', Language.getPhrase('enabled_button', 'ENABLED'))
			: (enabled
				? Language.getPhrase('states.mods_menu.buttons.disable', Language.getPhrase('disable_button', 'DISABLE'))
				: Language.getPhrase('states.mods_menu.buttons.enable', Language.getPhrase('enable_button', 'ENABLE'))));
		enableBtn.enabled = !lockedGlobal;
		settingsBtn.enabled = (m.settings != null && m.settings.length > 0);
		var launched = isLaunchedMod(m.folder);
		launchBtn.setText(launched
			? Language.getPhrase('states.mods_menu.buttons.unlaunch', 'UNLAUNCH')
			: Language.getPhrase('states.mods_menu.buttons.launch', Language.getPhrase('launch_button', 'LAUNCH')));
		var launchColor:FlxColor = launched ? FlxColor.RED : FlxColor.GREEN;
		launchBtn.focusChangeCallback = function(f) if (!f)
			launchBtn.bg.color = launchColor;
		launchBtn.enabled = enabled && (m.launchable || launched);
		if (!launchBtn.onFocus)
			launchBtn.bg.color = launchColor;

		updateLaunchStatus(m, enabled);
	}

	function updateLaunchStatus(m:ModItem, enabled:Bool) {
		#if HSCRIPT_ALLOWED
		if (isLaunchedMod(m.folder)) {
			launchStatus.text = Language.getPhrase('states.mods_menu.status.launched', '> Launched - press ENTER to Unlaunch');
			launchStatus.color = 0xFF66FF66;
		} else if (!enabled) {
			launchStatus.text = Language.getPhrase('states.mods_menu.status.disabled', 'Disabled - enable to launch');
			launchStatus.color = FlxColor.GRAY;
		} else if (m.launchable) {
			launchStatus.text = Language.getPhrase('states.mods_menu.status.launch', '> Press ENTER to Launch');
			launchStatus.color = 0xFF66FF66;
		} else {
			launchStatus.text = Language.getPhrase('states.mods_menu.status.no_launchable_states', 'No launchable states');
			launchStatus.color = FlxColor.GRAY;
		}
		#else
		launchStatus.text = '';
		#end
	}

	inline function trimTo(s:String, n:Int):String
		return (s != null && s.length > n) ? s.substr(0, n) + '...' : (s != null ? s : '');

	// ───────────────────────────────────────────────────── actions ──
	function launchSelected() {
		#if (HSCRIPT_ALLOWED && MODS_ALLOWED)
		var m = currentMod();
		if (m == null)
			return;
		if (isLaunchedMod(m.folder)) {
			FlxG.sound.play(Paths.sound('cancelMenu'));
			scripting.ScriptedStates.exitToEngine();
			return;
		}
		if (modsList.disabled.contains(m.folder) || !Mods.isLaunchable(m.folder)) {
			FlxG.sound.play(Paths.sound('cancelMenu'));
			return;
		}
		saveTxt();
		FlxG.sound.play(Paths.sound('confirmMenu'));
		persistentUpdate = false;
		FlxG.mouse.visible = false;
		FlxG.autoPause = ClientPrefs.data.autoPause;
		if (!scripting.ScriptedStates.launchMod(m.folder))
			MusicBeatState.switchState(MainMenuStateSelector.create());
		#else
		FlxG.sound.play(Paths.sound('cancelMenu'));
		#end
	}

	function toggleSelected() {
		var m = currentMod();
		if (m == null)
			return;
		var mod = m.folder;
		if (Mods.isRequiredGlobalMod(mod)) {
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.6);
			launchStatus.text = Language.getPhrase('states.mods_menu.status.base_game_global', 'Base game is always loaded globally');
			launchStatus.color = 0xFF66FF66;
			return;
		}

		if (!modsList.disabled.contains(mod)) {
			modsList.enabled.remove(mod);
			modsList.disabled.push(mod);
		} else {
			#if MODS_ALLOWED
			if (ClientPrefs.data.modSecure && backend.ModSecurity.hasFindings(mod)) {
				FlxG.sound.play(Paths.sound('confirmMenu'), 0.6);
				launchStatus.text = Language.getPhrase('states.mods_menu.status.sensitive_scripts',
					'Sensitive scripts detected - choose TRUST to enable');
				launchStatus.color = FlxColor.YELLOW;
				openSubState(new substates.ModSecuritySubstate([mod], function(folder:String, allowed:Bool) {
					if (allowed)
					{
						enableModAfterTrust(folder, m);
					}
					else
					{
						launchStatus.text = Language.getPhrase('states.mods_menu.status.activation_denied',
							'Activation denied - mod stayed disabled');
						launchStatus.color = 0xFFFF6666;
						applyView();
					}
				}, true));
				return;
			}
			#end
			modsList.disabled.remove(mod);
			modsList.enabled.push(mod);
		}
		if (m.mustRestart)
			waitingToRestart = true;
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		applyView();
	}

	function enableModAfterTrust(folder:String, item:ModItem):Void {
		if (folder == null || modsList == null)
			return;
		modsList.disabled.remove(folder);
		if (!modsList.enabled.contains(folder))
			modsList.enabled.push(folder);
		if (item != null && item.mustRestart)
			waitingToRestart = true;
		launchStatus.text = Language.getPhrase('states.mods_menu.status.trusted', 'Trusted - mod enabled');
		launchStatus.color = 0xFF66FF66;
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		applyView();
	}

	function openSelectedSettings() {
		var m = currentMod();
		if (m != null && m.settings != null && m.settings.length > 0)
			openSubState(new ModSettingsSubState(m.settings, m.folder, m.name));
		else
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.6);
	}

	function openSelectedSecurity() {
		var m = currentMod();
		if (m == null)
			return;
		// Reachable per-pack regardless of findings: lets users proactively
		// trust/block a mod's scripts. Only the master toggle gates it.
		if (!ClientPrefs.data.modSecure) {
			FlxG.sound.play(Paths.sound('cancelMenu'), 0.6);
			launchStatus.text = Language.getPhrase('states.mods_menu.status.security_disabled',
				'Mod Security is disabled (enable it in Options)');
			launchStatus.color = FlxColor.YELLOW;
			return;
		}
		FlxG.sound.play(Paths.sound('confirmMenu'), 0.6);
		openSubState(new substates.ModSecuritySubstate([m.folder]));
	}

	// Bulk toggle over the current view: if anything visible is disabled, enable
	// all; otherwise disable all. Composes with filters/search (e.g. filter to
	// DISABLED then bulk-enable). Restart-flagging mirrors toggleSelected.
	function toggleAll() {
		if (view.length < 1)
			return;

		var anyDisabled:Bool = false;
		for (item in view)
			if (modsList.disabled.contains(item.folder)) {
				anyDisabled = true;
				break;
			}

		for (item in view) {
			var mod = item.folder;
			if (Mods.isRequiredGlobalMod(mod))
				continue;

			var isDisabled = modsList.disabled.contains(mod);
			if (anyDisabled && isDisabled) {
				#if MODS_ALLOWED
				if (ClientPrefs.data.modSecure && backend.ModSecurity.hasFindings(mod))
					continue;
				#end
				modsList.disabled.remove(mod);
				modsList.enabled.push(mod);
				if (item.mustRestart)
					waitingToRestart = true;
			} else if (!anyDisabled && !isDisabled) {
				modsList.enabled.remove(mod);
				modsList.disabled.push(mod);
				if (item.mustRestart)
					waitingToRestart = true;
			}
		}
		#if MODS_ALLOWED
		if (anyDisabled && ClientPrefs.data.modSecure) {
			var risky:Array<String> = [];
			for (item in view)
				if (modsList.disabled.contains(item.folder) && backend.ModSecurity.hasFindings(item.folder))
					risky.push(item.folder);
			if (risky.length > 0) {
				openSubState(new substates.ModSecuritySubstate(risky, function(folder:String, allowed:Bool) {
					if (allowed) {
						var item:ModItem = null;
						for (candidate in view)
							if (candidate.folder == folder) {
								item = candidate;
								break;
							}
						enableModAfterTrust(folder, item);
					}
				}, true));
			}
		}
		#end
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		applyView();
	}

	function cycleFilter() {
		filterMode = (filterMode + 1) % FILTER_KEYS.length;
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		applyView();
	}

	function beginSearch() {
		searching = true;
		searchTxt.text = searchText(true);
		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		#if android
		mobile.backend.SoftKeyboard.open(searchType, searchBackspace, endSearch);
		#end
	}

	function endSearch() {
		searching = false;
		searchTxt.text = searchText();
		#if android mobile.backend.SoftKeyboard.close(); #end
	}

	#if android
	function searchType(input:String) {
		query += input.toLowerCase();
		searchTxt.text = searchText(true);
		applyView();
	}

	function searchBackspace() {
		if (query.length > 0) {
			query = query.substr(0, query.length - 1);
			searchTxt.text = searchText(true);
			applyView();
		}
	}
	#end

	function handleSearchInput() {
		var k:Int = FlxG.keys.firstJustPressed();
		if (k <= 0)
			return;
		if (k == 13 || k == 27) { // enter / escape
			endSearch();
			FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
			return;
		}
		if (k == 8) // backspace
			query = query.length > 0 ? query.substr(0, query.length - 1) : '';
		else if (k == 32)
			query += ' ';
		else if ((k >= 65 && k <= 90) || (k >= 48 && k <= 57))
			query += String.fromCharCode(k).toLowerCase();
		else
			return;

		searchTxt.text = searchText(true);
		applyView();
	}

	function moveSelected(dir:Int) {
		var m = currentMod();
		if (m == null)
			return;
		var from = modsList.all.indexOf(m.folder);
		var to = from + dir;
		if (to < 0)
			to = modsList.all.length - 1;
		else if (to >= modsList.all.length)
			to = 0;
		if (to == from)
			return;

		var other = modsGroup.members[to];
		if (m.mustRestart || (other != null && other.mustRestart))
			waitingToRestart = true;

		modsGroup.remove(m, true);
		modsList.all.remove(m.folder);
		modsGroup.insert(to, m);
		modsList.all.insert(to, m.folder);

		FlxG.sound.play(Paths.sound('scrollMenu'), 0.6);
		applyView();
	}

	function reload() {
		saveTxt();
		FlxG.autoPause = ClientPrefs.data.autoPause;
		FlxTransitionableState.skipNextTransIn = true;
		FlxTransitionableState.skipNextTransOut = true;
		var m = currentMod();
		MusicBeatState.switchState(backend.ScriptableState.tryCreate('ModsMenuState', new ModsMenuState(m != null ? m.folder : null), [m != null ? m.folder : null]));
	}

	function exitMenu() {
		saveTxt();
		FlxG.sound.play(Paths.sound('cancelMenu'));
		if (waitingToRestart) {
			// A restart-required toggle only changes the enabled-mod list; it does
			// not launch the selected mod.  Clear any old launch marker before the
			// reset so InitialState always starts the regular engine flow instead of
			// resolving a stale scripted entry point.
			#if HSCRIPT_ALLOWED
			scripting.ScriptedStates.clearLaunchedModContext();
			#elseif MODS_ALLOWED
			Mods.launchedMod = null;
			Mods.currentModDirectory = '';
			if (FlxG.save != null && FlxG.save.data != null) {
				FlxG.save.data.launchedMod = null;
				FlxG.save.flush();
			}
			Mods.pushGlobalMods();
			Mods.resetWindowBrand();
			#end
			TitleState.initialized = false;
			TitleState.closedState = false;
			if (FlxG.sound.music != null)
				FlxG.sound.music.fadeOut(0.3);
			if (FreeplayState.vocals != null) {
				FreeplayState.vocals.fadeOut(0.3);
				FreeplayState.vocals = null;
			}
			// Do not use FlxG.resetGame here: it may recreate the previous state.
			// A restart-required mod-list change must always re-enter the engine
			// bootstrap after its launch context was cleared.
			FlxG.camera.fade(FlxColor.BLACK, 0.5, false, function() FlxG.switchState(() -> new InitState.InitialState()), false);
		} else {
			MusicBeatState.switchState(backend.MenuReturnState.takeModsReturn());
		}

		persistentUpdate = false;
		FlxG.autoPause = ClientPrefs.data.autoPause;
		FlxG.mouse.visible = false;
	}

	function saveTxt() {
		Mods.saveList(modsList);
		Mods.parseList();
		Mods.loadTopMod();
	}
}

class ModItem extends FlxSpriteGroup {
	public var selectBg:FlxSprite;
	public var icon:FlxSprite;
	public var text:FlxText;
	public var totalFrames:Int = 0;
	var iconLoaded:Bool = false;

	// options
	public var name:String = '';
	public var desc:String = '';
	public var iconFps:Int = 10;
	public var bgColor:FlxColor = 0xFF665AFF;
	public var pack:Dynamic = null;
	public var folder:String = 'unknownMod';
	public var mustRestart:Bool = false;
	public var settings:Array<Dynamic> = null;

	// Mod-browser content. Banner = banner.png (else the animated pack icon).
	// Features = features.txt or pack.json "features". Changelog = changelog.txt
	// or pack.json "changelog". All optional with graceful fallbacks.
	public var bannerPath:String = null;
	public var bannerGraphic:FlxGraphic = null;
	public var logoPath:String = null; // logo.png, shown instead of the name text
	public var logoGraphic:FlxGraphic = null;
	public var features:String = '';
	public var changelog:String = '';
	public var launchable:Bool = false;

	public function new(folder:String) {
		super();

		this.folder = folder;
		name = Language.getPhrase('states.mods_menu.unknown_mod', 'Unknown Mod');
		desc = Language.getPhrase('states.mods_menu.no_description', 'No description provided.');
		pack = Mods.getPack(folder);

		var path:String = Mods.resolveModPath(folder, 'data/settings.json');
		if (path != null && FileSystem.exists(path)) {
			try {
				settings = cast jsonmod.Json.parse(File.getContent(path));
			} catch (e:Dynamic) {
				var errorTitle = Language.getPhrase('states.mods_menu.settings_error.title', 'Mod name: {1}', [Mods.currentModDirectory]);
				var errorMsg = Language.getPhrase('states.mods_menu.settings_error.message', 'An error occurred: {1}', [e]);
				CoolUtil.showPopUp(errorMsg, errorTitle);
				trace('$errorTitle - $errorMsg');
			}
		}

		// Fixed card size keeps multiline mod names from expanding into the
		// following row. The 10px gap comes from ModsMenuState.rowH.
		selectBg = new FlxSprite().makeGraphic(318, 82, FlxColor.WHITE);
		selectBg.alpha = 0.8;
		selectBg.visible = false;
		add(selectBg);

		icon = new FlxSprite(5, 5);
		icon.antialiasing = ClientPrefs.data.antialiasing;
		add(icon);

		text = new FlxText(95, 38, 230, "", 16);
		text.setFormat(Paths.font("vcr.ttf"), 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		text.borderSize = 2;
		text.y -= Std.int(text.height / 2);
		add(text);

		this.name = folder;
		if (pack != null) {
			var packName:Dynamic = Reflect.field(pack, 'name');
			var packTitle:Dynamic = Reflect.field(pack, 'title');
			var packDescription:Dynamic = Reflect.field(pack, 'description');
			var packIconFps:Dynamic = Reflect.field(pack, 'iconFramerate');
			var packColor:Dynamic = Reflect.field(pack, 'color');
			var packRestart:Dynamic = Reflect.field(pack, 'restart');

			if (packName != null)
				this.name = Std.string(packName);
			if (packTitle != null)
				this.name = Std.string(packTitle);
			if (packDescription != null)
				this.desc = Std.string(packDescription);
			if (packIconFps != null)
				this.iconFps = Std.int(packIconFps);
			if (packColor != null) {
				var color:Array<Dynamic> = cast packColor;
				this.bgColor = FlxColor.fromRGB(color[0] != null ? color[0] : 170, color[1] != null ? color[1] : 0,
					color[2] != null ? color[2] : 255);
			}
			this.mustRestart = (packRestart == true);
		}
		text.text = this.name;

		// Banner: banner.png only; otherwise the detail panel uses the icon.
		var bannerFile:String = Paths.mods('$folder/banner.png');
		bannerPath = FileSystem.exists(bannerFile) ? bannerFile : null;

		// Logo: logo.png replaces the mod-name text in the banner if present.
		var logoFile:String = Paths.mods('$folder/logo.png');
		logoPath = FileSystem.exists(logoFile) ? logoFile : null;

		// Features: features.txt, else pack.json "features" (array or string).
		var featFile:String = Paths.mods('$folder/features.txt');
		if (FileSystem.exists(featFile))
			features = File.getContent(featFile);
		else if (pack != null && Reflect.field(pack, 'features') != null) {
			var packFeatures:Dynamic = Reflect.field(pack, 'features');
			features = (packFeatures is Array) ? (cast(packFeatures, Array<Dynamic>)).join('\n') : Std.string(packFeatures);
		}

		// Changelog: changelog.txt, else pack.json "changelog".
		var clFile:String = Paths.mods('$folder/changelog.txt');
		if (FileSystem.exists(clFile))
			changelog = File.getContent(clFile);
		else if (pack != null && Reflect.field(pack, 'changelog') != null) {
			var packChangelog:Dynamic = Reflect.field(pack, 'changelog');
			changelog = (packChangelog is Array) ? (cast(packChangelog, Array<Dynamic>)).join('\n') : Std.string(packChangelog);
		}

		#if HSCRIPT_ALLOWED
		launchable = Mods.isLaunchable(folder);
		#end

	}

	public function ensureIconLoaded():Void {
		if (iconLoaded) return;
		iconLoaded = true;
		var isPixel = false;
		var file:String = Paths.mods('$folder/pack.png');
		if (!FileSystem.exists(file)) {
			file = Paths.mods('$folder/pack-pixel.png');
			isPixel = true;
		}
		var bmp:BitmapData = null;
		if (FileSystem.exists(file))
			bmp = #if mobile mobile.backend.AssetUtil.getBitmap(file) #else BitmapData.fromFile(file) #end;
		if (bmp != null) {
			icon.loadGraphic(Paths.cacheBitmap(file, bmp), true, 150, 150);
			if (isPixel) icon.antialiasing = false;
			totalFrames = Math.floor(bmp.width / 150) * Math.floor(bmp.height / 150);
			icon.animation.add("icon", [for (i in 0...totalFrames) i], iconFps);
			icon.animation.play("icon");
		} else
			icon.loadGraphic(Paths.image('unknownMod'), true, 150, 150);
		icon.scale.set(0.5, 0.5);
		icon.updateHitbox();
	}

}

class MenuButton extends FlxSpriteGroup {
	public var bg:FlxSprite;
	public var textOn:Alphabet;
	public var textOff:Alphabet;
	public var icon:FlxSprite;
	public var onClick:Void->Void = null;
	public var enabled(default, set):Bool = true;

	public function new(x:Float, y:Float, width:Int, height:Int, ?text:String = null, ?img:FlxGraphic = null, onClick:Void->Void = null, animWidth:Int = 0,
			animHeight:Int = 0) {
		super(x, y);

		bg = FlxSpriteUtil.drawRoundRect(new FlxSprite().makeGraphic(width, height, FlxColor.TRANSPARENT), 0, 0, width, height, 15, 15, FlxColor.WHITE);
		bg.color = FlxColor.BLACK;
		add(bg);

		if (text != null) {
			textOn = new Alphabet(0, 0, "", false);
			textOn.setScale(0.6);
			textOn.text = text;
			textOn.alpha = 0.6;
			textOn.visible = false;
			centerOnBg(textOn);
			textOn.y -= 30;
			add(textOn);

			textOff = new Alphabet(0, 0, "", true);
			textOff.setScale(0.52);
			textOff.text = text;
			textOff.alpha = 0.6;
			centerOnBg(textOff);
			add(textOff);
		} else if (img != null) {
			icon = new FlxSprite();
			if (animWidth > 0 || animHeight > 0)
				icon.loadGraphic(img, true, animWidth, animHeight);
			else
				icon.loadGraphic(img);
			centerOnBg(icon);
			add(icon);
		}

		this.onClick = onClick;
		if (text != null) setText(text);
		setButtonVisibility(false);
	}

	// Updates a text button's label (used for the Enable/Disable toggle).
	// Unlike centerOnBg (which assumes a not-yet-added child), this runs after
	// the button is on screen, so it must centre against bg's WORLD position and
	// re-assert the label scale (set_text rebuilds the letters).
	public function setText(t:String) {
		if (textOff != null) {
			textOff.text = t;
			textOff.setScale(0.52);
			if (textOff.width > bg.width - 16)
				textOff.setScale(0.52 * (bg.width - 16) / textOff.width);
			textOff.x = bg.x + bg.width / 2 - textOff.width / 2;
			textOff.y = bg.y + bg.height / 2 - textOff.height / 2;
		}
		if (textOn != null) {
			textOn.text = t;
			textOn.setScale(0.6);
			if (textOn.width > bg.width - 16)
				textOn.setScale(0.6 * (bg.width - 16) / textOn.width);
			textOn.x = bg.x + bg.width / 2 - textOn.width / 2;
			textOn.y = bg.y + bg.height / 2 - textOn.height / 2 - 30;
		}
	}

	public var focusChangeCallback:Bool->Void = null;
	public var onFocus(default, set):Bool = false;
	public var ignoreCheck:Bool = false;

	private var _needACheck:Bool = false;

	override function update(elapsed:Float) {
		super.update(elapsed);

		if (!enabled) {
			onFocus = false;
			return;
		}

		#if !mobile
		if (!ignoreCheck
			&& !Controls.instance.controllerMode
			&& (FlxG.mouse.justPressed || FlxG.mouse.justMoved)
			&& FlxG.mouse.visible)
			onFocus = FlxG.mouse.overlaps(this);

		if (onFocus && onClick != null && FlxG.mouse.justPressed)
			onClick();
		#end

		if (_needACheck) {
			_needACheck = false;
			if (!Controls.instance.controllerMode)
				setButtonVisibility(FlxG.mouse.overlaps(this));
		}
	}

	function set_onFocus(newValue:Bool) {
		var lastFocus:Bool = onFocus;
		onFocus = newValue;
		if (onFocus != lastFocus && enabled)
			setButtonVisibility(onFocus);
		return newValue;
	}

	function set_enabled(newValue:Bool) {
		enabled = newValue;
		setButtonVisibility(false);
		alpha = enabled ? 1 : 0.4;

		_needACheck = enabled;
		return newValue;
	}

	public function setButtonVisibility(focusVal:Bool) {
		alpha = 1;
		bg.color = focusVal ? FlxColor.WHITE : FlxColor.BLACK;
		bg.alpha = focusVal ? 0.8 : 0.6;

		var focusAlpha = focusVal ? 1 : 0.6;
		if (textOn != null && textOff != null) {
			textOn.alpha = textOff.alpha = focusAlpha;
			textOn.visible = focusVal;
			textOff.visible = !focusVal;
		} else if (icon != null) {
			icon.alpha = focusAlpha;
			icon.color = focusVal ? FlxColor.BLACK : FlxColor.WHITE;
		}

		if (!enabled)
			alpha = 0.4;
		if (focusChangeCallback != null)
			focusChangeCallback(focusVal);
	}

	public function centerOnBg(spr:FlxSprite) {
		spr.x = bg.width / 2 - spr.width / 2;
		spr.y = bg.height / 2 - spr.height / 2;
	}
}
