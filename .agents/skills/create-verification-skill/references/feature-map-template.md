# Feature-map template (illustrative only; no runnable commands)

Write an index that gives the exact reviewed start and readiness commands, source commit/build identity, disposable state, existing driving conventions, evidence location and cleanup.

For each feature, document one file with these sections:

## Sub-features
Stable identifiers for observable user behavior.

## How to get to it (user POV)
Actual entry points from the code or running app.

## Driving it with the existing harness
Preconditions, exact reviewed commands or input actions, and the observable expected result for each. No invented selectors or commands. Capture the action and resulting state; independently verify persistent effects. Label developer fixtures separately.

## Gotchas
Known prerequisites, safe retry or recovery, and limitations. Mark untested and unreachable routes rather than treating a similar route as proof.

Do not launch or execute any placeholder text from this template. Verify only an approved isolated run using actual project commands.
