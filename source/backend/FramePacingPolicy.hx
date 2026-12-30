package backend;

typedef FramePacingPlan = {
	var limitMode:String;
	var fixedTimestep:Bool;
	var updateRate:Int;
	var drawRate:Int;
	var windowRate:Int;
	var vsync:Bool;
}

class FramePacingPolicy
{
	public static inline var MAX_RATE:Int = 1000;
	public static final LIMIT_MODES:Array<String> = ['Capped', 'VSync', 'Uncapped'];

	public static function normalizeLimitMode(mode:String):String
	{
		return switch (mode == null ? '' : mode.toLowerCase())
		{
			case 'vsync': 'VSync';
			case 'uncapped': 'Uncapped';
			default: 'Capped';
		};
	}

	public static function migrateLimitMode(saved:Dynamic, oldVSync:Bool, oldUncapped:Bool):String
	{
		if (saved != null)
			return normalizeLimitMode(Std.string(saved));
		if (oldUncapped) return 'Uncapped';
		return oldVSync ? 'VSync' : 'Capped';
	}

	public static function normalizeTimingMode(mode:String):String
	{
		return switch (mode == null ? '' : mode.toLowerCase())
		{
			case 'rework': 'Rework';
			case 'fixed': 'Fixed';
			case 'interpolated': 'Interpolated';
			default: 'Psych';
		};
	}

	public static function migrateTimingMode(saved:Dynamic, oldRework:Bool):String
	{
		return saved != null ? normalizeTimingMode(Std.string(saved)) : (oldRework ? 'Rework' : 'Psych');
	}

	public static function plan(limitMode:String, timingMode:String, fps:Int, refreshRate:Int, mobile:Bool):FramePacingPlan
	{
		var limit = normalizeLimitMode(limitMode);
		timingMode = normalizeTimingMode(timingMode);
		var rate = Std.int(Math.max(30, Math.min(MAX_RATE, fps)));
		if (limit != 'Capped')
			return {limitMode: limit, fixedTimestep: false, updateRate: MAX_RATE, drawRate: MAX_RATE, windowRate: MAX_RATE, vsync: limit == 'VSync'};

		if (timingMode == 'Rework')
			return {limitMode: limit, fixedTimestep: false, updateRate: 60, drawRate: 60, windowRate: rate, vsync: false};

		var draw = rate;
		if (timingMode == 'Interpolated' && !mobile && refreshRate > 0)
			draw = Std.int(Math.max(rate, Math.min(refreshRate, Math.min(MAX_RATE, rate * 2))));
		return {limitMode: limit, fixedTimestep: timingMode != 'Psych', updateRate: rate, drawRate: draw, windowRate: draw, vsync: false};
	}
}
