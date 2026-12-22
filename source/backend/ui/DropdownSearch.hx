package backend.ui;

class DropdownSearch
{
	public static function filter(options:Array<String>, query:String):Array<Int>
	{
		var result:Array<Int> = [];
		if (options == null) return result;
		var needle = query == null ? '' : StringTools.trim(query).toLowerCase();
		for (i in 0...options.length)
		{
			var label = options[i];
			if (label != null && (needle.length == 0 || label.toLowerCase().indexOf(needle) >= 0)) result.push(i);
		}
		return result;
	}
}
