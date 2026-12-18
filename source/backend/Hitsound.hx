package backend;

import objects.Note;

class Hitsound
{
	public static function playKey():Void
	{
		if (ClientPrefs.data.hitsoundEnabled && ClientPrefs.data.hitsoundMode == 'Keys')
			FlxG.sound.play(Paths.sound('hitsound'));
	}

	public static function playNote(note:Note):Void
	{
		if (note == null || note.hitsoundDisabled || (note.isSustainNote && !note.hitsoundForce))
			return;
		if (!note.hitsoundForce && (!ClientPrefs.data.hitsoundEnabled || ClientPrefs.data.hitsoundMode != 'Notes'))
			return;
		var volume = note.hitsoundVolume;
		if (volume > 0)
			FlxG.sound.play(Paths.sound(note.hitsound), volume);
	}
}
