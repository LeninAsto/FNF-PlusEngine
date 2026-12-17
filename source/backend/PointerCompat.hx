package backend;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.input.FlxPointer;
import flixel.math.FlxPoint;

class PointerCompat
{
	public static function legacyScreenPosition(pointer:FlxPointer, ?camera:FlxCamera, ?result:FlxPoint):FlxPoint
	{
		if (pointer == null)
			return invalidPosition(result);

		if (camera == null)
			camera = FlxG.camera;
		if (camera == null)
			return invalidPosition(result);

		if (camera.flashSprite == null || camera.scroll == null)
			return invalidPosition(result);

		if (camera.zoom == 0)
			return invalidPosition(result);

		final point = pointer.getViewPosition(camera, result);
		if (point == null)
			return invalidPosition(result);

		final zoomCompensation:Float = (camera.zoom - camera.initialZoom) / camera.zoom;
		point.x += 0.5 * camera.width * zoomCompensation;
		point.y += 0.5 * camera.height * zoomCompensation;
		return point;
	}

	private static inline function invalidPosition(result:FlxPoint):FlxPoint
		return (result != null ? result : FlxPoint.get()).set(-1000000000, -1000000000);
}
