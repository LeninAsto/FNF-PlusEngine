package states.editors.content;

import flixel.group.FlxGroup.FlxTypedGroup;
import psychlua.backend.ModchartSprite;

class StageLuaPreview
{
	public var behind:FlxTypedGroup<ModchartSprite> = new FlxTypedGroup();
	public var front:FlxTypedGroup<ModchartSprite> = new FlxTypedGroup();
	var sprites:Map<String, ModchartSprite> = [];
	var allocated:Array<ModchartSprite> = [];
	public var error(default, null):String;

	var camGame:FlxCamera;
	var camHUD:FlxCamera;
	var camOther:FlxCamera;
	public function new(camGame:FlxCamera, camHUD:FlxCamera, camOther:FlxCamera)
	{
		this.camGame = camGame;
		this.camHUD = camHUD;
		this.camOther = camOther;
	}

	public function run(code:String):Bool
	{
		#if LUA_ALLOWED
		var lua = LuaL.newstate();
		if (lua == null) { error = 'Could not create Lua state'; return false; }
		LuaL.openlibs(lua);
		Lua.pushboolean(lua, ClientPrefs.data.lowQuality); Lua.setglobal(lua, 'lowQuality');
		Lua.pushboolean(lua, ClientPrefs.data.antialiasing); Lua.setglobal(lua, 'antialiasing');
		Lua.pushnumber(lua, FlxG.width); Lua.setglobal(lua, 'screenWidth');
		Lua.pushnumber(lua, FlxG.height); Lua.setglobal(lua, 'screenHeight');
		function create(tag:String, image:String, x:Float, y:Float, animated:Bool):Void
		{
			tag = tag.replace('.', '');
			var previous = sprites.get(tag);
			if (previous != null)
			{
				behind.remove(previous, true); front.remove(previous, true);
				allocated.remove(previous); previous.destroy();
			}
			var sprite = new ModchartSprite(x, y);
			if (image != null && image.length > 0)
			{
				if (animated) sprite.frames = Paths.getAtlas(image);
				else sprite.loadGraphic(Paths.image(image));
			}
			sprites.set(tag, sprite);
			allocated.push(sprite);
		}
		Lua_helper.add_callback(lua, 'makeLuaSprite', function(tag:String, ?image:String = '', ?x:Float = 0, ?y:Float = 0) create(tag, image, x, y, false));
		Lua_helper.add_callback(lua, 'makeAnimatedLuaSprite', function(tag:String, ?image:String = '', ?x:Float = 0, ?y:Float = 0, ?kind:String = 'auto') create(tag, image, x, y, true));
		Lua_helper.add_callback(lua, 'addLuaSprite', function(tag:String, ?inFront:Bool = false) {
			var sprite = sprites.get(tag);
			if (sprite != null && behind.members.indexOf(sprite) < 0 && front.members.indexOf(sprite) < 0)
				(inFront ? front : behind).add(sprite);
		});
		function scroll(tag:String, x:Float, y:Float):Void { var sprite = sprites.get(tag); if (sprite != null) sprite.scrollFactor.set(x, y); }
		Lua_helper.add_callback(lua, 'setScrollFactor', scroll);
		Lua_helper.add_callback(lua, 'setLuaSpriteScrollFactor', scroll);
		function scale(tag:String, x:Float, y:Float, ?update:Bool = true):Void { var sprite = sprites.get(tag); if (sprite != null) { sprite.scale.set(x, y); if (update) sprite.updateHitbox(); } }
		Lua_helper.add_callback(lua, 'scaleObject', scale);
		Lua_helper.add_callback(lua, 'scaleLuaSprite', scale);
		Lua_helper.add_callback(lua, 'setGraphicSize', function(tag:String, x:Int, ?y:Int = 0, ?update:Bool = true) {
			var sprite = sprites.get(tag); if (sprite != null) { sprite.setGraphicSize(x, y); if (update) sprite.updateHitbox(); }
		});
		Lua_helper.add_callback(lua, 'updateHitbox', function(tag:String) { var sprite = sprites.get(tag); if (sprite != null) sprite.updateHitbox(); });
		Lua_helper.add_callback(lua, 'makeGraphic', function(tag:String, width:Int, height:Int, ?color:String = 'FFFFFF') {
			var sprite = sprites.get(tag); if (sprite != null) sprite.makeGraphic(width, height, CoolUtil.colorFromString(color));
		});
		Lua_helper.add_callback(lua, 'removeLuaSprite', function(tag:String, ?destroy:Bool = true) {
			var sprite = sprites.get(tag);
			if (sprite != null) { behind.remove(sprite, true); front.remove(sprite, true); if (destroy) { sprites.remove(tag); allocated.remove(sprite); sprite.destroy(); } }
		});
		Lua_helper.add_callback(lua, 'setObjectCamera', function(tag:String, camera:String) {
			var sprite = sprites.get(tag);
			if (sprite != null) sprite.cameras = [switch (camera.toLowerCase()) { case 'hud' | 'camhud': camHUD; case 'other' | 'camother': camOther; default: camGame; }];
		});
		Lua_helper.add_callback(lua, 'screenCenter', function(tag:String, ?axis:String = 'xy') {
			var sprite = sprites.get(tag);
			if (sprite != null) { if (axis.toLowerCase().contains('x')) sprite.x = (FlxG.width - sprite.width) / 2; if (axis.toLowerCase().contains('y')) sprite.y = (FlxG.height - sprite.height) / 2; }
		});
		Lua_helper.add_callback(lua, 'setPropertyLuaSprite', function(tag:String, field:String, value:Dynamic) { var sprite = sprites.get(tag); if (sprite != null) Reflect.setProperty(sprite, field, value); });
		Lua_helper.add_callback(lua, 'setProperty', function(path:String, value:Dynamic) {
			var parts = path.split('.'); var target:Dynamic = sprites.get(parts.shift());
			while (target != null && parts.length > 1) target = Reflect.getProperty(target, parts.shift());
			if (target != null && parts.length == 1) Reflect.setProperty(target, parts[0], value);
		});
		Lua_helper.add_callback(lua, 'getProperty', function(path:String):Dynamic {
			var parts = path.split('.'); var target:Dynamic = sprites.get(parts.shift());
			for (part in parts) { if (target == null) return null; target = Reflect.getProperty(target, part); }
			return target;
		});
		Lua_helper.add_callback(lua, 'getPropertyLuaSprite', function(tag:String, field:String):Dynamic {
			var sprite = sprites.get(tag); return sprite == null ? null : Reflect.getProperty(sprite, field);
		});
		Lua_helper.add_callback(lua, 'getObjectOrder', function(tag:String):Int {
			var sprite = sprites.get(tag); var index = behind.members.indexOf(sprite);
			return index >= 0 ? index : (front.members.indexOf(sprite) >= 0 ? behind.length + front.members.indexOf(sprite) : -1);
		});
		Lua_helper.add_callback(lua, 'setObjectOrder', function(tag:String, order:Int) {
			var sprite = sprites.get(tag); if (sprite == null) return;
			var group = behind.members.indexOf(sprite) >= 0 ? behind : (front.members.indexOf(sprite) >= 0 ? front : null);
			if (group == null) return;
			group.remove(sprite, true);
			group.insert(Std.int(Math.max(0, Math.min(group.length, group == front ? order - behind.length : order))), sprite);
		});
		Lua_helper.add_callback(lua, 'addAnimationByPrefix', function(tag:String, name:String, prefix:String, ?fps:Int = 24, ?loop:Bool = true) {
			var sprite = sprites.get(tag); if (sprite != null) { sprite.animation.addByPrefix(name, prefix, fps, loop); if (sprite.animation.curAnim == null) sprite.animation.play(name); }
		});
		Lua_helper.add_callback(lua, 'objectPlayAnimation', function(tag:String, name:String, ?force:Bool = false) { var sprite = sprites.get(tag); if (sprite != null) sprite.animation.play(name, force); });
		Lua_helper.add_callback(lua, 'playAnim', function(tag:String, name:String, ?force:Bool = false) { var sprite = sprites.get(tag); if (sprite != null) sprite.animation.play(name, force); });
		Lua_helper.add_callback(lua, 'close', function(?destroy:Bool = true) {});
		var limit = "local ticks=0; debug.sethook(function() ticks=ticks+1; if ticks>200 then error('Preview instruction limit reached') end end, '', 10000)";
		var result = LuaL.dostring(lua, limit);
		if (result == 0) result = LuaL.dostring(lua, code);
		if (result == 0) {
			Lua.getglobal(lua, 'onCreate');
			if (Lua.type(lua, -1) == Lua.LUA_TFUNCTION) result = Lua.pcall(lua, 0, 0, 0); else Lua.pop(lua, 1);
		}
		if (result == 0) {
			Lua.getglobal(lua, 'onCreatePost');
			if (Lua.type(lua, -1) == Lua.LUA_TFUNCTION) result = Lua.pcall(lua, 0, 0, 0); else Lua.pop(lua, 1);
		}
		if (result != 0) error = Lua.tostring(lua, -1);
		psychlua.backend.CallbackHandler.clearState(lua);
		Lua.close(lua);
		return result == 0;
		#else
		error = 'Lua support is disabled'; return false;
		#end
	}

	public function destroy():Void
	{
		behind.clear(); front.clear();
		for (sprite in allocated) sprite.destroy();
		allocated.resize(0);
		behind.destroy(); front.destroy();
	}
}
