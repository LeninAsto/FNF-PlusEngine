package modchart.zoros;

/** Time offsets for the two endpoints of a chart sustain segment. */
class SustainTiming
{
    public static inline function startOffset(step:Float, downscroll:Bool):Float
        return downscroll ? -step : 0;

    public static inline function endOffset(step:Float, downscroll:Bool):Float
        return downscroll ? step : -step;

    public static inline function distance(songTime:Float, noteTime:Float, offset:Float, speed:Float, noteSpeed:Float):Float
        return (songTime - noteTime + offset) * speed * noteSpeed;
}
