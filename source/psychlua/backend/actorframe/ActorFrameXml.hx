package psychlua.backend.actorframe;

#if (LUA_ALLOWED && sys)
import backend.Paths;
import haxe.io.Path;
import psychlua.backend.FunkinLua;
import sys.FileSystem;
import sys.io.File;
import flixel.FlxSprite;

using StringTools;

class ActorFrameXml
{
	public static function load(funk:FunkinLua, path:String):Dynamic
	{
		try
		{
			if (funk == null || funk.modFolder == null || path == null || path.length == 0)
				throw 'XML requires a script owned by a mod and a relative path';
			var root = FileSystem.fullPath(Paths.getModDirectory(funk.modFolder)).replace('\\', '/');
			var source = funk.scriptName.replace('\\', '/');
			var base = Path.directory(source);
			if (!Path.isAbsolute(base)) base = Path.join([Sys.getCwd(), base]);
			var candidate = Path.join([base, path]);
			if (!FileSystem.exists(candidate)) candidate = Path.join([root, path]);
			return read(candidate, root, []);
		}
		catch (error:Dynamic)
		{
			FunkinLua.luaTrace('ActorFrame XML "$path": ' + Std.string(error), false, false, 0xFFFF4444);
			return null;
		}
	}

	static function read(path:String, root:String, stack:Array<String>):Dynamic
	{
		if (!FileSystem.exists(path)) throw 'file not found: $path';
		var absolute = checkedPath(path, root);
		if (stack.contains(absolute)) throw 'recursive XML include: $absolute';
		if (stack.length >= 64) throw 'XML include nesting exceeds 64 files: $absolute';
		stack.push(absolute);
		var document = Xml.parse(Paths.stripBOM(File.getContent(absolute)));
		var node = document.firstElement();
		if (node == null) throw 'empty XML: $absolute';
		var result = convert(node, absolute, root, stack);
		stack.pop();
		return result;
	}

	static function checkedPath(path:String, root:String):String
	{
		var absolute = FileSystem.fullPath(path).replace('\\', '/');
		var prefix = root.endsWith('/') ? root : root + '/';
		#if windows
		if (!absolute.toLowerCase().startsWith(prefix.toLowerCase())) throw 'path escapes mod directory: $absolute';
		#else
		if (!absolute.startsWith(prefix)) throw 'path escapes mod directory: $absolute';
		#end
		return absolute;
	}

	public static function loadTexture(funk:FunkinLua, tag:String, path:String):Bool
	{
		try
		{
			if (funk == null || funk.modFolder == null || path == null) return false;
			var root = FileSystem.fullPath(Paths.getModDirectory(funk.modFolder)).replace('\\', '/');
			var absolute = checkedPath(path, root);
			var actor = ActorFrameBackend.getActorVariable(tag);
			if (!Std.isOfType(actor, FlxSprite) || !FileSystem.exists(absolute)) return false;
			var graphic = Paths.currentTrackedAssets.get(absolute);
			if (graphic == null)
			{
				var bitmap = backend.AssetLoader.loadBitmap(absolute);
				if (bitmap == null) return false;
				graphic = Paths.cacheBitmap(absolute, null, bitmap);
			}
			var sprite:FlxSprite = cast actor;
			sprite.loadGraphic(graphic);
			return true;
		}
		catch (error:Dynamic)
		{
			FunkinLua.luaTrace('ActorFrame XML texture "$path": ' + Std.string(error), false, false, 0xFFFF4444);
			return false;
		}
	}

	static function convert(node:Xml, path:String, root:String, stack:Array<String>):Dynamic
	{
		var result:Dynamic = {};
		Reflect.setField(result, '__xmlTag', node.nodeName);
		Reflect.setField(result, '__xmlPath', path);
		for (key in node.attributes()) Reflect.setField(result, key, node.get(key));
		var children:Array<Dynamic> = [];
		for (child in node.elements())
		{
			if (child.nodeName.toLowerCase() == 'children')
				for (nested in child.elements()) children.push(convert(nested, path, root, stack));
			else children.push(convert(child, path, root, stack));
		}
		var file = node.get('File');
		if (file != null && file.length > 0)
		{
			var asset = Path.join([Path.directory(path), file]);
			if (FileSystem.exists(asset) && FileSystem.isDirectory(asset)) asset = Path.join([asset, 'default.xml']);
			else if (!FileSystem.exists(asset) && FileSystem.exists(asset + '.xml')) asset += '.xml';
			else if (!FileSystem.exists(asset) && FileSystem.exists(asset + '.png')) asset += '.png';
			if (asset.toLowerCase().endsWith('.xml'))
			{
				children.push(read(asset, root, stack));
				Reflect.deleteField(result, 'File');
			}
			else if (asset.toLowerCase().endsWith('.png') && FileSystem.exists(asset))
				Reflect.setField(result, '__xmlTexturePath', checkedPath(asset, root));
		}
		Reflect.setField(result, '__xmlChildren', children);
		return result;
	}
}
#end
