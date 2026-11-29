# First story loop implementation plan

Goal: finish the existing investigation with preparation, an evidence-led encounter and a personal aftermath.

Architecture: additive `story_state.gd` checkpoint and `story_flow.gd` presentation coordinator, with narrative documents in `data/story.json`. Existing Metro reader, notebooks, character interactions and travel remain authoritative. Old saves without the story record start the continuation after both reports, with no migration of completed cases.

Design decision: “The Second Signature” concerns Quinn's withheld survey witness. The sample reroute and unrelated cooler conclusions remain true. Dexter must distinguish concealment from proof of murder. A witnessed interview protects testimony through official channels; private leverage leaves Quinn indebted and Dexter under scrutiny. Existing interview room and apartment provide the staging. No new art, tools or engine.

- [ ] State and document content: gated discovery, comparisons, preparation, recoverable rash accusations, encounter beats, two decisions, aftermath and atomic save validation. Targeted native tests cover orders, gates, old-save absence, corruption and both endings.
- [ ] Integrate reader, lab/phone/personal notes, contextual conversations and tiered Harry hints. Stage existing Quinn and his interaction collider together in the existing interview room. Keep the door and movement usable.
- [ ] Extend existing input-driven browser harness: one fresh full investigation/field/story route, then the distinct private branch from an actual predecision checkpoint. Reload decisions, travel and endings; use controls rather than mission setters.
- [ ] One release-candidate Build-Web pass (existing tests plus story tests), one full browser acceptance route, focused branch verification, short performance sample; fix failures with scoped retests. Review diff, coherent commits, PR/checks/merge, one release, one hosted continuation check.
- [ ] Record storage delta and limitations; release capture and verify Windows cursor last. Stop at this milestone.

Constraints: preserve untracked audits and prior releases; no repeated full audit/profile/build loops; no new assets/dependencies; no schedule or visual overhaul. A 20–30 minute experience is a pacing target, not a measured human-playtime claim.
