package backend;

/** Detects a stalled update without treating ordinary dropped frames as stalls. */
class SongStallGuard
{
	public static inline final MIN_STALL_SECONDS:Float = 0.35;
	static inline final MIN_DRIFT_MS:Float = 180;
	static inline final AUDIO_TOLERANCE_MS:Float = 150;

	public static function shouldRecover(wallSeconds:Float, previousAudioMs:Float, audioMs:Float,
			songPositionMs:Float, songOffsetMs:Float, playbackRate:Float):Bool
	{
		if (!Math.isFinite(wallSeconds) || !Math.isFinite(previousAudioMs) || !Math.isFinite(audioMs)
			|| !Math.isFinite(songPositionMs) || !Math.isFinite(songOffsetMs) || !Math.isFinite(playbackRate)
			|| wallSeconds < MIN_STALL_SECONDS || playbackRate <= 0 || previousAudioMs < 0)
			return false;

		final expectedAdvance = wallSeconds * 1000 * playbackRate;
		final advance = audioMs - previousAudioMs;
		final tolerance = Math.max(AUDIO_TOLERANCE_MS, expectedAdvance * 0.3);
		if (advance <= 0 || Math.abs(advance - expectedAdvance) > tolerance)
			return false;

		final drift = audioMs + songOffsetMs - songPositionMs;
		return drift >= MIN_DRIFT_MS && drift >= expectedAdvance - tolerance && drift <= expectedAdvance + tolerance;
	}
}
