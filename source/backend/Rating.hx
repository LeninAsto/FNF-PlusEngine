package backend;

import backend.ClientPrefs;

class Rating
{
	public var name:String = '';
	public var image:String = '';
	public var hitWindow:Null<Float> = 0.0; // ms

	public var ratingMod:Float = 1;

	public var score:Int = 500;
	public var noteSplash:Bool = true;
	public var hits:Int = 0;

	public function new(name:String)
	{
		this.name = name;
		this.image = name;
		this.hitWindow = 0;

		var window:String = name + 'Window';
		try
		{
			this.hitWindow = Reflect.field(ClientPrefs.data, window);
		}
		catch (e)
			FlxG.log.error(e);
	}

	public static function loadDefault():Array<Rating>
	{
		var ratingsData:Array<Rating> = [];

		if (ClientPrefs.data.usePeakRating)
		{
			var peak = new Rating('peak');
			peak.hitWindow = ClientPrefs.data.peakWindow;
			ratingsData.push(peak);
		}

		var isCodenameSystem:Bool = (ClientPrefs.data.systemScoreMultiplier == 'Codename'); // Check if it the System Score Multiplier was Codename

		var rating:Rating = new Rating('sick');
		rating.ratingMod = ClientPrefs.data.usePeakRating ? 0.9 : 1;
		rating.score = isCodenameSystem ? 300 : 350;
		rating.noteSplash = true;
		ratingsData.push(rating);

		var rating:Rating = new Rating('good');
		rating.ratingMod = 0.67;
		rating.score = 200;
		rating.noteSplash = false;
		ratingsData.push(rating);

		var rating:Rating = new Rating('bad');
		rating.ratingMod = 0.34;
		rating.score = 100;
		rating.noteSplash = false;
		ratingsData.push(rating);

		var rating:Rating = new Rating('shit');
		rating.ratingMod = 0;
		rating.score = 50;
		rating.noteSplash = false;
		ratingsData.push(rating);

		return ratingsData;
	}

	public static function getByName(ratingsData:Array<Rating>, name:String):Rating
	{
		if (ratingsData == null)
			return null;

		for (rating in ratingsData)
			if (rating != null && rating.name == name)
				return rating;

		return null;
	}

	public static function getHits(ratingsData:Array<Rating>, name:String):Int
	{
		var rating:Rating = getByName(ratingsData, name);
		return rating != null ? rating.hits : 0;
	}

	public static function fullCombo(peaks:Int, sicks:Int, goods:Int, bads:Int, shits:Int, peakEnabled:Bool):String
	{
		if (bads > 0 || shits > 0) return 'FC';
		if (goods > 0) return 'GFC';
		if (sicks > 0) return 'SFC';
		if (peakEnabled && peaks > 0) return 'PFC';
		return '';
	}

	public static function fullComboFromRatings(ratings:Array<Rating>, peakEnabled:Bool):String
	{
		var peaks = 0; var sicks = 0; var goods = 0; var bads = 0; var shits = 0;
		if (ratings != null) for (rating in ratings) if (rating != null) switch (rating.name) {
			case 'peak': peaks = rating.hits;
			case 'sick': sicks = rating.hits;
			case 'good': goods = rating.hits;
			case 'bad': bads = rating.hits;
			case 'shit': shits = rating.hits;
		}
		return fullCombo(peaks, sicks, goods, bads, shits, peakEnabled);
	}

	public static function getIndex(ratingsData:Array<Rating>, name:String):Int
	{
		if (ratingsData == null)
			return -1;

		for (i in 0...ratingsData.length)
			if (ratingsData[i] != null && ratingsData[i].name == name)
				return i;

		return -1;
	}
}

