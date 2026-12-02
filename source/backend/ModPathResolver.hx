package backend;

using StringTools;

class ModPathResolver
{
	public static function modulePath(moduleId:String):String
	{
		if (moduleId == null || moduleId.length == 0 || moduleId.length > 96
			|| !~/^[A-Za-z0-9_-]+$/.match(moduleId))
			return null;
		return 'scripts/modules/$moduleId.lua';
	}

	public static function candidates(path:String, formatVersion:Int):Array<String>
	{
		var legacy:String = normalize(path);
		if (legacy == null || (formatVersion != ModManifest.LEGACY_FORMAT && formatVersion != ModManifest.CURRENT_FORMAT))
			return [];

		if (formatVersion == ModManifest.LEGACY_FORMAT)
			return [legacy];

		var modern:String = modernPath(legacy);
		if (modern == null || modern == legacy)
			return [legacy];

		return [modern, legacy];
	}

	public static function isSafeModFolder(folder:String):Bool
	{
		if (folder == null || folder.length == 0 || folder == '.' || folder == '..')
			return false;
		var normalized:String = folder.replace('\\', '/');
		return normalized.indexOf('/') < 0 && normalized.indexOf(':') < 0 && normalized.indexOf('\x00') < 0;
	}

	public static function modernPath(path:String):String
	{
		var relative:String = normalize(path);
		if (relative == null)
			return null;
		var trailingSlash:Bool = relative.endsWith('/');
		var value:String = trailingSlash ? relative.substr(0, relative.length - 1) : relative;

		for (directory in ['images', 'fonts', 'music', 'sounds', 'videos', 'shaders'])
		{
			var prefix:String = '$directory/';
			if (value == directory)
				return 'assets/$directory/';
			if (value.startsWith(prefix))
				return 'assets/$directory/' + value.substr(prefix.length) + (trailingSlash ? '/' : '');
		}

		if (value == 'ndlls')
			return 'native/ndlls/';
		if (value.startsWith('ndlls/'))
			return 'native/ndlls/' + value.substr('ndlls/'.length) + (trailingSlash ? '/' : '');

		if (value == 'scripts')
			return 'scripts/gameplay' + (trailingSlash ? '/' : '');
		if (value.startsWith('scripts/'))
		{
			var script:String = value.substr('scripts/'.length);
			var lower:String = script.toLowerCase();
			if (lower.startsWith('globals/'))
				return 'scripts/global/' + script.substr('globals/'.length) + (trailingSlash ? '/' : '');
			if (lower == 'global' || lower.startsWith('global/'))
				return 'scripts/' + script + (trailingSlash ? '/' : '');
			if (lower == 'gameplay')
				return 'scripts/gameplay' + (trailingSlash ? '/' : '');
			if (lower == 'globalscript.lua' || lower == 'globalscript.hx')
				return 'scripts/global/' + script;
			if (lower.startsWith('states/') || lower.startsWith('substates/') || lower.startsWith('classes/')
				|| lower.startsWith('modules/') || lower.startsWith('events/') || lower.startsWith('notetypes/')
				|| lower.startsWith('modifiers/') || lower.startsWith('transitions/') || lower.startsWith('components/'))
				return 'scripts/' + script + (trailingSlash ? '/' : '');
			return 'scripts/gameplay/' + script + (trailingSlash ? '/' : '');
		}

		if (value.startsWith('custom_events/'))
			return 'scripts/events/' + value.substr('custom_events/'.length) + (trailingSlash ? '/' : '');
		if (value == 'custom_events')
			return 'scripts/events/';
		if (value.startsWith('custom_notetypes/'))
			return 'scripts/notetypes/' + value.substr('custom_notetypes/'.length) + (trailingSlash ? '/' : '');
		if (value == 'custom_notetypes')
			return 'scripts/notetypes/';

		if (value == 'data/global.hx' || value == 'data/global.lua')
			return 'scripts/global/GlobalScript.' + value.substr(value.lastIndexOf('.') + 1);

		if (value.startsWith('data/'))
		{
			var songPath:String = value.substr('data/'.length);
			var lowerSongPath:String = songPath.toLowerCase();
			if (lowerSongPath == 'events')
				return 'scripts/events/';
			if (lowerSongPath.startsWith('events/'))
				return 'scripts/events/' + songPath.substr('events/'.length) + (trailingSlash ? '/' : '');
			if (lowerSongPath == 'notes')
				return 'scripts/notetypes/';
			if (lowerSongPath.startsWith('notes/'))
				return 'scripts/notetypes/' + songPath.substr('notes/'.length) + (trailingSlash ? '/' : '');
			if (lowerSongPath == 'states')
				return 'scripts/classes/states/';
			if (lowerSongPath.startsWith('states/'))
				return 'scripts/classes/states/' + songPath.substr('states/'.length) + (trailingSlash ? '/' : '');
			if (lowerSongPath == 'substates')
				return 'scripts/classes/substates/';
			if (lowerSongPath.startsWith('substates/'))
				return 'scripts/classes/substates/' + songPath.substr('substates/'.length) + (trailingSlash ? '/' : '');
			if (lowerSongPath == 'scripts')
				return 'scripts/gameplay/';
			if (lowerSongPath.startsWith('scripts/'))
				return 'scripts/gameplay/' + songPath.substr('scripts/'.length) + (trailingSlash ? '/' : '');
			if (lowerSongPath == 'characters')
				return 'gameplay/characters/';
			if (lowerSongPath.startsWith('characters/'))
			{
				var characterFile:String = songPath.substr('characters/'.length);
				var dot:Int = characterFile.lastIndexOf('.');
				var extension:String = dot > 0 ? characterFile.substr(dot).toLowerCase() : '';
				if (extension == '.json')
					return 'gameplay/characters/' + characterFile.substr(0, dot) + '/character.json';
				if (extension == '.lua' || extension == '.hx')
				{
					var characterId:String = characterFile.substr(0, dot);
					return 'gameplay/characters/$characterId/scripts/$characterFile';
				}
			}
			if (lowerSongPath == 'stages')
				return 'gameplay/stages/';
			if (lowerSongPath.startsWith('stages/'))
			{
				var stageFile:String = songPath.substr('stages/'.length);
				var dot:Int = stageFile.lastIndexOf('.');
				var extension:String = dot > 0 ? stageFile.substr(dot).toLowerCase() : '';
				if (extension == '.json')
					return 'gameplay/stages/' + stageFile.substr(0, dot) + '/stage.json';
				if (extension == '.lua' || extension == '.hx')
				{
					var stageId:String = stageFile.substr(0, dot);
					return 'gameplay/stages/$stageId/scripts/$stageFile';
				}
			}
			var separator:Int = songPath.indexOf('/');
			if (separator > 0)
			{
				var song:String = songPath.substr(0, separator);
				var file:String = songPath.substr(separator + 1);
				var lowerFile:String = file.toLowerCase();
				if (file.length == 0)
					return 'gameplay/songs/$song/scripts/';
				if (lowerFile.endsWith('.lua') || lowerFile.endsWith('.hx'))
					return 'gameplay/songs/$song/scripts/$file';
				if (lowerFile == 'song_meta.json')
					return 'gameplay/songs/$song/metadata.json';
				return 'gameplay/songs/$song/charts/$file';
			}
			if (trailingSlash && songPath.length > 0)
				return 'gameplay/songs/$songPath/scripts/';
		}

		if (value == 'songs')
			return 'gameplay/songs/';
		if (value.startsWith('songs/'))
		{
			var songPath:String = value.substr('songs/'.length);
			var separator:Int = songPath.indexOf('/');
			if (separator < 0)
				return 'gameplay/songs/$songPath/audio/';

			var song:String = songPath.substr(0, separator);
			var file:String = songPath.substr(separator + 1);
			var lowerFile:String = file.toLowerCase();
			if (lowerFile == 'charts')
				return 'gameplay/songs/$song/charts/';
			if (lowerFile == 'scripts')
				return 'gameplay/songs/$song/scripts/';
			if (lowerFile == 'song' || lowerFile == 'audio')
				return 'gameplay/songs/$song/audio/';
			if (lowerFile == 'meta.json')
				return 'gameplay/songs/$song/metadata.json';
			if (lowerFile == 'events.json')
				return 'gameplay/songs/$song/charts/events.json';
			if (lowerFile.startsWith('charts/'))
				return 'gameplay/songs/$song/charts/' + file.substr('charts/'.length) + (trailingSlash ? '/' : '');
			if (lowerFile.startsWith('scripts/'))
				return 'gameplay/songs/$song/scripts/' + file.substr('scripts/'.length) + (trailingSlash ? '/' : '');
			if (lowerFile.startsWith('song/'))
				file = file.substr('song/'.length);
			else if (lowerFile.startsWith('audio/'))
				file = file.substr('audio/'.length);

			return 'gameplay/songs/$song/audio/$file' + (trailingSlash ? '/' : '');
		}

		if (value == 'characters')
			return 'gameplay/characters/';
		if (value.startsWith('characters/'))
		{
			var characterPath:String = value.substr('characters/'.length);
			var dot:Int = characterPath.lastIndexOf('.');
			var extension:String = dot > 0 ? characterPath.substr(dot).toLowerCase() : '';
			if (extension == '.json')
				return 'gameplay/characters/' + characterPath.substr(0, dot) + '/character.json';
			if (characterPath.indexOf('/') < 0 && (extension == '.lua' || extension == '.hx'))
			{
				var id:String = characterPath.substr(0, dot);
				return 'gameplay/characters/$id/scripts/$id$extension';
			}
			return value;
		}

		if (value == 'stages')
			return 'gameplay/stages/';
		if (value.startsWith('stages/'))
		{
			var stagePath:String = value.substr('stages/'.length);
			var dot:Int = stagePath.lastIndexOf('.');
			var extension:String = dot > 0 ? stagePath.substr(dot).toLowerCase() : '';
			if (extension == '.json')
				return 'gameplay/stages/' + stagePath.substr(0, dot) + '/stage.json';
			if (stagePath.indexOf('/') < 0 && (extension == '.lua' || extension == '.hx'))
			{
				var id:String = stagePath.substr(0, dot);
				return 'gameplay/stages/$id/scripts/$id$extension';
			}
		}

		if (value == 'weeks')
			return 'gameplay/weeks/';
		if (value.startsWith('weeks/'))
			return 'gameplay/weeks/' + value.substr('weeks/'.length) + (trailingSlash ? '/' : '');

		if (value == 'data/settings.json')
			return 'config/settings.json';
		if (value == 'data/achievements.json')
			return 'achievements/achievements.json';

		return value + (trailingSlash ? '/' : '');
	}

	static function normalize(path:String):String
	{
		if (path == null)
			return null;

		var value:String = path.replace('\\', '/');
		if (value.indexOf(':') >= 0 || value.indexOf('\x00') >= 0)
			return null;
		while (value.startsWith('/'))
			value = value.substr(1);
		if (value.length == 0)
			return null;

		var parts:Array<String> = value.split('/');
		var normalizedParts:Array<String> = [];
		for (part in parts)
		{
			if (part == '..' || part == '.')
				return null;
			if (part.length > 0)
				normalizedParts.push(part);
		}

		if (normalizedParts.length == 0)
			return null;

		return normalizedParts.join('/') + (value.endsWith('/') ? '/' : '');
	}
}
