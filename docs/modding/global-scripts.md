# Global scripts

Global HScript files in a launched mod's `scripts/global/` remain loaded across
state changes and are disposed when the mod is unlaunched. In format V1, files
directly in `scripts/` are gameplay scripts loaded for each song instead.
Arbitrary Lua files in `scripts/global/` are not automatically loaded by the
global HScript manager.

The mod must be launched, not merely enabled. To make the V1 starter template
launchable, copy `scripts/templates/classes/states/MainMenuState.hx.template`
to `scripts/classes/states/MainMenuState.hx`. Restart or relaunch the mod after
editing a global script. Check the log for `GlobalScriptManager: loaded`.

## State and transition callbacks

```haxe
function onStateCreate(name)
    trace('Creating state: ' + name);

function onStateDestroy(name)
    trace('Leaving state: ' + name);

function onSubstateCreate(name) {}
function onSubstateDestroy(name) {}

function onSwitchState(nextName)
    return Function_Continue;

function onStartTransition(isReset, nextName)
    return Function_Continue;

function onFadeIn()
    return Function_Continue;
```

State and substate creation callbacks run after the base class's `create`,
before a derived class necessarily completes its own initialization. Destroy
callbacks run before the base class is destroyed. Names are runtime class names;
scripted wrappers may have a different name from the script file. Hooks run
while the global script is active.

Returning `Function_Stop` from `onSwitchState` or `onStartTransition` skips the
default outgoing transition; the state switch or reset still happens. Returning
it from `onFadeIn` skips the default incoming transition. Do not call a switch
function recursively from one of those hooks; schedule a later action instead.

Other existing hooks include `onUpdate(elapsed)`, `onStepHit(step)`,
`onBeatHit(beat)`, `onSectionHit(section)`, `onResetState()`, and the
corresponding `onSubstateUpdate`, `onSubstateStepHit`, `onSubstateBeatHit`, and
`onSubstateSectionHit`. `onCreate()` runs when a global HScript loads and
`onDestroy()` runs when it is disposed, not on every state change.

## HScript helpers

- `getCurrentState()` and `getCurrentStateName()` return the current runtime
  state and its class name. `game` and `state` are refreshed when the active
  state changes, before global callbacks execute.
- `switchToState(name, args)` opens a scripted state and returns whether it was
  found. `switchState(state)` accepts a state instance; `resetState()` resets the
  current state. These use the normal transition flow.
- `startTransition(state)` starts the normal outgoing transition to a state
  instance; omitting the state resets the current state. It dispatches
  `onStartTransition`, so never invoke it recursively from that callback.
- `openScriptedSubstate(name, args)` opens a scripted substate and returns
  whether it was found.
- `setModTransition(name)` selects a transition supplied by a launched V2 mod;
  an empty name clears it. It returns `false` when the transition is unavailable
  or the mod is not eligible. V1 mods can use the existing substate override.
- `debugPrint(text)` writes to the active debug overlay when available and
  falls back to the log outside a supported state.

See `example_mods/modTemplate.zip` for the V1 starter and
`example_mods/modTemplateV2.zip` for the V2 layout.
