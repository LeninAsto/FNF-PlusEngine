package backend.ui;

import flixel.FlxObject;
import flixel.input.keyboard.FlxKey;
import flixel.util.FlxDestroyUtil;
import objects.Cursor;
import objects.Cursor.CursorMode;
import flash.events.KeyboardEvent;
import lime.system.Clipboard;
import flixel.graphics.FlxGraphic;
import openfl.display.BitmapData;
import openfl.display.Shape;
import options.OptionsMenuTheme;
#if FLX_TOUCH
import flixel.input.touch.FlxTouch;
#end

enum abstract AccentCode(Int) from Int from UInt to Int to UInt {
	var NONE = -1;
	var GRAVE = 0;
	var ACUTE = 1;
	var CIRCUMFLEX = 2;
	var TILDE = 3;
}

enum abstract FilterMode(Int) from Int from UInt to Int to UInt {
	var NO_FILTER:Int = 0;
	var ONLY_ALPHA:Int = 1;
	var ONLY_NUMERIC:Int = 2;
	var ONLY_ALPHANUMERIC:Int = 3;
	var ONLY_HEXADECIMAL:Int = 4;
	var CUSTOM_FILTER:Int = 5;
}

enum abstract CaseMode(Int) from Int from UInt to Int to UInt {
	var ALL_CASES:Int = 0;
	var UPPER_CASE:Int = 1;
	var LOWER_CASE:Int = 2;
}

class PsychUIInputText extends FlxSpriteGroup {
	public static final CHANGE_EVENT = "inputtext_change";

	static final KEY_TILDE = 126;
	static final KEY_ACUTE = 180;
	static final fieldGraphics:Map<String, Array<FlxGraphic>> = [];

	public static var focusOn(default, set):PsychUIInputText = null;

	public var name:String;
	public var bg:FlxSprite;
	public var behindText:FlxSprite;
	public var selection:FlxSprite;
	public var textObj:FlxText;
	var normalFont:String;
	public var caret:FlxSprite;
	public var accentColor:FlxColor;
	var fieldSurface:FlxSprite;
	var focusOutline:FlxSprite;
	var surfaceGraphic:FlxGraphic;
	var outlineGraphic:FlxGraphic;
	var appearanceWidth:Int = 0;
	var appearanceHeight:Int = 0;
	public var onChange:String->String->Void;
	/** Dropdowns and other picker-style controls should not summon Android's keyboard. */
	public var showSoftKeyboardOnFocus:Bool = true;

	public var fieldWidth(default, set):Int = 0;
	public var maxLength(default, set):Int = 0;
	public var passwordMask(default, set):Bool = false;
	public var text(default, set):String = null;

	public var forceCase(default, set):CaseMode = ALL_CASES;
	public var filterMode(default, set):FilterMode = NO_FILTER;
	public var customFilterPattern(default, set):EReg;

	public var selectedFormat:FlxTextFormat = new FlxTextFormat(FlxColor.WHITE);
	static inline var CJK_START:Int = 0x3040;

	public function new(x:Float = 0, y:Float = 0, wid:Int = 100, ?text:String = '', size:Int = 8) {
		super(x, y);
		this.bg = new FlxSprite().makeGraphic(1, 1, FlxColor.BLACK);
		this.behindText = new FlxSprite(1, 1).makeGraphic(1, 1, FlxColor.WHITE);
		this.selection = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		this.textObj = new FlxText(5, 1, Math.max(1, wid - 10), '', size);
		normalFont = this.textObj.font;
		this.caret = new FlxSprite().makeGraphic(1, 1, FlxColor.WHITE);
		this.bg.alpha = 0;
		this.behindText.alpha = 0;
		this.fieldSurface = new FlxSprite().makeGraphic(1, 1, FlxColor.TRANSPARENT);
		this.focusOutline = new FlxSprite().makeGraphic(1, 1, FlxColor.TRANSPARENT);
		this.focusOutline.alpha = 0;
		this.accentColor = OptionsMenuTheme.current().accent;
		add(this.bg);
		add(this.behindText);
		add(this.fieldSurface);
		add(this.focusOutline);
		add(this.selection);
		add(this.textObj);
		add(this.caret);

		this.textObj.color = FlxColor.BLACK;
		this.textObj.textField.selectable = false;
		this.textObj.textField.wordWrap = false;
		this.textObj.textField.multiline = false;
		this.selection.color = FlxColor.BLUE;

		@:bypassAccessor fieldWidth = wid;
		setGraphicSize(wid + 2, this.textObj.height + 2);
		updateHitbox();
		updateFieldAppearance(0);
		this.text = text;

		FlxG.stage.addEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		var window = lime.app.Application.current.window;
		if (window != null)
			window.onTextInput.add(onTextInput);
	}

	public var selectIndex:Int = -1;
	public var caretIndex(default, set):Int = -1;

	var _caretTime:Float = 0;

	var _nextAccent:AccentCode = NONE;

	public var inInsertMode:Bool = false;

	// Tracks Caps Lock toggle state.
	static var _capsLockState:Bool = false;
	static var _capsLockKnown:Bool = false;

	function onKeyDown(e:KeyboardEvent) {
		if (focusOn != this)
			return;

		var keyCode:Int = e.keyCode;
		var charCode:Int = e.charCode;
		var flxKey:FlxKey = cast keyCode;

		// "I HATE THIS, WHY"
		// Calibrate caps lock state from letter keypresses. openfl already applies
		// `shift XOR capsLock` when computing charCode for A-Z, so we can derive
		// caps lock by comparing the resulting case against shift state.
		if (keyCode >= (FlxKey.A : Int) && keyCode <= (FlxKey.Z : Int) && charCode > 0) {
			var isUpper:Bool = (charCode >= 0x41 && charCode <= 0x5A);
			_capsLockState = (isUpper != e.shiftKey);
			_capsLockKnown = true;
		} else if (flxKey == CAPSLOCK) {
			_capsLockState = !_capsLockState;
			_capsLockKnown = true;
		}

		// Fix missing cedilla.
		// fall back to shift-only behavior when caps state is still unknown.
		switch (keyCode) {
			case 231: // ç and Ç
				var uppercase:Bool = _capsLockKnown ? (e.shiftKey != _capsLockState) : e.shiftKey;
				charCode = uppercase ? 0xC7 : 0xE7;
		}

		// Control key actions
		if (e.controlKey) {
			switch (flxKey) {
				case A: // select all text
					selectIndex = Std.int(Math.min(0, text.length - 1));
					caretIndex = text.length;

				case X, C: // cut/copy selected text to clipboard
					if (caretIndex >= 0 && selectIndex >= 0 && caretIndex != selectIndex) {
						Clipboard.text = text.substring(caretIndex, selectIndex);
						if (flxKey == X)
							deleteSelection();
					}

				case V: // paste from clipboard
					if (Clipboard.text == null)
						return;

					if (selectIndex > -1 && selectIndex != caretIndex)
						deleteSelection();

					var lastText = text;
					text = text.substring(0, caretIndex) + Clipboard.text + text.substring(caretIndex);
					caretIndex += Clipboard.text.length;
					if (onChange != null)
						onChange(lastText, text);
					if (broadcastInputTextEvent)
						PsychUIEventHandler.event(CHANGE_EVENT, this);

				case BACKSPACE:
					if (selectIndex < 0 || selectIndex == caretIndex) {
						var lastText = text;
						var deletedText:String = text.substr(0, Std.int(Math.max(0, caretIndex - 1)));
						var space:Int = deletedText.lastIndexOf(' ');
						if (space > -1 && space != caretIndex - 1) {
							var start:String = deletedText.substring(0, space + 1);
							var end:String = text.substring(caretIndex);
							caretIndex -= Std.int(Math.max(0, text.length - (start.length + end.length)));
							text = start + end;
						} else {
							text = text.substring(caretIndex);
							caretIndex = 0;
						}
						selectIndex = -1;
						if (onChange != null)
							onChange(lastText, text);
						if (broadcastInputTextEvent)
							PsychUIEventHandler.event(CHANGE_EVENT, this);
					} else
						deleteSelection();

				case DELETE:
					if (selectIndex < 0 || selectIndex == caretIndex) {
						// This is| a test
						// This is test
						var deletedText:String = text.substring(caretIndex);
						var spc:Int = 0;
						var space:Int = deletedText.indexOf(' ');
						while (deletedText.substr(spc, 1) == ' ') {
							spc++;
							space = deletedText.substr(spc).indexOf(' ');
						}

						var lastText = text;
						if (space > -1) {
							text = text.substr(0, caretIndex) + text.substring(caretIndex + space + spc);
						} else
							text = text.substr(0, caretIndex);
						if (onChange != null)
							onChange(lastText, text);
						if (broadcastInputTextEvent)
							PsychUIEventHandler.event(CHANGE_EVENT, this);
					} else
						deleteSelection();

				case LEFT:
					if (caretIndex > 0) {
						do {
							caretIndex--;
							var a:String = text.substr(caretIndex - 1, 1);
							var b:String = text.substr(caretIndex, 1);
							if (a == ' ' && b != ' ')
								break;
						} while (caretIndex > 0);
					}

				case RIGHT:
					if (caretIndex < text.length) {
						do {
							caretIndex++;
							var a:String = text.substr(caretIndex - 1, 1);
							var b:String = text.substr(caretIndex, 1);
							if (a != ' ' && b == ' ')
								break;
						} while (caretIndex < text.length);
					}

				default:
			}
			updateCaret();
			return;
		}

		static final ignored:Array<FlxKey> = [SHIFT, CONTROL, ESCAPE, CAPSLOCK];
		if (ignored.contains(flxKey))
			return;

		var lastAccent = _nextAccent;
		switch (keyCode) {
			case KEY_TILDE:
				_nextAccent = !e.shiftKey ? TILDE : CIRCUMFLEX;
				if (lastAccent == NONE)
					return;
			case KEY_ACUTE:
				_nextAccent = !e.shiftKey ? ACUTE : GRAVE;
				if (lastAccent == NONE)
					return;
			default:
				lastAccent = NONE;
		}

		switch (flxKey) {
			case LEFT: // move caret to left
				if (!FlxG.keys.pressed.SHIFT)
					selectIndex = -1;
				else if (selectIndex == -1)
					selectIndex = caretIndex;
				caretIndex = Std.int(Math.max(0, caretIndex - 1));

			case RIGHT: // move caret to right
				if (!FlxG.keys.pressed.SHIFT)
					selectIndex = -1;
				else if (selectIndex == -1)
					selectIndex = caretIndex;
				caretIndex = Std.int(Math.min(text.length, caretIndex + 1));

			case HOME: // move caret to the begin
				if (!FlxG.keys.pressed.SHIFT)
					selectIndex = -1;
				else if (selectIndex == -1)
					selectIndex = caretIndex;
				caretIndex = 0;

			case END: // move caret to the end
				if (!FlxG.keys.pressed.SHIFT)
					selectIndex = -1;
				else if (selectIndex == -1)
					selectIndex = caretIndex;
				caretIndex = text.length;

			case INSERT: // change to insert mode
				inInsertMode = !inInsertMode;

			case BACKSPACE: // Delete letter to the left of caret
				if (caretIndex <= 0)
					return;

				if (selectIndex > -1 && selectIndex != caretIndex)
					deleteSelection();
				else {
					// "I HATE THIS JUST AS MUCH"
					var lastText = text;
					var newText:String = text.substring(0, caretIndex - 1) + text.substring(caretIndex);
					// Move the caret BEFORE reassigning text. set_text rebuilds
					// _boundaries and calls updateCaret(); if caretIndex still
					// pointed past the new (shorter) end, that updateCaret would
					// clamp it down to textLen, and the subsequent caretIndex--
					// would then drop one position too many -- the visible
					// "caret jumped one letter behind" bug. @:bypassAccessor
					// avoids a redundant updateCaret pass from the setter.
					@:bypassAccessor caretIndex = caretIndex - 1;
					text = newText;
					if (onChange != null)
						onChange(lastText, text);
					if (broadcastInputTextEvent)
						PsychUIEventHandler.event(CHANGE_EVENT, this);
				}
				_nextAccent = NONE;

			case DELETE: // Delete letter to the right of caret
				if (selectIndex > -1 && selectIndex != caretIndex) {
					deleteSelection();
					updateCaret();
					return;
				}

				if (caretIndex >= text.length)
					return;

				var lastText = text;
				if (caretIndex < 1)
					text = text.substr(1);
				else
					text = text.substring(0, caretIndex) + text.substring(caretIndex + 1);

				if (caretIndex >= text.length)
					caretIndex = text.length;

				if (onChange != null)
					onChange(lastText, text);
				if (broadcastInputTextEvent)
					PsychUIEventHandler.event(CHANGE_EVENT, this);

			case SPACE: // space or last accent pressed
				if (_nextAccent != NONE)
					_typeLetter(getAccentCharCode(_nextAccent));
				else
					_typeLetter(charCode);
				_nextAccent = NONE;

			case A, O: // these support all accents
				var grave:Int = 0x0;
				var capital:Int = 0x0;
				switch (flxKey) {
					case A:
						grave = 0xC0;
						capital = 0x41;
					case O:
						grave = 0xD2;
						capital = 0x4f;
					default:
				}
				if (_nextAccent != NONE)
					charCode += grave - capital + _nextAccent;

				_typeLetter(charCode);
				_nextAccent = NONE;

			case E, I, U: // these support grave, acute and circumflex
				var grave:Int = 0x0;
				var capital:Int = 0x0;
				switch (flxKey) {
					case E:
						grave = 0xC8;
						capital = 0x45;
					case I:
						grave = 0xCC;
						capital = 0x49;
					case U:
						grave = 0xD9;
						capital = 0x55;
					default:
				}
				if (_nextAccent == GRAVE || _nextAccent == ACUTE || _nextAccent == CIRCUMFLEX) // Supported accents
					charCode += grave - capital + _nextAccent;
				else if (_nextAccent == TILDE) // Unsupported accent
					_typeLetter(getAccentCharCode(_nextAccent));

				_typeLetter(charCode);
				_nextAccent = NONE;

			case N: // it only supports tilde
				if (_nextAccent == TILDE)
					charCode += 0xD1 - 0x4E;
				else
					_typeLetter(getAccentCharCode(_nextAccent));

				_typeLetter(charCode);
				_nextAccent = NONE;

			case ESCAPE:
				focusOn = null;

			case ENTER:
				onPressEnter(e);

			default:
				if (charCode < 1)
					if ((charCode = getAccentCharCode(_nextAccent)) < 1)
						return;

				if (lastAccent != NONE)
					_typeLetter(getAccentCharCode(lastAccent));
				else if (_nextAccent != NONE)
					_typeLetter(getAccentCharCode(_nextAccent));
				_typeLetter(charCode);
				_nextAccent = NONE;
		}
		updateCaret();
	}

	public dynamic function onPressEnter(e:KeyboardEvent)
		focusOn = null;

	public var unfocus:Void->Void;

	public static function set_focusOn(v:PsychUIInputText) {
		final previous = focusOn;
		if (previous != null && previous != v && previous.exists) {
			if (previous.unfocus != null)
				previous.unfocus();
			// An unfocus callback may remove or destroy its control. Do not touch
			// cursor data after that point unless the input is still usable.
			if (previous.exists && previous._boundaries != null)
				previous.resetCaret();
			if (previous.exists)
				previous.setTextInput(false);
		}
		focusOn = v;
		if (v != null && v.showSoftKeyboardOnFocus)
			v.setTextInput(true);
		return v;
	}

	function onTextInput(input:String):Void
	{
		if (focusOn != this || input == null || input.length < 1)
			return;

		// IME commits for Korean, Japanese and Chinese arrive here, often with
		// charCode == 0 on KEY_DOWN. Windows AltGr also emits text here for
		// characters such as | and \\, after KEY_DOWN has already consumed Ctrl.
		var needsNativeInput:Bool = FlxG.keys.pressed.CONTROL || FlxG.keys.pressed.ALT;
		for (i in 0...input.length)
			if (input.charCodeAt(i) >= CJK_START)
			{
				needsNativeInput = true;
				break;
			}
		if (!needsNativeInput)
			return;

		for (i in 0...input.length)
			_typeLetter(input.charCodeAt(i));
		updateCaret();
	}

	function setTextInput(show:Bool):Void {
		var window = lime.app.Application.current.window;
		if (window == null)
			return;
		window.textInputEnabled = show;
	}

	function setCaretFromPointerScreenX(pointerScreenX:Float):Void {
		caretIndex = 0;
		var lastBound:Float = 0;
		var textObjX:Float = textObj.getScreenPosition(camera).x;
		var txtX:Float = textObjX - textObj.textField.scrollH;

		for (i => bound in _boundaries) {
			if (pointerScreenX >= txtX + (bound - lastBound) / 2) {
				caretIndex = i + 1;
				txtX += bound - lastBound;
				lastBound = bound;
			} else
				break;
		}
		updateCaret();
	}

	override function update(elapsed:Float) {
		super.update(elapsed);
		if (PsychUIDropDownMenu.blocksPointerFor(this)) {
			updateFieldAppearance(elapsed);
			return;
		}

		#if FLX_TOUCH
		var touchedThisFrame:Bool = false;
		for (touch in FlxG.touches.list) {
			if (touch == null || !touch.justPressed)
				continue;
			if (!touch.overlaps(behindText, camera))
				continue;

			touchedThisFrame = true;
			if (!FlxG.keys.pressed.SHIFT)
				selectIndex = -1;
			else if (selectIndex == -1)
				selectIndex = caretIndex;
			focusOn = this;
			setCaretFromPointerScreenX(backend.PointerCompat.legacyScreenPosition(touch, camera).x);
			break;
		}

		if (!touchedThisFrame) {
		#end
		if (FlxG.mouse.visible && FlxG.mouse.overlaps(behindText, camera))
			Cursor.requestMode(CursorMode.Text);
		if (FlxG.mouse.justPressed) {
			if (FlxG.mouse.overlaps(behindText, camera)) {
				if (!FlxG.keys.pressed.SHIFT)
					selectIndex = -1;
				else if (selectIndex == -1)
					selectIndex = caretIndex;
				focusOn = this;
				setCaretFromPointerScreenX(backend.PointerCompat.legacyScreenPosition(FlxG.mouse, camera).x);
			} else if (focusOn == this)
				focusOn = null;
		}
		#if FLX_TOUCH
		}
		#end

		if (focusOn == this) {
			_caretTime = (_caretTime + elapsed) % 1;
			if (textObj != null && textObj.exists) {
				var drewSelection:Bool = false;
				if (selection != null && selection.exists) {
					if (selectIndex != -1 && selectIndex != caretIndex) {
						selection.visible = true;
						drewSelection = true;
					} else
						selection.visible = false;
				}

				if (caret != null && caret.exists) {
					if (!drewSelection && _caretTime < 0.5 && caret.x >= textObj.x) {
						caret.visible = true;
						caret.color = textObj.color;
					} else
						caret.visible = false;
				}
			}
		} else {
			_caretTime = 0;
			inInsertMode = false;
			if (selection != null && selection.exists)
				selection.visible = false;
			if (caret != null && caret.exists)
				caret.visible = false;
		}
		updateFieldAppearance(elapsed);
	}

	function updateFieldAppearance(elapsed:Float):Void {
		var fieldWidth = Std.int(Math.max(2, Math.round(behindText.width + 2)));
		var fieldHeight = Std.int(Math.max(2, Math.round(behindText.height + 2)));
		if (appearanceWidth != fieldWidth || appearanceHeight != fieldHeight
			|| surfaceGraphic == null || surfaceGraphic.isDestroyed || outlineGraphic == null || outlineGraphic.isDestroyed) {
			appearanceWidth = fieldWidth;
			appearanceHeight = fieldHeight;
			var graphics = getFieldGraphics(fieldWidth, fieldHeight);
			surfaceGraphic = graphics[0];
			outlineGraphic = graphics[1];
			fieldSurface.loadGraphic(surfaceGraphic);
			focusOutline.loadGraphic(outlineGraphic);
			fieldSurface.scale.set(1, 1);
			focusOutline.scale.set(1, 1);
			fieldSurface.updateHitbox();
			focusOutline.updateHitbox();
		}
		fieldSurface.setPosition(behindText.x - 1, behindText.y - 1);
		focusOutline.setPosition(fieldSurface.x, fieldSurface.y);
		focusOutline.color = accentColor;
		var hovered = FlxG.mouse.visible && FlxG.mouse.overlaps(behindText, camera);
		var target:Float = focusOn == this ? 1 : (hovered ? 0.3 : 0);
		if (focusOutline.alpha < target)
			focusOutline.alpha = Math.min(target, focusOutline.alpha + elapsed * 8);
		else if (focusOutline.alpha > target)
			focusOutline.alpha = Math.max(target, focusOutline.alpha - elapsed * 8);
	}

	public static function getFieldGraphics(width:Int, height:Int):Array<FlxGraphic> {
		var key = width + 'x' + height;
		var cached = fieldGraphics.get(key);
		if (cached != null && cached[0] != null && !cached[0].isDestroyed && cached[1] != null && !cached[1].isDestroyed)
			return cached;

		var radius = Math.min(3, height / 2);
		var shape = new Shape();
		shape.graphics.lineStyle(1, 0x79747E);
		shape.graphics.beginFill(0xF7F4FA);
		shape.graphics.drawRoundRect(0.5, 0.5, width - 1, height - 1, radius * 2 - 1, radius * 2 - 1);
		shape.graphics.endFill();
		var surface = new BitmapData(width, height, true, 0);
		surface.draw(shape, null, null, null, null, true);

		shape.graphics.clear();
		shape.graphics.lineStyle(2, 0xFFFFFF);
		shape.graphics.drawRoundRect(1, 1, width - 2, height - 2, Math.max(0, radius * 2 - 2), Math.max(0, radius * 2 - 2));
		var outline = new BitmapData(width, height, true, 0);
		outline.draw(shape, null, null, null, null, true);

		cached = [FlxGraphic.fromBitmapData(surface, true), FlxGraphic.fromBitmapData(outline, true)];
		for (graphic in cached)
			graphic.persist = true;
		fieldGraphics.set(key, cached);
		return cached;
	}

	public function resetCaret() {
		selectIndex = -1;
		caretIndex = 0;
		if (_boundaries != null)
			updateCaret();
	}

	public function updateCaret() {
		if (_boundaries == null || textObj == null || !textObj.exists || textObj.textField == null)
			return;

		var textField = textObj.textField;
		var textLen:Int = textField.text != null ? textField.text.length : 0;
		if (caretIndex < 0) caretIndex = 0;
		else if (caretIndex > textLen) caretIndex = textLen;
		if (selectIndex > textLen) selectIndex = textLen;
		textField.setSelection(caretIndex, caretIndex);
		_caretTime = 0;
		if (caret != null && caret.exists) {
			caret.y = textObj.y + 2;
			caret.x = textObj.x + 1 - textObj.textField.scrollH;
			if (caretIndex > 0)
				caret.x += _boundaries[Std.int(Math.max(0, Math.min(_boundaries.length - 1, caretIndex - 1)))];
		}

		if (selection != null && selection.exists) {
			selection.y = textObj.y + 2;
			selection.x = textObj.x + 1 - textObj.textField.scrollH;
			if (selectIndex > 0)
				selection.x += _boundaries[Std.int(Math.max(0, Math.min(_boundaries.length - 1, selectIndex - 1)))];

			selection.scale.y = textField.textHeight;
			selection.scale.x = caret.x - selection.x;
			if (selection.scale.x < 0) {
				selection.scale.x = Math.abs(selection.scale.x);
				selection.x -= selection.scale.x;
			}

			if (selection.x < textObj.x) {
				var diff:Float = textObj.x - selection.x;
				selection.x += diff;
				selection.scale.x -= diff;
			}
			if (selection.x + selection.scale.x > textObj.x + textObj.width)
				selection.scale.x += (textObj.x + textObj.width - selection.x - selection.scale.x);

			selection.updateHitbox();

			if (text.length > 0) {
				textObj.removeFormat(selectedFormat);
				if (selectIndex != -1 && selectIndex != caretIndex) {
					textObj.addFormat(selectedFormat, caretIndex < selectIndex ? caretIndex : selectIndex, caretIndex < selectIndex ? selectIndex : caretIndex);
				}
			}
		} else if (text.length > 0)
			textObj.removeFormat(selectedFormat);
	}

	function deleteSelection() {
		var lastText:String = text;
		if (selectIndex > caretIndex) {
			text = text.substring(0, caretIndex) + text.substring(selectIndex);
		} else {
			text = text.substring(0, selectIndex) + text.substring(caretIndex);
			caretIndex = selectIndex;
		}
		selectIndex = -1;
		if (onChange != null)
			onChange(lastText, text);
		if (broadcastInputTextEvent)
			PsychUIEventHandler.event(CHANGE_EVENT, this);
	}

	override public function destroy() {
		if (focusOn == this)
			focusOn = null;
		_boundaries = null;
		FlxG.stage.removeEventListener(KeyboardEvent.KEY_DOWN, onKeyDown);
		var window = lime.app.Application.current.window;
		if (window != null)
			window.onTextInput.remove(onTextInput);
		super.destroy();
	}

	function set_caretIndex(v:Int) {
		caretIndex = v;
		updateCaret();
		return v;
	}

	override public function setGraphicSize(width:Float = 0, height:Float = 0) {
		super.setGraphicSize(width, height);
		bg.setGraphicSize(width, height);
		behindText.setGraphicSize(width - 2, height - 2);
		if (textObj != null && textObj.exists) {
			textObj.scale.x = 1;
			textObj.scale.y = 1;
			if (caret != null && caret.exists)
				caret.setGraphicSize(1, textObj.height - 4);
		}
	}

	override public function updateHitbox() {
		super.updateHitbox();
		bg.updateHitbox();
		behindText.updateHitbox();
		if (textObj != null && textObj.exists) {
			textObj.updateHitbox();
			if (caret != null && caret.exists)
				caret.updateHitbox();
		}
	}

	function set_fieldWidth(v:Int) {
		textObj.fieldWidth = Math.max(1, v - 10);
		textObj.textField.selectable = false;
		textObj.textField.wordWrap = false;
		textObj.textField.multiline = false;
		return (fieldWidth = v);
	}

	function set_maxLength(v:Int) {
		var lastText = text;
		v = Std.int(Math.max(0, v));
		if (v > 0 && text.length > v)
			text = text.substr(0, v);
		if (onChange != null)
			onChange(lastText, text);
		if (broadcastInputTextEvent)
			PsychUIEventHandler.event(CHANGE_EVENT, this);
		return (maxLength = v);
	}

	function set_passwordMask(v:Bool) {
		passwordMask = v;
		text = text;
		return passwordMask;
	}

	var _boundaries:Array<Float> = [];

	function needsCjkFont(value:String):Bool
	{
		if (value == null)
			return false;
		for (i in 0...value.length)
		{
			var code:Int = value.charCodeAt(i);
			if ((code >= 0xAC00 && code <= 0xD7AF) || (code >= 0x1100 && code <= 0x11FF)
				|| (code >= 0x3040 && code <= 0x30FF) || (code >= 0x3400 && code <= 0x9FFF))
				return true;
		}
		return false;
	}

	function set_text(v:String) {
		for (i in 0..._boundaries.length)
			_boundaries.pop();
		v = filter(v);
		// Keep the editor's original pixel/UI font for ordinary text. Only CJK
		// input needs a Noto font with the necessary glyph coverage.
		textObj.font = needsCjkFont(v) ? Language.getFontForText(v) : normalFont;
		textObj.color = FlxColor.BLACK;

		textObj.text = '';
		if (v != null && v.length > 0) {
			if (v.length > 1) {
				for (i in 0...v.length) {
					var toPrint:String = v.substr(i, 1);
					if (toPrint == '\n')
						toPrint = ' ';
					textObj.textField.appendText(!passwordMask ? toPrint : '*');
					_boundaries.push(textObj.textField.textWidth);
				}
			} else {
				textObj.text = !passwordMask ? v : '*';
				_boundaries.push(textObj.textField.textWidth);
			}
		}
		text = v;
		updateCaret();
		return v;
	}

	public static function getAccentCharCode(accent:AccentCode) {
		switch (accent) {
			case TILDE:
				return 0x7E;
			case CIRCUMFLEX:
				return 0x5E;
			case ACUTE:
				return 0xB4;
			case GRAVE:
				return 0x60;
			default:
				return 0x0;
		}
	}

	public var broadcastInputTextEvent:Bool = true;

	function _typeLetter(charCode:Int) {
		if (charCode < 1)
			return;

		if (selectIndex > -1 && selectIndex != caretIndex)
			deleteSelection();

		var letter:String = String.fromCharCode(charCode);
		letter = filter(letter);
		if (letter.length > 0 && (maxLength == 0 || (text.length + letter.length) <= maxLength)) {
			var lastText = text;

			// "I HATE THIS EVEN MORE"
			var newText:String;
			if (!inInsertMode)
				newText = text.substring(0, caretIndex) + letter + text.substring(caretIndex);
			else
				newText = text.substring(0, caretIndex) + letter + text.substring(caretIndex + 1);

			// Advance the caret BEFORE assigning text so the updateCaret() that fires
			// inside set_text already sees the new caretIndex against the freshly
			// rebuilt _boundaries. Bypass the setter to avoid a redundant updateCaret
			// pass that would otherwise leave a stale intermediate render where the
			// caret appears behind (to the left of) the just-typed letter.
			@:bypassAccessor caretIndex = caretIndex + letter.length;
			text = newText;

			if (onChange != null)
				onChange(lastText, text);
			if (broadcastInputTextEvent)
				PsychUIEventHandler.event(CHANGE_EVENT, this);
		}
		_caretTime = 0;
	}

	// from FlxInputText
	function set_forceCase(v:CaseMode) {
		forceCase = v;
		text = filter(text);
		return forceCase;
	}

	function set_filterMode(v:FilterMode) {
		filterMode = v;
		text = filter(text);
		return filterMode;
	}

	function set_customFilterPattern(cfp:EReg) {
		customFilterPattern = cfp;
		filterMode = CUSTOM_FILTER;
		return customFilterPattern;
	}

	private function filter(text:String):String {
		switch (forceCase) {
			case UPPER_CASE:
				text = text.toUpperCase();
			case LOWER_CASE:
				text = text.toLowerCase();
			default:
		}
		if (forceCase == UPPER_CASE)
			text = text.toUpperCase();
		else if (forceCase == LOWER_CASE)
			text = text.toLowerCase();

		if (filterMode != NO_FILTER) {
			var pattern:EReg;
			switch (filterMode) {
				case ONLY_ALPHA:
					pattern = ~/[^a-zA-Z]*/g;
				case ONLY_NUMERIC:
					pattern = ~/[^0-9]*/g;
				case ONLY_ALPHANUMERIC:
					pattern = ~/[^a-zA-Z0-9]*/g;
				case ONLY_HEXADECIMAL:
					pattern = ~/[^a-fA-F0-9]*/g;
				case CUSTOM_FILTER:
					pattern = customFilterPattern;
				default:
					throw new flash.errors.Error("FlxInputText: Unknown filterMode (" + filterMode + ")");
			}
			text = pattern.replace(text, "");
		}
		return text;
	}
}
