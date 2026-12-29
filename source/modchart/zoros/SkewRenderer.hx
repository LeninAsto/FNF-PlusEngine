package modchart.zoros;

import flixel.FlxCamera;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxFrame.FlxFrameAngle;
import flixel.math.FlxMatrix;
import flixel.math.FlxPoint;

/** Draws a sprite with the skew values used by Modcharting Tools. */
class SkewRenderer {
    static final matrix = new FlxMatrix();
    static final skewMatrix = new FlxMatrix();

    public static function draw(sprite:FlxSprite, camera:FlxCamera, skew:FlxPoint):Void {
        @:privateAccess {
            var frame = sprite._frame;
            frame.prepareMatrix(matrix, FlxFrameAngle.ANGLE_0, sprite.checkFlipX(), sprite.checkFlipY());
            matrix.translate(-sprite.origin.x, -sprite.origin.y);
            matrix.scale(sprite.scale.x, sprite.scale.y);
            if (sprite.bakedRotationAngle <= 0 && sprite.angle != 0) matrix.rotate(sprite.angle * Math.PI / 180);
            skewMatrix.identity();
            skewMatrix.b = skew.y * Math.PI / 180;
            skewMatrix.c = skew.x * Math.PI / 180;
            matrix.concat(skewMatrix);
            var screen = sprite.getScreenPosition(camera).subtract(sprite.offset);
            screen.add(sprite.origin.x, sprite.origin.y);
            matrix.translate(screen.x, screen.y);
            screen.put();
            if (sprite.isPixelPerfectRender(camera)) { matrix.tx = Math.round(matrix.tx); matrix.ty = Math.round(matrix.ty); }
            camera.drawPixels(frame, sprite.framePixels, matrix, sprite.colorTransform, sprite.blend, sprite.antialiasing, sprite.shader);
        }
    }
}
