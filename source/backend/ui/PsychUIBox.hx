package backend.ui;

typedef UIStyleData = {
	var bgColor:FlxColor;
	var textColor:FlxColor;
	var bgAlpha:Float;
}

class PsychUIBox extends FlxSpriteGroup {
	public static final CLICK_EVENT = "uibox_click";
	public static final MINIMIZE_EVENT = "uibox_minimize"; // called on both minimizing and maximizing
	public static final DRAG_EVENT = "uibox_drag";
	public static final DROP_EVENT = "uibox_drop";

	public var tabs(default, null):Array<PsychUITab> = [];

	public var selectedTab(default, set):PsychUITab = null;
	public var selectedIndex(default, set):Int = -1;
	public var selectedName(default, set):String = null;

	public var bg:FlxSprite;

	public var selectedStyle:UIStyleData = {
		bgColor: FlxColor.WHITE,
		textColor: FlxColor.BLACK,
		bgAlpha: 1
	};
	public var hoverStyle:UIStyleData = {
		bgColor: FlxColor.WHITE,
		textColor: FlxColor.BLACK,
		bgAlpha: 0.6
	};
	public var unselectedStyle:UIStyleData = {
		bgColor: FlxColor.BLACK,
		textColor: FlxColor.WHITE,
		bgAlpha: 0.6
	};

	public var canMove:Bool = true;
	public var canMinimize(default, set):Bool = true;
	public var isMinimized(default, set):Bool = false;
	public var minimizeOnFocusLost:Bool = false;
	public var redrawDropdown:Bool = true;

	public function new(x:Float, y:Float, width:Int, height:Int, tabs:Array<String> = null) {
		super(x, y);

		bg = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		bg.color = FlxColor.BLACK;
		bg.alpha = 0.6;
		add(bg);

		if (tabs != null) {
			for (tab in tabs) {
				var createdTab:PsychUITab = new PsychUITab(tab);
				this.tabs.push(createdTab);
				add(createdTab);
			}
		}

		resize(width, height);
		selectedIndex = 0;
		forceCheckNext = true;
	}

	var _draggingPos:FlxPoint = new FlxPoint();
	var _draggingPoint:FlxPoint = new FlxPoint();
	var _currentDragPoint:FlxPoint = new FlxPoint();
	var _pressedBox:Bool = false;
	var _draggingBox:Bool = false;
	var _lastTab:PsychUITab;
	var _lastClick:Float = 0;

	public var forceCheckNext:Bool = false;
	public var broadcastBoxEvents:Bool = true;

	override function update(elapsed:Float) {
		super.update(elapsed);

		_lastClick += elapsed;
		if (!FlxG.mouse.released && _draggingBox && canMove) {
			var newPoint:FlxPoint = FlxG.mouse.getViewPosition(camera, _currentDragPoint);
			setPosition(_draggingPos.x - (_draggingPoint.x - newPoint.x), _draggingPos.y - (_draggingPoint.y - newPoint.y));
		} else {
			var wasDragging:Bool = _draggingBox;
			_draggingBox = false;
			if (FlxG.mouse.released) {
				if (_pressedBox)
					forceCheckNext = true;
				_pressedBox = false;
			}
			if (wasDragging && broadcastBoxEvents)
				PsychUIEventHandler.event(DROP_EVENT, this);
		}

		for (tab in tabs) {
			tab.scrollFactor.set(scrollFactor.x, scrollFactor.y);
			tab.text.scrollFactor.set(scrollFactor.x, scrollFactor.y);
		}

		var _ignoreTabUpdate:Bool = false;
		if (forceCheckNext || FlxG.mouse.justMoved || FlxG.mouse.justPressed || FlxG.mouse.justReleased) {
			forceCheckNext = false;
			for (tab in tabs) {
				if (!PsychUIDropDownMenu.blocksPointerFor(this) && FlxG.mouse.overlaps(tab, camera)) {
					tab.color = hoverStyle.bgColor;
					tab.alpha = hoverStyle.bgAlpha;
					tab.text.color = hoverStyle.textColor;

					if (FlxG.mouse.justPressed)
						_pressedBox = true;

					if (!_draggingBox
						&& canMove
						&& _pressedBox
						&& FlxG.mouse.pressed
						&& (Math.abs(FlxG.mouse.deltaViewX) > 1 || Math.abs(FlxG.mouse.deltaViewY) > 1)) {
						_draggingPos.set(x, y);
						FlxG.mouse.getViewPosition(camera, _draggingPoint);
						_draggingBox = true;
						if (broadcastBoxEvents)
							PsychUIEventHandler.event(DRAG_EVENT, this);
					}

					if (FlxG.mouse.justReleased && canMinimize && _lastClick < 0.15 && selectedTab == tab && _lastTab == selectedTab) {
						_ignoreTabUpdate = true;
						isMinimized = !isMinimized;
						_lastClick = 0;
					}

					if (FlxG.mouse.justPressed) {
						if (selectedTab != tab) {
							isMinimized = false;
							_ignoreTabUpdate = true;
						}
						_lastTab = selectedTab;
						selectedTab = tab;
						_lastClick = 0;
						if (broadcastBoxEvents)
							PsychUIEventHandler.event(CLICK_EVENT, this);
					} else if (selectedTab != tab)
						continue;
				}

				var style:UIStyleData = (selectedTab == tab) ? selectedStyle : unselectedStyle;
				tab.color = style.bgColor;
				tab.alpha = style.bgAlpha;
				tab.text.color = style.textColor;
			}
		}

		if (_ignoreTabUpdate) {
			if (broadcastBoxEvents)
				PsychUIEventHandler.event(MINIMIZE_EVENT, this);
		} else if (selectedTab != null && !isMinimized)
			selectedTab.updateMenu(this, elapsed);

		if (minimizeOnFocusLost && FlxG.mouse.justPressed && !isMinimized && !PsychUIDropDownMenu.blocksPointerFor(this) && !FlxG.mouse.overlaps(bg, camera)) {
			isMinimized = true;
			if (broadcastBoxEvents)
				PsychUIEventHandler.event(MINIMIZE_EVENT, this);
		}
	}

	override function set_cameras(v:Array<FlxCamera>) {
		for (tab in tabs)
			tab.cameras = v;
		return super.set_cameras(v);
	}

	override function set_camera(v:FlxCamera) {
		for (tab in tabs)
			tab.camera = v;
		return super.set_camera(v);
	}

	override function draw() {
		super.draw();

		if (selectedTab != null && !isMinimized)
			selectedTab.drawMenu(this);
	}

	override function destroy() {
		tabs = null;
		selectedTab = null;
		super.destroy();
	}

	public function addTab(name:String) {
		var createdTab:PsychUITab = new PsychUITab(name);
		tabs.push(createdTab);
		add(createdTab);
		updateTabs();

		if (selectedTab == null)
			selectedTab = createdTab;
	}

	public var tabHeight:Int = 20;
	public var tabColumns:Int = 0;
	public var menuOffset(get, never):Int;
	function get_menuOffset():Int {
		var columns = tabColumns > 0 ? Std.int(Math.min(tabColumns, tabs.length)) : tabs.length;
		return columns > 0 ? Std.int(Math.ceil(tabs.length / columns)) * tabHeight : tabHeight;
	}

	public function updateTabs() {
		var columns = tabColumns > 0 ? Std.int(Math.min(tabColumns, tabs.length)) : tabs.length;
		if (columns <= 0) return;
		var wid:Int = Std.int(bg.width / columns);
		for (num => tab in tabs) {
			tab.x = x + wid * (num % columns);
			tab.y = y + tabHeight * Std.int(num / columns);
			tab.resize(wid, tabHeight);
			tab.cameras = cameras;
		}
	}

	var _originalHeight:Int = 0;

	public function resize(width:Int, height:Int) {
		_originalHeight = height;
		bg.setGraphicSize(width, height);
		bg.updateHitbox();
		updateTabs();
	}

	private function set_selectedTab(v:PsychUITab) {
		if (v != null) {
			@:bypassAccessor selectedName = v.name;
			@:bypassAccessor selectedIndex = tabs.indexOf(v);
		} else {
			@:bypassAccessor selectedName = null;
			@:bypassAccessor selectedIndex = -1;
		}
		return (selectedTab = v);
	}

	private function set_selectedName(v:String) {
		if (v == null || v.trim().length < 1)
			selectedTab = null;

		for (tab in tabs) {
			if (tab.name == v) {
				selectedTab = tab;
				return v;
			}
		}
		return null;
	}

	private function set_selectedIndex(v:Int) {
		v = Std.int(Math.max(Math.min(v, tabs.length - 1), -1));
		if (v > -1)
			selectedTab = tabs[v];
		else
			selectedTab = null;
		return v;
	}

	public function getTab(name:String) {
		for (tab in tabs)
			if (tab.name == name)
				return tab;

		return null;
	}

	function set_canMinimize(v:Bool) {
		isMinimized = false;
		return (canMinimize = v);
	}

	function set_isMinimized(v:Bool) {
		if (!v) {
			bg.scale.y = _originalHeight;
			bg.updateHitbox();
		} else {
			bg.scale.y = tabHeight + 20;
			bg.updateHitbox();
			selectedTab = null;
		}
		return (isMinimized = v);
	}
}
