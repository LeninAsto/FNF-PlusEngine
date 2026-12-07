# Hold cover offsets

Mods can place `data/holdsOffset.json` in their mod folder to adjust hold cover
positions. Values are offsets in game pixels from the engine's default position.
The lane offset is added to the style offset, and both follow receptor scaling.
Positive X moves right; positive Y moves down.

```json
{
  "normal": {
    "offset": [0, 0],
    "lanes": {
      "purple": [0, 0],
      "blue": [0, 0],
      "green": [0, 0],
      "red": [0, 0]
    }
  },
  "pixel": {
    "offset": [0, 0],
    "lanes": {
      "purple": [0, 0],
      "blue": [0, 0],
      "green": [0, 0],
      "red": [0, 0]
    }
  }
}
```

Both styles, `offset`, and individual lanes are optional. Missing entries use
zero. Reload the song after editing the file.
