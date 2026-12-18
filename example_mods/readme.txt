Psych's mods/ folder.

The Plus Engine Mod V2 starter is in modTemplateV2/. It is included in
builds as mods/modTemplateV2. Copy that folder to your game's mods/ folder
to use it as a starter.


If you're a beginner and need a Psych-compatible legacy structure, extract
modTemplate.zip. Mods without pack.json "formatVersion": 2 continue to use
the legacy Psych/Plus paths.
Read the Psych GitHub wiki here:
https://github.com/ShadowMario/FNF-PsychEngine/wiki
Read the Lua Script API here:
https://shadowmario.github.io/psychengine.lua/

Plus Engine adds extra mod paths for New Freeplay assets. The V2 template
contains readme.txt files in its functional folders; some folders describe
extension points that are not runtime APIs yet.

You can also add or edit specific files without the mod template, you just
have to recreate the path to that file.

ABOUT EDITING:
If you want to change something, for example, within assets/shared/images,
said edited files *must* be put in mods/images, the engine will handle the rest.

For legacy song charts and New Freeplay metadata, it should look something like this:

assets/shared/data/your-song-name/
---- ./your-song-name-easy.json
---- ./your-song-name.json
---- ./your-song-name-hard.json
---- ./events.json
---- ./preload.json
---- ./song_meta.json
---- ./script.lua
---- ./script.hx

For V2, song files are grouped under:

gameplay/songs/your-song-name/
---- metadata.json
---- audio/
---- charts/
---- scripts/
---- assets/
