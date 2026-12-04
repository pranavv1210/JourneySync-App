# Phase B visual verification

## Runtime evidence

The modified sideload debug APK was built with the repository's local Dart defines, installed on a disposable Android 15 emulator, and verified as package `com.journeysync.app` version `1.13.0+30` before the release bump.

| Screen | Result | Evidence path |
|---|---|---|
| Welcome | Pass: coherent hierarchy, Google-only account path, no overflow | `C:\Users\Pranav\AppData\Local\Temp\journeysync-phase-b-completion\after-entry.png` |
| Sign in | Pass: header context visible and controls legible | `C:\Users\Pranav\AppData\Local\Temp\journeysync-phase-b-completion\after-sign-in.png` |
| Create rider profile | Pass: Google-first flow, privacy consent, disabled primary action, no overflow | `C:\Users\Pranav\AppData\Local\Temp\journeysync-phase-b-completion\after-create-account.png` |

Baseline captures from the previously released APK are in the same temporary directory as `baseline-entry-api35.png` and `baseline-sign-in.png`.

## Automated viewport evidence

Widget tests render the public entry flow at compact and wide constraints and render Explore Solo and Plan Together at `320x700` and `800x400`. These tests detect exceptions and overflow but are not substitutes for human visual review.

## Honest limitation

No valid Google account or authenticated test fixture was available. Authenticated screens were reviewed directly in source and through applicable widget/regression tests, but were not all claimed as runtime screenshot-verified. Physical-device system bars, font scaling, permission sheets, keyboard behavior, GPS movement, and background lifecycle remain part of the acceptance matrix.
