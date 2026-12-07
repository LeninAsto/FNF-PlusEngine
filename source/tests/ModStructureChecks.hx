package tests;

import backend.ModManifest;
import backend.ModPathResolver;

class ModStructureChecks
{
	public static function main():Void
		run();

	public static function run():Void
	{
		@:privateAccess assertEquals('music/freakyMenu', backend.Paths.soundAssetKey('../music/freakyMenu'), 'legacy sound resolves the music folder');
		@:privateAccess assertEquals('music/subdir/track', backend.Paths.soundAssetKey('..\\music\\subdir\\track'), 'legacy Windows separators resolve');
		@:privateAccess assertEquals('sounds/../music/../../outside', backend.Paths.soundAssetKey('../music/../../outside'), 'unsafe sound path is not rewritten');
		@:privateAccess assertEquals('sounds/pause', backend.Paths.soundAssetKey('pause'), 'normal sounds retain their folder');
		#if (sys && MODS_ALLOWED)
		if (Sys.getEnv('PLUS_TEST_PAUSE_MUSIC') == '1')
		{
			var previousMod = backend.Mods.currentModDirectory;
			backend.Mods.currentModDirectory = 'Corruption NULL DEMO Psych Engine Port Optimizado';
			var path = backend.Paths.getPath('music/freakyMenu.ogg', SOUND);
			assertTrue(path.indexOf(backend.Mods.currentModDirectory) >= 0 && sys.FileSystem.exists(path), 'pause music must resolve inside the active mod');
			assertTrue(backend.Paths.sound('../music/freakyMenu') == backend.Paths.music('freakyMenu'), 'legacy playSound must load the mod music');
			backend.Mods.currentModDirectory = previousMod;
		}
		#end
		assertEquals(ModManifest.LEGACY_FORMAT, ModManifest.formatVersion(null), 'missing manifest version defaults to legacy');
		assertEquals(1, ModManifest.formatVersion({formatVersion: 1}), 'format v1 is accepted');
		assertEquals(2, ModManifest.formatVersion({formatVersion: 2}), 'format v2 is accepted');
		assertEquals(-1, ModManifest.formatVersion({formatVersion: 3}), 'unknown format version is rejected');
		assertEquals(-1, ModManifest.formatVersion({formatVersion: 'invalid'}), 'invalid format version is rejected');
		assertEquals(-1, ModManifest.formatVersion({formatVersion: '2'}), 'format version must be numeric');
		assertEquals(null, ModManifest.validationError({}), 'an empty manifest remains legacy-compatible');
		assertEquals(null, ModManifest.validationError({
			id: 'sample-mod',
			name: 'Sample Mod',
			version: '1.0.0',
			formatVersion: 2,
			windowTitle: 'Sample Mod - Plus Engine',
			runsGlobally: false
		}), 'valid v2 manifest is accepted');
		assertTrue(ModManifest.validationError({
			id: '../sample',
			version: '1.0.0',
			formatVersion: 2
		}) != null, 'unsafe v2 mod identifier is rejected');
		assertTrue(ModManifest.validationError({
			id: 'sample-mod',
			version: 1,
			formatVersion: 2
		}) != null, 'invalid v2 version type is rejected');
		assertTrue(ModManifest.validationError({
			id: 'sample-mod',
			version: '1.0.0',
			formatVersion: 2,
			runsGlobally: 'false'
		}) != null, 'invalid v2 boolean type is rejected');
		assertTrue(ModManifest.validationError({
			id: 'sample-mod',
			version: '1.0.0',
			formatVersion: 2,
			windowTitle: 123
		}) != null, 'invalid v2 windowTitle type is rejected');

		assertPaths(['images/character.png'], ModPathResolver.candidates('images/character.png', 1), 'legacy paths stay unchanged');
		assertPaths(['assets/images/character.png', 'images/character.png'],
			ModPathResolver.candidates('images/character.png', 2), 'v2 asset path prefers modern with legacy fallback');
		assertPaths(['scripts/gameplay/', 'scripts/'],
			ModPathResolver.candidates('scripts/', 2), 'v2 gameplay script directory has a legacy fallback');
		assertPaths(['assets/images/', 'images/'],
			ModPathResolver.candidates('images/', 2), 'asset directories map without duplicate separators');
		assertPaths(['assets/images/icons/tails.png', 'images/icons/tails.png'],
			ModPathResolver.candidates('images/icons/tails.png', 2), 'V2 health icons map under mod assets');
		assertEquals(0, ModPathResolver.candidates('images/a.png', 3).length, 'unsupported format has no paths');
		assertEquals('scripts/modules/ModchartHelper.lua', ModPathResolver.modulePath('ModchartHelper'),
			'module ids resolve within the module directory');
		assertEquals(null, ModPathResolver.modulePath('../outside'), 'module traversal is rejected');
		assertEquals(null, ModPathResolver.modulePath('folder/module'), 'module ids cannot select paths');
		assertEquals('gameplay/songs/bopeebo/charts/hard.json',
			ModPathResolver.modernPath('data/bopeebo/hard.json'), 'song charts map to content charts');
		assertEquals('gameplay/songs/bopeebo/metadata.json',
			ModPathResolver.modernPath('data/bopeebo/song_meta.json'), 'song metadata maps to the v2 manifest');
		assertEquals('gameplay/songs/bopeebo/scripts/main.lua',
			ModPathResolver.modernPath('data/bopeebo/main.lua'), 'song scripts map to the song context');
		assertEquals('gameplay/songs/bopeebo/scripts/',
			ModPathResolver.modernPath('data/bopeebo/'), 'song script directories map to the song context');
		assertEquals('gameplay/songs/bopeebo/audio/Inst.ogg',
			ModPathResolver.modernPath('songs/bopeebo/Inst.ogg'), 'song audio maps to the audio package');
		assertEquals('gameplay/songs/bopeebo/audio/',
			ModPathResolver.modernPath('songs/bopeebo/'), 'song audio directories map to the audio package');
		assertEquals('gameplay/songs/genesis/audio/Inst.ogg',
			ModPathResolver.modernPath('songs/genesis/song/Inst.ogg'), 'Codename song stems flatten into the V2 audio package');
		assertEquals('gameplay/songs/genesis/charts/hard.json',
			ModPathResolver.modernPath('songs/genesis/charts/hard.json'), 'Codename chart folders map to V2 charts');
		assertEquals('gameplay/songs/genesis/charts/',
			ModPathResolver.modernPath('songs/genesis/charts/'), 'Codename chart directories map to V2 charts');
		assertEquals('gameplay/songs/genesis/charts/events.json',
			ModPathResolver.modernPath('songs/genesis/events.json'), 'standalone song events map beside V2 charts');
		assertEquals('gameplay/songs/genesis/metadata.json',
			ModPathResolver.modernPath('songs/genesis/meta.json'), 'Codename song metadata maps to the V2 manifest');
		assertEquals('scripts/events/',
			ModPathResolver.modernPath('data/events/'), 'data event directories map to script events');
		assertEquals('scripts/notetypes/',
			ModPathResolver.modernPath('data/notes/'), 'data note directories map to script notetypes');
		assertEquals('scripts/global/GlobalScript.hx',
			ModPathResolver.modernPath('scripts/GlobalScript.hx'), 'global scripts map to the global context');
		assertEquals('scripts/global/GlobalScript.hx',
			ModPathResolver.modernPath('data/global.hx'), 'legacy global script maps to the V2 global context');
		assertEquals('scripts/events/Camera Bounce.lua',
			ModPathResolver.modernPath('custom_events/Camera Bounce.lua'), 'custom events map to script events');
		assertEquals('scripts/events/Camera Bounce.hx',
			ModPathResolver.modernPath('data/events/Camera Bounce.hx'), 'data event scripts map to script events');
		assertEquals('scripts/notetypes/Gem Note.hx',
			ModPathResolver.modernPath('data/notes/Gem Note.hx'), 'data note scripts map to script notetypes');
		assertEquals('scripts/notetypes/Alt Anim Note.txt',
			ModPathResolver.modernPath('custom_notetypes/Alt Anim Note.txt'), 'legacy note type properties map to V2');
		assertEquals('scripts/classes/states/TitleState.hx',
			ModPathResolver.modernPath('data/states/TitleState.hx'), 'data state scripts map to script classes');
		assertEquals('gameplay/characters/nmi-red/scripts/nmi-red.hx',
			ModPathResolver.modernPath('data/characters/nmi-red.hx'), 'data character scripts map to their package');
		assertEquals('gameplay/stages/genesis/scripts/genesis.hx',
			ModPathResolver.modernPath('data/stages/genesis.hx'), 'data stage scripts map to their package');
		assertEquals('native/ndlls/example.ndll',
			ModPathResolver.modernPath('ndlls/example.ndll'), 'native libraries map to the V2 native package');
		assertEquals('gameplay/characters/hero/character.json',
			ModPathResolver.modernPath('characters/hero.json'), 'character data maps to its package');
		assertEquals('gameplay/characters/',
			ModPathResolver.modernPath('characters/'), 'character package directories map to V2');
		assertEquals('gameplay/characters/hero/scripts/hero.lua',
			ModPathResolver.modernPath('characters/hero.lua'), 'character scripts map to the character context');
		assertEquals('gameplay/stages/city/stage.json',
			ModPathResolver.modernPath('stages/city.json'), 'stage data maps to its package');
		assertEquals('gameplay/stages/',
			ModPathResolver.modernPath('stages/'), 'stage package directories map to V2');
		assertEquals('gameplay/stages/city/scripts/city.hx',
			ModPathResolver.modernPath('stages/city.hx'), 'stage scripts map to the stage context');
		assertEquals('gameplay/weeks/week1.json',
			ModPathResolver.modernPath('weeks/week1.json'), 'week data maps to gameplay content');
		assertEquals('config/settings.json',
			ModPathResolver.modernPath('data/settings.json'), 'mod settings map to config');
		assertEquals('achievements/achievements.json',
			ModPathResolver.modernPath('data/achievements.json'), 'mod achievements map to their package');
		assertPaths(['config/settings.json', 'data/settings.json'],
			ModPathResolver.candidates('data/settings.json', 2), 'V2 settings retain a legacy fallback');
		assertPaths(['achievements/achievements.json', 'data/achievements.json'],
			ModPathResolver.candidates('data/achievements.json', 2), 'V2 achievements retain a legacy fallback');
		assertEquals(0, ModPathResolver.candidates('../outside.txt', 2).length, 'path traversal is rejected');
		assertEquals(false, ModPathResolver.isSafeModFolder('../outside'), 'mod folder traversal is rejected');
		assertEquals(0, ModPathResolver.candidates('C:\\outside\\file.lua', 2).length, 'Windows absolute paths are rejected');
		assertEquals(0, ModPathResolver.candidates('scripts/../outside.lua', 2).length, 'nested traversal is rejected');
		assertPaths(['scripts/global/GlobalScript.lua', 'scripts/GlobalScript.lua'],
			ModPathResolver.candidates('scripts/GlobalScript.lua', 2), 'global Lua script has modern priority and legacy fallback');
	}

	static function assertPaths(expected:Array<String>, actual:Array<String>, label:String):Void
	{
		if (expected.length != actual.length)
			throw '$label: expected ${expected.length} paths, got ${actual.length}';
		for (i in 0...expected.length)
			assertEquals(expected[i], actual[i], '$label at index $i');
	}

	static function assertEquals<T>(expected:T, actual:T, label:String):Void
	{
		if (expected != actual)
			throw '$label: expected "$expected", got "$actual"';
	}

	static function assertTrue(value:Bool, label:String):Void
	{
		if (!value)
			throw '$label: expected true';
	}
}
