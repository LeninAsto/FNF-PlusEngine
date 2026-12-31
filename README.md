![Logo Off](docs/readmes/img/PlusEngineLogo.png)

<div align="center">

**EN-US | [ES-LA](docs/readmes/README.es-LA.md) | [ID-ID](docs/readmes/README.id-ID.md)**

![Made with Haxe](https://shields.io)
[![Design with Material Design](https://shields.io)](https://material.io)
[![Certified by Play Console](https://shields.io)](https://android.com)

[![License](https://shields.io)](LICENSE)
[![GitHub release](https://shields.io)](https://github.com)
[![GitHub issues](https://shields.io)](https://github.com)
[![GitHub pull requests](https://shields.io)](https://github.com)
[![Github actions](https://shields.io)](https://github.com)

[![Android](https://shields.io)](https://android.com)
[![iOS](https://shields.io)](https://apple.com)
[![Windows](https://shields.io)](https://microsoft.com)
[![Mac](https://shields.io)](https://apple.com)
[![Linux](https://shields.io)](https://linux.org)

Custom fork of [FNF Plus Engine](https://github.com) (based in Psych 1.0.4) with fixes/UIs of [Psych Continued](https://github.com), modcharts like NotITG, and compatible with hxcodec videos from Psych mods 0.7.3.

[![Discord](https://shields.io)](https://discord.gg)

</div>

### Contributors Psych - Plus Engine in general:

<a href="https://github.com">
  <img src="https://contrib.rocks" />
  And 100+ others...
</a>

Made with [contrib.rocks](https://contrib.rocks).

Contributions are welcome! If you have ideas, improvements, or fixes, feel free to fork the repo and open a pull request.

<div align="center">
  <h2>Engine Views</h2>
  <img src="https://getloli.com" alt="counter visitors" >
  <h2></h2>
</div>

> This project is subject to bugs, fixes, improvements and changes.

# About Code Usage
As you may know, this engine is open source and available to everyone; you can use it however you like and for whatever purpose you choose. As the Funkin Crew says: "Open source is life—FOREVER!"
<div align="center">
  <img src="docs/readmes/img/nya.gif" width="200"/>
</div>

This project is **open to learn, build, and improve**.
You’re free to use it as a reference, a base, or a learning resource.

I don’t really believe in the mindset of:

> “Don’t touch my code, don't create other engine, don't use my engine's stuffs, bruh...”

Bro…
**you’re not going to heaven with your private repository under your arm!**

### Important note

Don’t claim others’ work as your own or sell it as original.
Respect the effort, learn from it, and create something better.
To those who share: thank you
To those who hide code out of fear or envy:
relax — progress doesn’t wait.

**Good Luck!**

## Fork Maintainer:

- [Tabris-hx](https://github.com) - Fork Maintainer & Custom Modifications

## Developer Credits:

- Lenin Asto - Main Programmer for Plus Engine
- sirthegamercoder - Helper Programmer for Plus Engine
- Autistic Lulu - Creator of [Psych Continued](https://github.com) and author of several UIs and new features for its fork (thanks for letting me use your fork =D)

## Original Credits:

- Shadow Mario - Main Programmer and Head of Psych Engine.
- Riveren - Main Artist/Animator of Psych Engine.

## Mobile Credits:

- Homura - Head Porter of Psych Engine Mobile.
- Karim - Second Porter of Psych Engine Mobile.
- Moxie - Helper of Psych Engine Mobile.

## Special Thanks

- bbpanzu - Ex-Team Member (Programmer).
- crowplexus - HScript Iris, Input System v3, and Other PRs.
- Kamizeta - Creator of Pessy, Psych Engine's mascot.
- MaxNeton - Loading Screen Easter Egg Artist/Animator.
- Keoiki - Note Splash Animations and Latin Alphabet.
- SqirraRNG - Crash Handler and Base code for Chart Editor's Waveform.
- EliteMasterEric - Runtime Shaders support and Other PRs.
- MAJigsaw77 - .MP4 Video Loader Library (hxvlc).
- iFlicky - Composer of Psync, Tea Time and some sound effects.
- KadeDev - Fixed some issues on Chart Editor and Other PRs.
- superpowers04 - LUA JIT Fork.
- CheemsAndFriends - Creator of FlxAnimate.
- Ezhalt - Pessy's Easter Egg Jingle.
- MaliciousBunny - Video for the Final Update.

---

# Build Mobile:

You need to have:

- Android Build Tools / Android Command Line Tools
- Android SDK 36
- Android NDK r27d
- Java JDK 21

# Features after 1.0.4

- Variables for window and system management in Lua: Many variables were added, whether to hide the taskbar or window borders, etc.
- Key Viewer
- Modchart support and settings.

- New Gameplay Changers (Opponent Mode, No Drop Penalty, Perfect Only).
- You can choose your default accuracy system. ITG, Psych, DJMax, Wife3, osu!, Simple

* Support for NotITG levels (without modifiers) and Stepmania, includes UI
  ![Stepmania](docs/readmes/img/Stepmania.png)

- Android support
- Added the "miss" and "combo broken" sprites
- Added the option for "bad" and "shit" to break the combo
- New VideoSprite functionality with optimized hxvlc
- New shader compatibility depending on your graphics card
- Judgement Counter.
- Advanced variables in Lua for the craziest Modcharts.
- New results State and really cool.
- Compatible wth hxcodec videos from Psych mods 0.6.3 and 0.7.3.
- Smooth Health Bar

* +5 Languages availables
  ![Languages](docs/readmes/img/Languages.png)

- New cool transicioning
- If you are in Charting Mode the step, beat, and section will be displayed in gameplay.
- FPS Counter rework
- Trace in Game
- Rework the OutdatedSubstate.hx

* Rework the FreeplayState.hx
  ![Freeplay](docs/readmes/img/Freeplay.png)
  ![Freeplay Diff](docs/readmes/img/FreeplayDiff.png)

- More things will continue to be added in the future...

Lua custom modifiers receive a timing context (milliseconds) in their render and visuals callbacks:
`p.songTime` is the current song position, `p.strumTime` is the current note object's time,
`p.sourceTime` is the hold head's time, and `p.sampleTime` is the point being sampled along the hold.
For tap notes the note and sample times normally match; for a rendered trajectory `p.isPath` is true and the sample
represents a hypothetical future note. Existing `p.hitTime` and `p.distance` retain their modifier offsets.
Use `getPropertyFromGroup('notes', index, 'strumTime')` outside modifier callbacks.

<pre><code class="language-lua">function onInitModchart()
    createModifier('noteWave', {render = 'noteWaveRender', alwaysRun = true})
end

function noteWaveRender(pos, p)
    pos.x = pos.x + 80 * math.sin(p.sampleTime * math.pi / 600)
    return pos
end</code></pre>

# Main Features

## Attractive animated dialogue boxes:

<img src="docs/readmes/img/dialogue.gif" width="622" height="348"/>

## New Main Menu

- A brand new menu that makes your experience even better!
  ![Main Menu](docs/readmes/img/MainMenu.png)

## Mod Support

- Probably one of the main points of this engine, you can code in .lua files outside of the source code, making your own weeks without even messing with the source!
- Comes with a Mod Organizing/Disabling Menu.
  ![Mod Support](docs/readmes/img/ModsMenu.png)

## Atleast one change to every week:

### Week 1:

- New Dad Left sing sprite
- Unused stage lights are now used
- Dad Battle has a spotlight effect for the breakdown

### Week 2:

- Both BF and Skid & Pump does "Hey!" animations
- Thunders does a quick light flash and zooms the camera in slightly
- Added a quick transition/cutscene to Monster

### Week 3:

- BF does "Hey!" during Philly Nice
- Blammed has a cool new colors flash during that sick part of the song

### Week 4:

- Better hair physics for Mom/Boyfriend (Maybe even slightly better than Week 7's :eyes:)
- Henchmen die during all songs. Yeah :(

### Week 5:

- Bottom Boppers and GF does "Hey!" animations during Cocoa and Eggnog
- On Winter Horrorland, GF bops her head slower in some parts of the song.

### Week 6:

- On Thorns, the HUD is hidden during the cutscene
- Also there's the Background girls being spooky during the "Hey!" parts of the Instrumental

## Cool new Chart Editor changes and countless bug fixes

![Chart Editor](docs/readmes/img/chart.png)

- You can now chart "Event" notes, which are bookmarks that trigger specific actions that usually were hardcoded on the vanilla version of the game.
- Your song's BPM can now have decimal values
- You can manually adjust a Note's strum time if you're really going for milisecond precision
- You can change a note's type on the Editor, it comes with five example types:
  - Alt Animation: Forces an alt animation to play, useful for songs like Ugh/Stress
