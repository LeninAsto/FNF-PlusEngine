package backend;

class TapOffsetCalibration
{
	public static inline final MIN_TAPS:Int = 8;
	static inline final MAX_TAPS:Int = 24;
	static inline final MAX_DEVIATION:Float = 35;

	public var samples(default, null):Array<Float> = [];
	public var complete(default, null):Bool = false;
	public var deviation(default, null):Float = 0;
	var lastBeat:Null<Int> = null;
	var lastSongTime:Float = -1;

	public function new() {}

	public function reset():Void
	{
		samples.resize(0);
		complete = false;
		deviation = 0;
		lastBeat = null;
		lastSongTime = -1;
	}

	public function tap(songTime:Float, beatLength:Float):Null<Int>
	{
		if (!Math.isFinite(songTime) || !Math.isFinite(beatLength) || songTime < 0 || beatLength <= 0) return null;
		if (complete) reset();
		if (lastSongTime >= 0 && songTime < lastSongTime - beatLength) lastBeat = null;
		lastSongTime = songTime;
		final beat = Math.round(songTime / beatLength);
		if (lastBeat == beat) return null;
		lastBeat = beat;
		samples.push(songTime - beat * beatLength);
		if (samples.length > MAX_TAPS) samples.shift();
		if (samples.length < MIN_TAPS) return null;

		final center = median(samples);
		final deviations = [for (sample in samples) Math.abs(sample - center)];
		deviation = median(deviations);
		if (deviation > MAX_DEVIATION) return null;

		final threshold = Math.max(20, deviation * 3);
		final inliers = [for (sample in samples) if (Math.abs(sample - center) <= threshold) sample];
		if (inliers.length < MIN_TAPS) return null;
		complete = true;
		return Math.round(median(inliers));
	}

	static function median(values:Array<Float>):Float
	{
		final sorted = values.copy();
		sorted.sort((a, b) -> a < b ? -1 : (a > b ? 1 : 0));
		final mid = Std.int(sorted.length / 2);
		return sorted.length % 2 == 0 ? (sorted[mid - 1] + sorted[mid]) * 0.5 : sorted[mid];
	}
}
