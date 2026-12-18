package backend.native;

#if macro
import haxe.macro.Context;
import haxe.macro.Expr;

class NativeCrashMacro
{
	public static function includeHeader():Array<Field>
	{
		var path = sys.FileSystem.fullPath(Context.resolvePath('backend/native/NativeCrashHandler.h')).split('\\').join('/');
		var include = '#include "$path"';
		Context.getLocalClass().get().meta.add(':cppFileCode', [macro $v{include}], Context.currentPos());
		return Context.getBuildFields();
	}
}
#end
