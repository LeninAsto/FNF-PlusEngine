# Chart BPM settings

Psych charts can optionally store these settings on the song object:

```json
"bpmSettings": {
  "mode": "precise",
  "sameTimePriority": "event",
  "editorRetime": "keepTime"
}
```

The Chart Editor's **BPM** tab edits these fields. Existing charts without
`bpmSettings` use the compatible timing behavior.

- `mode`: `compatible` preserves the existing behavior. `precise` builds a
  timing map from section changes and `Change BPM` events in the chart and its
  `events.json` sidecar. In precise mode `BPM Change` is also recognized. The
  map supplies the active BPM every frame; changing `Conductor.bpm` alone in a
  script does not add a timing change to that map.
- `sameTimePriority`: `event` (default) or `section`; this selects which BPM
  takes effect when an event coincides with a section change. Changes at the
  same time within the same source are applied in their listed order; sidecar
  events follow chart events.
- `editorRetime`: `keepTime` leaves note and event timestamps alone when a BPM
  changes. `keepStep` moves notes, hold endpoints, and non-BPM event groups to
  preserve their musical step. BPM event groups remain at their timestamps so
  they continue to anchor the tempo map. This operation clears editor undo.

These options live in the chart, not the mod manifest or global settings.
In the editor, external `events.json` BPM changes affect timing; to edit the
sidecar events themselves, load them with the editor's existing events import.
When the same events exist in both files, they are separate events and should
be removed from one source if they are not intentionally duplicated.
