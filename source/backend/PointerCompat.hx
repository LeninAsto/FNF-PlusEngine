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
			return null;

		if (camera == null)
			camera = FlxG.camera;
		if (camera == null)
			return null;

		if (camera.view == null || camera.scroll == null)
			return null;

		if (camera.zoom == 0)
			return null;

		final point = pointer.getViewPosition(camera, result);
		if (point == null)
			return null;

		final zoomCompensation:Float = (camera.zoom - camera.initialZoom) / camera.zoom;
		point.x += 0.5 * camera.width * zoomCompensation;
		point.y += 0.5 * camera.height * zoomCompensation;
		return point;
	}
}
