package backend;

import backend.Song;
import objects.Note;

typedef BPMChangeEvent =
{
	var stepTime:Float;
	var songTime:Float;
	var bpm:Float;
	@:optional var stepCrochet:Float;
}

class Conductor
{
	public static var bpm(default, set):Float = 100;
	public static var crochet:Float = ((60 / bpm) * 1000); // beats in milliseconds
	public static var stepCrochet:Float = crochet / 4; // steps in milliseconds
	public static var songPosition:Float = 0;
	public static var offset:Float = 0;

	// public static var safeFrames:Int = 10;
	public static var safeZoneOffset:Float = 0; // is calculated in create(), is safeFrames in milliseconds

	public static var bpmChangeMap:Array<BPMChangeEvent> = [];

	public static function judgeNote(arr:Array<Rating>, diff:Float = 0):Rating // die
	{
		if (arr == null || arr.length == 0)
			return null;

		final last:Int = arr.length - 1;
		for (i in 0...last) // skips last window (Shit)
			if (diff <= arr[i].hitWindow)
				return arr[i];

		return arr[last];
	}

	public static function getCrotchetAtTime(time:Float)
	{
		var lastChange = getBPMFromSeconds(time);
		return lastChange.stepCrochet * 4;
	}

	public static function getBPMFromSeconds(time:Float)
	{
		var lastChange:BPMChangeEvent = null;
		final map = Conductor.bpmChangeMap;
		final len = map.length;
		for (i in 0...len)
		{
			final evt = map[i];
			if (time >= evt.songTime)
				lastChange = evt;
			else
				break;
		}

		return lastChange != null ? lastChange : defaultBPMChange();
	}

	public static function getBPMFromStep(step:Float)
	{
		var lastChange:BPMChangeEvent = null;
		final map = Conductor.bpmChangeMap;
		final len = map.length;
		for (i in 0...len)
		{
			final evt = map[i];
			if (evt.stepTime <= step)
				lastChange = evt;
			else
				break;
		}

		return lastChange != null ? lastChange : defaultBPMChange();
	}

	static function defaultBPMChange():BPMChangeEvent
	{
		return {stepTime: 0, songTime: 0, bpm: bpm, stepCrochet: stepCrochet};
	}

	/** Finds the last change at or before time in a map sorted by songTime. */
	public static function findBPMChangeIndex(map:Array<BPMChangeEvent>, time:Float):Int
	{
		var low:Int = 0;
		var high:Int = map.length;
		while (low < high)
		{
			var mid:Int = (low + high) >> 1;
			if (map[mid].songTime <= time)
				low = mid + 1;
			else
				high = mid;
		}
		return low - 1;
	}

	public static function beatToSeconds(beat:Float):Float
	{
		var step = beat * 4;
		var lastChange = getBPMFromStep(step);
		var stepLength:Float = lastChange.stepCrochet;
		return lastChange.songTime + ((step - lastChange.stepTime) * stepLength);
	}

	public static function getStep(time:Float)
	{
		var lastChange = getBPMFromSeconds(time);
		return lastChange.stepTime + (time - lastChange.songTime) / lastChange.stepCrochet;
	}

	public static function getStepRounded(time:Float)
	{
		var lastChange = getBPMFromSeconds(time);
		return Math.floor(lastChange.stepTime + (time - lastChange.songTime) / lastChange.stepCrochet);
	}

	public static function getBeat(time:Float)
	{
		return getStep(time) / 4;
	}

	public static function getBeatRounded(time:Float):Int
	{
		return Math.floor(getStepRounded(time) / 4);
	}

	public static inline function preciseBPM(song:SwagSong):Bool
		return song != null && song.bpmSettings != null && song.bpmSettings.mode == 'precise';

	public static function mapBPMChanges(song:SwagSong, ?externalEvents:Array<Dynamic>):Void
	{
		bpmChangeMap = buildBPMChanges(song, externalEvents);
	}

	public static function buildBPMChanges(song:SwagSong, ?externalEvents:Array<Dynamic>):Array<BPMChangeEvent>
	{
		var events:Array<{time:Float, bpm:Float, order:Int}> = [];
		var sources:Array<Array<Dynamic>> = [song.events];
		if (preciseBPM(song) && externalEvents != null) sources.push(externalEvents);
		for (source in sources)
		if (source != null)
			for (event in source)
				if (event != null && event.length >= 2 && event[1] != null)
					for (data in (cast event[1]:Array<Dynamic>))
						if (data != null && data.length >= 2 && (Std.string(data[0]) == 'Change BPM'
							|| (preciseBPM(song) && Std.string(data[0]) == 'BPM Change')))
						{
							var value = Std.parseFloat(Std.string(data[1]));
							var time:Float = event[0];
							if (Math.isFinite(value) && value > 0 && Math.isFinite(time) && time >= 0)
								events.push({time: time, bpm: value, order: events.length});
						}
		events.sort((a, b) -> a.time < b.time ? -1 : (a.time > b.time ? 1 : a.order - b.order));

		var initialBpm = Math.isFinite(song.bpm) && song.bpm > 0 ? song.bpm : 100;
		var result:Array<BPMChangeEvent> = [{stepTime: 0, songTime: 0, bpm: initialBpm, stepCrochet: calculateCrochet(initialBpm) / 4}];
		var currentBpm = initialBpm;
		var currentTime:Float = 0;
		var currentStep:Float = 0;
		var sectionStep:Float = 0;
		var eventIndex = 0;
		var sections = song.notes != null ? song.notes : [];
		var sectionPriority = preciseBPM(song) && song.bpmSettings.sameTimePriority == 'section';
		var boundaryEpsilon:Float = preciseBPM(song) ? 0.0000001 : 0;
		for (i in 0...sections.length)
		{
			var sectionTime = currentTime + (sectionStep - currentStep) * calculateCrochet(currentBpm) / 4;
			while (eventIndex < events.length && events[eventIndex].time < sectionTime - boundaryEpsilon)
			{
				var event = events[eventIndex++];
				currentStep += (event.time - currentTime) / (calculateCrochet(currentBpm) / 4);
				currentTime = event.time;
				currentBpm = event.bpm;
				result.push({stepTime: currentStep, songTime: currentTime, bpm: currentBpm, stepCrochet: calculateCrochet(currentBpm) / 4});
				sectionTime = currentTime + (sectionStep - currentStep) * calculateCrochet(currentBpm) / 4;
			}
			currentTime = sectionTime;
			currentStep = sectionStep;
			var section = sections[i];
			var sectionChanges = section != null && section.changeBPM == true && section.bpm != null && Math.isFinite(section.bpm) && section.bpm > 0;
			if (sectionChanges && !sectionPriority)
			{
				currentBpm = section.bpm;
				result.push({stepTime: currentStep, songTime: currentTime, bpm: currentBpm, stepCrochet: calculateCrochet(currentBpm) / 4});
			}
			while (eventIndex < events.length && Math.abs(events[eventIndex].time - currentTime) <= boundaryEpsilon)
			{
				currentBpm = events[eventIndex++].bpm;
				result.push({stepTime: currentStep, songTime: currentTime, bpm: currentBpm, stepCrochet: calculateCrochet(currentBpm) / 4});
			}
			if (sectionChanges && sectionPriority)
			{
				currentBpm = section.bpm;
				result.push({stepTime: currentStep, songTime: currentTime, bpm: currentBpm, stepCrochet: calculateCrochet(currentBpm) / 4});
			}
			sectionStep += Math.round(getSectionBeats(song, i) * 4);
		}
		while (eventIndex < events.length)
		{
			var event = events[eventIndex++];
			currentStep += (event.time - currentTime) / (calculateCrochet(currentBpm) / 4);
			currentTime = event.time;
			currentBpm = event.bpm;
			result.push({stepTime: currentStep, songTime: currentTime, bpm: currentBpm, stepCrochet: calculateCrochet(currentBpm) / 4});
		}
		return result;
	}

	static function getSectionBeats(song:SwagSong, section:Int)
	{
		var val:Null<Float> = null;
		if (song.notes[section] != null)
			val = song.notes[section].sectionBeats;
		return val != null ? val : 4;
	}

	inline public static function calculateCrochet(bpm:Float)
	{
		return (60 / bpm) * 1000;
	}

	public static function set_bpm(newBPM:Float):Float
	{
		bpm = newBPM;
		crochet = calculateCrochet(bpm);
		stepCrochet = crochet / 4;

		return bpm = newBPM;
	}
}

