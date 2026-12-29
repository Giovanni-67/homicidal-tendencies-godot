# V23 cast presence: Masuka and Rita

Reuses the approved imported cast, textures and existing animation rig. No model replacement, new assets, voice impersonation, facial-likeness claims, story edits or save changes.

- Masuka's standing dialogue produces a bounded coordinated shoulder/elbow emphasis during his existing brief gesture beats. Pauses and the non-speaking hand stay quiet, and movement/crouch/review retain their existing authority.
- While holding a document, Masuka lowers the actual page modestly on sustained attention, keeping it attached to both hands; it returns when the conversation ends. No change to foot placement, navigation, collision, dialogue coordinates, camera or save state.
- Masuka and Rita acknowledge a newly acquired listener once, without a repeated nod loop. The cooldown prevents repeated routine updates or brief panel replacement from replaying the same movement.

Native regression `tests/test_cast_presence.gd` exercises the actual imported skeleton and held paper, freezing the source animation sample to isolate changes. The baseline had effectively no paper lowering and only 3.67cm standing wrist displacement during emphasis. The candidate lowers the held page 10.9cm, moves the speaking wrist 12.59cm (10.4cm upward), retains the grip and planted feet, returns to quiet pose, and keeps the other arm still. Rita's actual head acknowledgment rotation grows from approximately 2.93 degrees of ordinary gaze settling to approximately 8.0 degrees, then returns to listening; no retrigger occurs during repeated focus calls.

The visual target is believable, non-distracting presence. Face and mesh fidelity remain stylized; these changes are not full actor likeness, motion capture or lip synchronization. Browser proof must compare actual in-scene low/high renders and sustained interaction with the previous build, not only title gallery screenshots.
