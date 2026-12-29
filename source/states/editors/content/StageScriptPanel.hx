package states.editors.content;

import backend.AssetLoader;
import openfl.display.Sprite;
import openfl.events.Event;
import openfl.events.MouseEvent;
import openfl.events.KeyboardEvent;
import openfl.ui.Keyboard;
import openfl.text.TextField;
import openfl.text.TextFieldType;
import openfl.text.TextFormat;
import openfl.utils.AssetType;
import openfl.geom.Rectangle;

class StageScriptPanel extends Sprite
{
	public var language(default, null):String = 'lua';
	public var onExport:String->String->Void;
	public var onImport:String->Void;
	public var onStatus:String->Void;
	public var onPreview:String->String->Void;
	var editor:TextField;
	var diagnostics:TextField;
	var buffers:Map<String, String> = [];
	var saved:Map<String, String> = [];
	var stageName:String;
	var currentFile:String;
	var files:Array<String> = [];
	var fileLabel:TextField;
	var characterFiles:Array<String> = [];
	var toolbar:Array<TextField> = [];
	var dock:Int = 0;
	var timer:Float = 0;
	var needsValidation:Bool = false;
	var panelWidth:Float;
	var panelHeight:Float;
	var header:Sprite;
	var minimizeButton:TextField;
	var minimized:Bool = false;
	var verticalTrack:Sprite;
	var verticalThumb:Sprite;
	var horizontalTrack:Sprite;
	var horizontalThumb:Sprite;
	var draggingScroll:String;

	public function new(stageName:String, autoLoad:Bool = true, ?scriptSources:Map<String, String>)
	{
		super();
		this.stageName = stageName;
		if (scriptSources != null)
			for (name => code in scriptSources) {
				files.push(name); buffers.set(name, code); saved.set(name, code);
			}
		for (ext in ['lua', 'hx']) {
			var name = '$stageName.$ext';
			if (buffers.exists(name)) continue;
			var path = Paths.getPath('stages/$stageName.$ext', AssetType.TEXT, null, true);
			var code = autoLoad ? AssetLoader.loadText(path) : null;
			files.push(name);
			buffers.set(name, code == null ? '' : Paths.stripBOM(code));
			saved.set(name, buffers.get(name));
		}
		files.sort(Reflect.compare);
		currentFile = '$stageName.lua';
		language = 'lua';
		build();
	}

	function build():Void
	{
		panelWidth = Math.max(360, FlxG.width * 0.34);
		panelHeight = FlxG.height - 110;
		graphics.beginFill(0x1e222b);
		graphics.drawRect(0, 0, panelWidth, panelHeight);
		graphics.endFill();
		header = new Sprite();
		header.graphics.beginFill(0x292f3a);
		header.graphics.drawRect(0, 0, panelWidth, 34);
		header.graphics.endFill();
		header.buttonMode = true;
		header.addEventListener(MouseEvent.MOUSE_DOWN, beginDrag);
		addChild(header);
		button('<', 8, 24, function() switchFile(-1));
		button('>', 36, 24, function() switchFile(1));
		fileLabel = button(currentFile, 64, 210, function() switchFile(1));
		toolbar.push(button('Dock', 8, 47, cycleDock));
		toolbar.push(button('Import', 59, 60, function() if (onImport != null) onImport(language)));
		toolbar.push(button('Export', 123, 60, function() if (onExport != null) onExport(currentFile, editor.text)));
		for (item in toolbar) item.y = 38;
		minimizeButton = button('-', 285, 32, toggleMinimized);
		editor = new TextField();
		editor.defaultTextFormat = new TextFormat('_typewriter', 14, 0xe4e8ef);
		editor.type = TextFieldType.INPUT;
		editor.multiline = true;
		editor.wordWrap = false;
		editor.background = true;
		editor.backgroundColor = 0x151820;
		editor.x = 8;
		editor.y = 72;
		editor.width = panelWidth - 30;
		editor.height = Math.max(60, panelHeight - 150);
		editor.text = buffers.get(currentFile);
		editor.addEventListener(Event.CHANGE, onChange);
		editor.addEventListener(KeyboardEvent.KEY_DOWN, onEditorKeyDown);
		addChild(editor);
		verticalTrack = new Sprite(); horizontalTrack = new Sprite();
		verticalThumb = new Sprite(); horizontalThumb = new Sprite();
		addChild(verticalTrack); addChild(horizontalTrack); addChild(verticalThumb); addChild(horizontalThumb);
		verticalTrack.addEventListener(MouseEvent.MOUSE_DOWN, startVerticalScroll);
		verticalThumb.addEventListener(MouseEvent.MOUSE_DOWN, startVerticalScroll);
		horizontalTrack.addEventListener(MouseEvent.MOUSE_DOWN, startHorizontalScroll);
		horizontalThumb.addEventListener(MouseEvent.MOUSE_DOWN, startHorizontalScroll);
		editor.addEventListener(Event.SCROLL, onScroll);
		diagnostics = new TextField();
		diagnostics.defaultTextFormat = new TextFormat('_sans', 12, 0xe5c07b);
		diagnostics.x = 8;
		diagnostics.y = panelHeight - 56;
		diagnostics.width = panelWidth - 16;
		diagnostics.height = 52;
		diagnostics.multiline = true;
		diagnostics.wordWrap = true;
		diagnostics.selectable = false;
		addChild(diagnostics);
		place();
		toggleMinimized();
		needsValidation = true;
	}

	function button(label:String, x:Float, width:Float, callback:Void->Void):TextField
	{
		var text = new TextField();
		text.defaultTextFormat = new TextFormat('_sans', 13, 0xffffff);
		text.text = label;
		text.x = x;
		text.y = 7;
		text.width = width;
		text.height = 25;
		text.selectable = false;
		text.background = true;
		text.backgroundColor = 0x343b49;
		text.addEventListener(MouseEvent.CLICK, function(_) callback());
		addChild(text);
		return text;
	}

	function switchFile(delta:Int):Void
	{
		if (files.length == 0) return;
		buffers.set(currentFile, editor.text);
		currentFile = files[(files.indexOf(currentFile) + delta + files.length) % files.length];
		language = haxe.io.Path.extension(currentFile).toLowerCase();
		fileLabel.text = currentFile;
		editor.text = buffers.get(currentFile);
		needsValidation = true;
		timer = 0;
	}

	function cycleDock():Void
	{
		dock = (dock + 1) % 3;
		place();
	}

	function place():Void
	{
		var width = dock == 2 ? FlxG.width : panelWidth;
		x = dock == 0 ? FlxG.width - width : 0;
		y = 100;
		graphics.clear();
		graphics.beginFill(0x1e222b);
		graphics.drawRect(0, 0, width, minimized ? 34 : panelHeight);
		graphics.endFill();
		editor.width = width - 30;
		diagnostics.width = width - 16;
		header.width = width;
		refreshScrollbars();
	}

	function toggleMinimized():Void
	{
		minimized = !minimized;
		editor.visible = diagnostics.visible = !minimized;
		for (item in toolbar) item.visible = !minimized;
		minimizeButton.text = minimized ? '+' : '−';
		place();
	}

	function onScroll(_:Event):Void refreshScrollbars();

	function refreshScrollbars():Void
	{
		if (editor == null || verticalTrack == null) return;
		var v = !minimized && editor.maxScrollV > 1;
		var h = !minimized && editor.maxScrollH > 0;
		verticalTrack.visible = verticalThumb.visible = v;
		horizontalTrack.visible = horizontalThumb.visible = h;
		if (v)
		{
			var length = editor.height;
			var thumb = Math.max(20, length * Math.min(1, (editor.bottomScrollV - editor.scrollV + 1) / Math.max(1, editor.numLines)));
			verticalTrack.x = editor.x + editor.width + 3; verticalTrack.y = editor.y;
			verticalTrack.graphics.clear(); verticalTrack.graphics.beginFill(0x303745); verticalTrack.graphics.drawRect(0, 0, 10, length); verticalTrack.graphics.endFill();
			verticalThumb.x = verticalTrack.x; verticalThumb.y = verticalTrack.y + (length - thumb) * (editor.scrollV - 1) / (editor.maxScrollV - 1);
			verticalThumb.graphics.clear(); verticalThumb.graphics.beginFill(0x818fa5); verticalThumb.graphics.drawRect(0, 0, 10, thumb); verticalThumb.graphics.endFill();
		}
		if (h)
		{
			var length = editor.width;
			var thumb = Math.max(20, length * length / (length + editor.maxScrollH));
			horizontalTrack.x = editor.x; horizontalTrack.y = editor.y + editor.height + 3;
			horizontalTrack.graphics.clear(); horizontalTrack.graphics.beginFill(0x303745); horizontalTrack.graphics.drawRect(0, 0, length, 10); horizontalTrack.graphics.endFill();
			horizontalThumb.x = horizontalTrack.x + (length - thumb) * editor.scrollH / editor.maxScrollH; horizontalThumb.y = horizontalTrack.y;
			horizontalThumb.graphics.clear(); horizontalThumb.graphics.beginFill(0x818fa5); horizontalThumb.graphics.drawRect(0, 0, thumb, 10); horizontalThumb.graphics.endFill();
		}
	}

	function startVerticalScroll(_:MouseEvent):Void startScroll('v');
	function startHorizontalScroll(_:MouseEvent):Void startScroll('h');
	function startScroll(axis:String):Void
	{
		if (stage == null) return;
		draggingScroll = axis;
		stage.addEventListener(MouseEvent.MOUSE_MOVE, dragScroll);
		stage.addEventListener(MouseEvent.MOUSE_UP, stopScroll);
		dragScroll(null);
	}
	function dragScroll(_:MouseEvent):Void
	{
		if (draggingScroll == 'v')
			editor.scrollV = 1 + Std.int(Math.max(0, Math.min(1, (mouseY - verticalTrack.y - verticalThumb.height / 2) / Math.max(1, verticalTrack.height - verticalThumb.height))) * (editor.maxScrollV - 1));
		else if (draggingScroll == 'h')
			editor.scrollH = Std.int(Math.max(0, Math.min(1, (mouseX - horizontalTrack.x - horizontalThumb.width / 2) / Math.max(1, horizontalTrack.width - horizontalThumb.width))) * editor.maxScrollH);
		refreshScrollbars();
	}
	function stopScroll(_:MouseEvent):Void
	{
		draggingScroll = null;
		if (stage != null) { stage.removeEventListener(MouseEvent.MOUSE_MOVE, dragScroll); stage.removeEventListener(MouseEvent.MOUSE_UP, stopScroll); }
	}

	function beginDrag(_:MouseEvent):Void
	{
		if (stage == null) return;
		var width = dock == 2 ? FlxG.width : panelWidth;
		startDrag(false, new Rectangle(0, 0, Math.max(0, FlxG.width - width), Math.max(0, FlxG.height - 40)));
		stage.addEventListener(MouseEvent.MOUSE_UP, endDrag);
	}

	function endDrag(_:MouseEvent):Void
	{
		stopDrag();
		if (stage != null) stage.removeEventListener(MouseEvent.MOUSE_UP, endDrag);
	}

	function onChange(_:Event):Void
	{
		buffers.set(currentFile, editor.text);
		needsValidation = true;
		timer = 0;
		refreshScrollbars();
	}

	function onEditorKeyDown(event:KeyboardEvent):Void
	{
		if (event.keyCode != Keyboard.TAB && event.keyCode != Keyboard.ENTER) return;
		var start = editor.selectionBeginIndex;
		var end = editor.selectionEndIndex;
		var text = editor.text;
		var lineStart = text.lastIndexOf('\n', start - 1) + 1;
		var insert = '    ';
		if (event.keyCode == Keyboard.ENTER)
		{
			var prefix = text.substring(lineStart, start);
			var indent = ~/^[ \t]*/;
			indent.match(prefix);
			insert = '\n' + indent.matched(0);
			var trimmed = StringTools.trim(prefix);
			if (StringTools.endsWith(trimmed, '{') || ~/\b(then|do|function)\s*$/.match(trimmed)) insert += '    ';
		}
		else if (event.shiftKey)
		{
			var count = 0;
			while (count < 4 && lineStart + count < text.length && text.charAt(lineStart + count) == ' ') count++;
			if (count == 0 && text.charAt(lineStart) == '\t') count = 1;
			if (count > 0) {
				editor.replaceText(lineStart, lineStart + count, '');
				editor.setSelection(Std.int(Math.max(lineStart, start - count)), Std.int(Math.max(lineStart, end - count)));
				onChange(null);
			}
			event.preventDefault();
			return;
		}
		editor.replaceText(start, end, insert);
		editor.setSelection(start + insert.length, start + insert.length);
		onChange(null);
		event.preventDefault();
	}

	public function update(elapsed:Float):Void
	{
		if (!needsValidation) return;
		timer += elapsed;
		if (timer < 0.6) return;
		needsValidation = false;
		refreshScrollbars();
		diagnostics.text = validate(editor.text);
		if (onPreview != null && (diagnostics.text == 'Lua syntax OK' || diagnostics.text == 'HScript syntax OK'))
			onPreview(language, editor.text);
	}

	function validate(code:String):String
	{
		if (language == 'lua')
		{
			#if LUA_ALLOWED
			var lua = LuaL.newstate();
			if (lua == null) return 'Could not initialize Lua parser.';
			var result = LuaL.loadstring(lua, code);
			var message:String = result == 0 ? 'Lua syntax OK' : Lua.tostring(lua, -1);
			Lua.close(lua);
			return message;
			#else
			return 'Lua support is disabled in this build.';
			#end
		}
		#if HSCRIPT_ALLOWED
		try
		{
			var parser = new crowplexus.hscript.Parser();
			parser.allowTypes = parser.allowJSON = parser.allowMetadata = true;
			parser.parseString(code, currentFile);
			return 'HScript syntax OK';
		}
		catch (error:Dynamic) return 'HScript: $error';
		#else
		return 'HScript support is disabled in this build.';
		#end
	}

	public function hasFocus():Bool return stage != null && stage.focus == editor;
	public function sources():Array<{name:String, code:String}>
	{
		var ordered = files.copy();
		ordered.remove('$stageName.lua'); ordered.remove('$stageName.hx');
		ordered.unshift('$stageName.hx'); ordered.unshift('$stageName.lua');
		return [for (name in ordered) if (buffers.exists(name) && StringTools.trim(buffers.get(name)).length > 0) {name: name, code: buffers.get(name)}];
	}
	public function updateCharacters(names:Array<String>):Void
	{
		var next = StageScriptSources.forCharacters(names);
		for (name in characterFiles) if (!next.exists(name) && buffers.get(name) == saved.get(name)) {
			files.remove(name); buffers.remove(name); saved.remove(name);
			if (currentFile == name) currentFile = '$stageName.lua';
		}
		characterFiles = [];
		for (name => code in next) {
			characterFiles.push(name);
			if (!buffers.exists(name)) { files.push(name); buffers.set(name, code); saved.set(name, code); }
		}
		files.sort(Reflect.compare);
		language = haxe.io.Path.extension(currentFile).toLowerCase();
		fileLabel.text = currentFile;
		editor.text = buffers.get(currentFile);
		needsValidation = true; timer = 0;
	}
	public function report(message:String):Void diagnostics.text = message;
	public function hasChanges():Bool { for (name in files) if (buffers.get(name) != saved.get(name)) return true; return false; }
	public function markSaved(name:String, code:String):Void saved.set(name, code);
	public function importCode(name:String, code:String):Bool
	{
		if (buffers.exists(name) && buffers.get(name) != saved.get(name)) return false;
		if (!buffers.exists(name)) { files.push(name); files.sort(Reflect.compare); }
		buffers.set(name, code); saved.set(name, code);
		currentFile = name;
		language = haxe.io.Path.extension(name).toLowerCase();
		fileLabel.text = name;
		editor.text = code;
		needsValidation = true;
		timer = 0;
		return true;
	}

	public function dispose():Void
	{
		stopDrag();
		if (stage != null) stage.removeEventListener(MouseEvent.MOUSE_UP, endDrag);
		header.removeEventListener(MouseEvent.MOUSE_DOWN, beginDrag);
		editor.removeEventListener(Event.CHANGE, onChange);
		editor.removeEventListener(KeyboardEvent.KEY_DOWN, onEditorKeyDown);
		editor.removeEventListener(Event.SCROLL, onScroll);
		stopScroll(null);
		if (parent != null) parent.removeChild(this);
	}
}
