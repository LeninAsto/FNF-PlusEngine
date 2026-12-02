package psychlua;

import backend.ClientPrefs;
import backend.GLCapabilities;
import backend.Native;

#if (!flash && sys)
import flixel.addons.display.FlxRuntimeShader;
#end

class ShaderFunctions
{
	public static function implement(funk:FunkinLua)
	{
		var lua = funk.lua;
		// Read-only GPU capability API. Mods can select a modern effect or a safe fallback.
		funk.addLocalCallback("getOpenGLVersion", () -> Native.getOpenGLVersion());
		funk.addLocalCallback("getOpenGLTier", () -> GLCapabilities.tierLabel());
		funk.addLocalCallback("isOpenGLES", function() {
			GLCapabilities.init();
			return GLCapabilities.isES;
		});
		funk.addLocalCallback("getOpenGLMaxTextureSize", function() {
			GLCapabilities.init();
			return GLCapabilities.maxTextureSize;
		});
		funk.addLocalCallback("supportsOpenGLFeature", (feature:String) -> GLCapabilities.supports(feature));

		// shader shit
		funk.addLocalCallback("initLuaShader", function(name:String) {
			if(!ClientPrefs.data.shaders) return false;

			#if (!flash && MODS_ALLOWED && sys)
			return funk.initLuaShader(name);
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.initluashader_unsupported', "initLuaShader: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			#end
			return false;
		});
		
		funk.addLocalCallback("makeLuaShader", function(tag:String, shader:String) {
			if(!ClientPrefs.data.shaders) return false;

			#if (!flash && sys)
			tag = tag.replace('.', '');
			var runtimeShader:FlxRuntimeShader = resolveRuntimeShader(funk, shader);
			if(runtimeShader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.makeluashader_missing_shader', "makeLuaShader: Shader {1} failed or is missing!", [shader]), false, false, FlxColor.RED);
				return false;
			}

			MusicBeatState.getVariables().set(tag, runtimeShader);
			if(funk.context != null && funk.context.variables != null)
				funk.context.variables.set(tag, runtimeShader);
			return true;
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.makeluashader_unsupported', "makeLuaShader: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return false;
			#end
		});

		funk.addLocalCallback("setSpriteShader", function(obj:String, shader:String) {
			if(!ClientPrefs.data.shaders) return false;

			#if (!flash && sys)
			var split:Array<String> = obj.split('.');
			var leObj:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if(split.length > 1) {
				leObj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length-1]);
			}

			if(leObj != null) {
				if(runtimeShaderMatches(leObj.shader, shader))
					return true;

				var runtimeShader:FlxRuntimeShader = null;
				runtimeShader = resolveRuntimeShader(funk, shader, function(error:Dynamic)
				{
					if(leObj != null)
						leObj.shader = null;
				});

				if(runtimeShader == null)
				{
					leObj.shader = null;
					FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setspriteshader_compile_failed', "setSpriteShader: Shader {1} failed to compile and was removed.", [shader]), false, false, FlxColor.RED);
					return false;
				}

				leObj.shader = runtimeShader;
				return true;
			}
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setspriteshader_unsupported', "setSpriteShader: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			#end
			return false;
		});

		funk.addLocalCallback("setCameraShader", function(cameraName:String, shader:String) {
			if(!ClientPrefs.data.shaders) return false;

			#if (!flash && sys)
			var camera:FlxCamera = LuaUtils.cameraFromString(cameraName);
			if(camera == null)
				return false;
			if(cameraHasRuntimeShader(camera, shader))
			{
				camera.filtersEnabled = true;
				return true;
			}

			var runtimeShader:FlxRuntimeShader = resolveRuntimeShader(funk, shader, function(error:Dynamic)
			{
				removeCameraShaderFilter(camera, shader);
			});
			if(runtimeShader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setcamerashader_missing_shader', "setCameraShader: Shader {1} failed or is missing!", [shader]), false, false, FlxColor.RED);
				return false;
			}

			removeCameraShaderFilter(camera, shader);
			var filters:Array<openfl.filters.BitmapFilter> = camera.filters != null ? camera.filters.copy() : [];
			filters.push(new openfl.filters.ShaderFilter(runtimeShader));
			camera.filters = filters;
			camera.filtersEnabled = true;
			return true;
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setcamerashader_unsupported', "setCameraShader: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return false;
			#end
		});

		Lua_helper.add_callback(lua, "refreshCameraShaderCache", function(cameraName:String) {
			#if (!flash && sys)
			var camera:FlxCamera = LuaUtils.cameraFromString(cameraName);
			if (camera == null || camera.flashSprite == null || camera.filters == null) return false;
			@:privateAccess {
				camera.flashSprite.__cacheBitmap = null;
				camera.flashSprite.__cacheBitmapData = null;
			}
			return true;
			#else
			return false;
			#end
		});

		Lua_helper.add_callback(lua, "setCameraShaderFloat", function(cameraName:String, shaderName:String, uniform:String, value:Float):Bool {
			#if (!flash && MODS_ALLOWED && sys)
			var shader = getCameraRuntimeShader(LuaUtils.cameraFromString(cameraName), shaderName);
			if (shader == null || uniform == null || Reflect.field(shader.data, uniform) == null || !Math.isFinite(value)) return false;
			shader.setFloat(uniform, value);
			return true;
			#else
			return false;
			#end
		});

		Lua_helper.add_callback(lua, "setCameraShaderFloatArray", function(cameraName:String, shaderName:String, uniform:String, value:Dynamic):Bool {
			#if (!flash && MODS_ALLOWED && sys)
			var shader = getCameraRuntimeShader(LuaUtils.cameraFromString(cameraName), shaderName);
			if (shader == null || uniform == null || Reflect.field(shader.data, uniform) == null || !Std.isOfType(value, Array)) return false;
			var values:Array<Float> = [];
			for (item in (cast value:Array<Dynamic>)) {
				if (!Std.isOfType(item, Int) && !Std.isOfType(item, Float)) return false;
				var number:Float = item;
				if (!Math.isFinite(number)) return false;
				values.push(number);
			}
			if (values.length == 0) return false;
			shader.setFloatArray(uniform, values);
			return true;
			#else
			return false;
			#end
		});

		Lua_helper.add_callback(lua, "removeCameraShader", function(cameraName:String, ?shader:String = null) {
			#if (!flash && sys)
			var camera:FlxCamera = LuaUtils.cameraFromString(cameraName);
			if(camera == null)
				return false;
			return removeCameraShaderFilter(camera, shader);
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.removecamerashader_unsupported', "removeCameraShader: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return false;
			#end
		});

		Lua_helper.add_callback(lua, "removeSpriteShader", function(obj:String) {
			var split:Array<String> = obj.split('.');
			var leObj:FlxSprite = LuaUtils.getObjectDirectly(split[0]);
			if(split.length > 1) {
				leObj = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length-1]);
			}

			if(leObj != null) {
				leObj.shader = null;
				return true;
			}
			return false;
		});


		Lua_helper.add_callback(lua, "getShaderBool", function(obj:String, prop:String) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderbool_invalid_shader', "getShaderBool: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return null;
			}
			return shader.getBool(prop);
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderbool_unsupported', "getShaderBool: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return null;
			#end
		});
		Lua_helper.add_callback(lua, "getShaderBoolArray", function(obj:String, prop:String) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderboolarray_invalid_shader', "getShaderBoolArray: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return null;
			}
			return shader.getBoolArray(prop);
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderboolarray_unsupported', "getShaderBoolArray: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return null;
			#end
		});
		Lua_helper.add_callback(lua, "getShaderInt", function(obj:String, prop:String) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderint_invalid_shader', "getShaderInt: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return null;
			}
			return shader.getInt(prop);
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderint_unsupported', "getShaderInt: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return null;
			#end
		});
		Lua_helper.add_callback(lua, "getShaderIntArray", function(obj:String, prop:String) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderintarray_invalid_shader', "getShaderIntArray: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return null;
			}
			return shader.getIntArray(prop);
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderintarray_unsupported', "getShaderIntArray: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return null;
			#end
		});
		Lua_helper.add_callback(lua, "getShaderFloat", function(obj:String, prop:String) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderfloat_invalid_shader', "getShaderFloat: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return null;
			}
			return shader.getFloat(prop);
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderfloat_unsupported', "getShaderFloat: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return null;
			#end
		});
		Lua_helper.add_callback(lua, "getShaderFloatArray", function(obj:String, prop:String) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if (shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderfloatarray_invalid_shader', "getShaderFloatArray: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return null;
			}
			return shader.getFloatArray(prop);
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.getshaderfloatarray_unsupported', "getShaderFloatArray: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return null;
			#end
		});


		Lua_helper.add_callback(lua, "setShaderBool", function(obj:String, prop:String, value:Bool) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if(shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderbool_invalid_shader', "setShaderBool: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return false;
			}
			shader.setBool(prop, value);
			return true;
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderbool_unsupported', "setShaderBool: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return false;
			#end
		});
		Lua_helper.add_callback(lua, "setShaderBoolArray", function(obj:String, prop:String, values:Dynamic) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if(shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderboolarray_invalid_shader', "setShaderBoolArray: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return false;
			}
			shader.setBoolArray(prop, values);
			return true;
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderboolarray_unsupported', "setShaderBoolArray: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return false;
			#end
		});
		Lua_helper.add_callback(lua, "setShaderInt", function(obj:String, prop:String, value:Int) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if(shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderint_invalid_shader', "setShaderInt: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return false;
			}
			shader.setInt(prop, value);
			return true;
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderint_unsupported', "setShaderInt: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return false;
			#end
		});
		Lua_helper.add_callback(lua, "setShaderIntArray", function(obj:String, prop:String, values:Dynamic) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if(shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderintarray_invalid_shader', "setShaderIntArray: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return false;
			}
			shader.setIntArray(prop, values);
			return true;
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderintarray_unsupported', "setShaderIntArray: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return false;
			#end
		});
		Lua_helper.add_callback(lua, "setShaderFloat", function(obj:String, prop:String, value:Float) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if(shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderfloat_invalid_shader', "setShaderFloat: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return false;
			}
			shader.setFloat(prop, value);
			return true;
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderfloat_unsupported', "setShaderFloat: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return false;
			#end
		});
		Lua_helper.add_callback(lua, "setShaderFloatArray", function(obj:String, prop:String, values:Dynamic) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if(shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderfloatarray_invalid_shader', "setShaderFloatArray: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return false;
			}

			shader.setFloatArray(prop, values);
			return true;
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshaderfloatarray_unsupported', "setShaderFloatArray: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return true;
			#end
		});

		Lua_helper.add_callback(lua, "setShaderSampler2D", function(obj:String, prop:String, bitmapdataPath:String) {
			#if (!flash && MODS_ALLOWED && sys)
			var shader:FlxRuntimeShader = getShader(obj);
			if(shader == null)
			{
				FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshadersampler2d_invalid_shader', "setShaderSampler2D: Shader is not FlxRuntimeShader!"), false, false, FlxColor.RED);
				return false;
			}

			var value = Paths.image(bitmapdataPath);
			if(value != null && value.bitmap != null)
			{
				shader.setSampler2D(prop, value.bitmap);
				return true;
			}
			return false;
			#else
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.setshadersampler2d_unsupported', "setShaderSampler2D: Platform unsupported for Runtime Shaders!"), false, false, FlxColor.RED);
			return false;
			#end
		});
	}
	
	#if (!flash && MODS_ALLOWED && sys)
	public static function getShader(obj:String):FlxRuntimeShader
	{
		var split:Array<String> = obj.split('.');
		var target:Dynamic = null;
		if(split.length > 1) target = LuaUtils.getVarInArray(LuaUtils.getPropertyLoop(split), split[split.length-1]);
		else target = LuaUtils.getObjectDirectly(split[0]);

		if(target == null)
		{
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.error_on_getting_shader_object_value_not_found', "Error on getting shader: Object {1} not found", [obj]), false, false, FlxColor.RED);
			return null;
		}

		var runtimeShader:FlxRuntimeShader = asRuntimeShader(target);
		if(runtimeShader != null)
			return runtimeShader;

		var shaderValue:Dynamic = Reflect.getProperty(target, 'shader');
		return asRuntimeShader(shaderValue);
	}

	static function asRuntimeShader(value:Dynamic):FlxRuntimeShader
	{
		if(value == null)
			return null;
		if(Std.isOfType(value, FlxRuntimeShader))
			return cast value;

		// Some OpenFL/Flixel builds expose a runtime shader through a generated
		// wrapper, which makes Std.isOfType() lie even though the Psych uniform
		// API is present. Accept only that complete API, not arbitrary shaders.
		if(Reflect.field(value, 'setFloat') != null
			&& Reflect.field(value, 'setInt') != null
			&& Reflect.field(value, 'setBool') != null
			&& Reflect.field(value, 'setSampler2D') != null)
			return cast value;

		return null;
	}
	#end

	#if (!flash && sys)
	static function runtimeShaderMatches(value:Dynamic, shaderName:String):Bool
	{
		if(value == null || shaderName == null)
			return false;
		var tagged:Dynamic = LuaUtils.getObjectDirectly(shaderName);
		if(tagged != null && value == tagged)
			return true;
		return Reflect.hasField(value, 'shaderName') && Reflect.field(value, 'shaderName') == shaderName;
	}

	static function cameraHasRuntimeShader(camera:FlxCamera, shaderName:String):Bool
	{
		if(camera == null || camera.filters == null)
			return false;
		for(filter in camera.filters)
			if(Std.isOfType(filter, openfl.filters.ShaderFilter)
				&& runtimeShaderMatches((cast filter : openfl.filters.ShaderFilter).shader, shaderName))
				return true;
		return false;
	}

	#if MODS_ALLOWED
	static function getCameraRuntimeShader(camera:FlxCamera, shaderName:String):FlxRuntimeShader
	{
		if (camera == null || camera.filters == null) return null;
		for (filter in camera.filters)
			if (Std.isOfType(filter, openfl.filters.ShaderFilter))
			{
				var shader:Dynamic = (cast filter : openfl.filters.ShaderFilter).shader;
				if (runtimeShaderMatches(shader, shaderName)) return asRuntimeShader(shader);
			}
		return null;
	}
	#end

	static function resolveRuntimeShader(funk:FunkinLua, shader:String, ?onError:Dynamic):FlxRuntimeShader
	{
		var existing:Dynamic = LuaUtils.getObjectDirectly(shader);
		var existingRuntimeShader:FlxRuntimeShader = asRuntimeShader(existing);
		if(existingRuntimeShader != null)
			return existingRuntimeShader;

		#if MODS_ALLOWED
		if(shaders.ErrorHandledShader.isBroken(shader))
		{
			FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.skipping_failed_shader', "Shader {1} failed before, skipping it for this session.", [shader]), false, false, FlxColor.RED);
			return null;
		}

		if(!funk.runtimeShaders.exists(shader) && !funk.initLuaShader(shader))
			return null;

		var arr:Array<String> = funk.runtimeShaders.get(shader);
		var runtimeShader:shaders.ErrorHandledShader.ErrorHandledRuntimeShader = new shaders.ErrorHandledShader.ErrorHandledRuntimeShader(shader, arr[0], arr[1]);
		if(onError != null)
			runtimeShader.onError = onError;

		if(runtimeShader.failed || shaders.ErrorHandledShader.isBroken(shader))
			return null;

		return runtimeShader;
		#else
		FunkinLua.luaTrace(Language.getPhrase('errors.script_debug.psychlua_shaderfunctions.runtime_shaders_need_mods_allowed_to_load_value', "Runtime shaders need MODS_ALLOWED to load {1}.", [shader]), false, false, FlxColor.RED);
		return null;
		#end
	}

	static function removeCameraShaderFilter(camera:FlxCamera, ?shader:String = null):Bool
	{
		if(camera == null || camera.filters == null)
			return false;

		if(shader == null || shader.length == 0)
		{
			camera.filters = [];
			return true;
		}

		var target:Dynamic = LuaUtils.getObjectDirectly(shader);
		var removed:Bool = false;
		var filters:Array<openfl.filters.BitmapFilter> = [];
		for(filter in camera.filters)
		{
			var keep:Bool = true;
			if(Std.isOfType(filter, openfl.filters.ShaderFilter))
			{
				var shaderFilter:openfl.filters.ShaderFilter = cast filter;
				var filterShader:Dynamic = shaderFilter.shader;
				if(filterShader == target)
					keep = false;
				else if(Std.isOfType(filterShader, shaders.ErrorHandledShader.ErrorHandledRuntimeShader))
				{
					var runtime:shaders.ErrorHandledShader.ErrorHandledRuntimeShader = cast filterShader;
					keep = runtime.shaderName != shader;
				}
			}

			if(keep)
				filters.push(filter);
			else
				removed = true;
		}

		camera.filters = filters;
		return removed;
	}
	#end
}
