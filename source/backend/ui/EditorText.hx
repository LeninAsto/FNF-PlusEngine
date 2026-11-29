package backend.ui;

import flixel.text.FlxText;
import flixel.text.FlxText.FlxTextAlign;
import flixel.text.FlxText.FlxTextBorderStyle;
import flixel.util.FlxColor;

class EditorText extends FlxText
{
    var originalFont:String;
    var ready:Bool = false;

    public function new(x:Float = 0, y:Float = 0, fieldWidth:Float = 0, ?text:String, size:Int = 8, embeddedFont:Bool = true)
    {
        super(x, y, fieldWidth, text, size, embeddedFont);
        originalFont = font;
        ready = embeddedFont;
        updateLanguageFont(text);
    }

    override function set_text(value:String):String
    {
        var result = super.set_text(value);
        if (ready) updateLanguageFont(value);
        return result;
    }

    override function setFormat(?Font:String, Size:Int = 8, Color:FlxColor = FlxColor.WHITE, ?Alignment:FlxTextAlign,
        ?BorderStyle:FlxTextBorderStyle, BorderColor:FlxColor = FlxColor.TRANSPARENT, EmbeddedFont:Bool = true):FlxText
    {
        var result = super.setFormat(Font, Size, Color, Alignment, BorderStyle, BorderColor, EmbeddedFont);
        if (ready && EmbeddedFont)
        {
            originalFont = font;
            updateLanguageFont(text);
        }
        return result;
    }

    function updateLanguageFont(value:String):Void
    {
        if (!ready) return;
        var needsFallback = false;
        if (value != null)
            for (i in 0...value.length)
                if (value.charCodeAt(i) > 0x024F)
                {
                    needsFallback = true;
                    break;
                }
        font = needsFallback ? Language.getFontForText(value) : originalFont;
    }
}
