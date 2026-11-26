
# Deep self-audit

## Inputs and method

Craft Anything Deep Mode inventoried the complete final source directory and both original APKs. Source evidence `ev_060a61859959f8f063e055ae9253fb41572cd5743e2dd8cffd6cc4de379ab2cf`. Original base archive `ev_5f9d1ca3df592945a376f46570ab95a0b25b4c8e5e79bdf4a734b6b3de961779`. ARM64 archive `ev_9f4038e9db1db84e9a30a2e33b27067bc091e1eadaeeda86fbb7fc411c2c3235`. Flutter snapshot `ev_c2cc4826c624572230a64bc4ed771fa87c63fae961c5b9ff1e474839e9f13338`. Launcher and native launch theme `ev_6de87ea2f0e1b3ac7f6d19c7c55e2eabe2c8bed60d6541edbf64371298171c19`.

The first pass traced screen construction, clickable entry points and state ownership in the Dart source. Archive and local package imports, delimiters, XML, pubspec and native icon files were checked separately. This is not Dart semantic analysis or a runtime walkthrough.

## UI entry points

| Original screen or container | Demo entry point |
|---|---|
| Splash | Initial application route |
| Login | Splash without restored session, guest sign-in or sign-out |
| Signup | Login → Sign up |
| Reset password | Login → Forgot password |
| Main shell | Successful login, signup, restored session or guest entry |
| Home | Main → Home |
| Courses | Main → Courses, or Home → All Courses |
| Course details | Home or Courses → course card |
| Course content player | Details → Continue Learning or available curriculum lesson; Learning → Continue Learning |
| Standalone video | Content → Play video or available video lesson; Downloads → downloaded video |
| Learning | Main → Learning |
| Profile hub | Main → Profile |
| Edit profile | Profile → Edit Profile |
| General content | Profile → About, Terms, Privacy or Support; local browser is linked from those pages |
| Subscriptions | Profile → Subscriptions or a paid-course gate |
| Checkout | Subscriptions → plan or resume pending payment; Fawry simulator is linked from checkout |
| Study plan | Profile → Study plan or a study update |
| Study notices | Profile → Study notifications, or Study plan → bell |
| Downloads | Profile → Downloads; mock records created in permitted video lessons |

## Revisions

- Use original Android raster launcher icons for five densities. The adaptive launcher uses the packaged foreground, verified white background and the original 16% inset. Both Android launch-background variants use the Android theme background, as recovered from binary XML.
- Expose System, Light and Dark using the original compiled labels. The location in the profile center and the run-scoped preference are implementation choices. The current palette is still derived from confirmed logo colors, not from a decoded Flutter theme.
- Check route argument types before constructing account pages. Add a widget test for the subscription status change and the shared account session. Previous unit tests remain included.
- Include a reproducible Android debug build script that applies the branding, runs analysis and tests, builds the app and exports the debug APK on a machine with Flutter installed.

## Remaining verification

Compiled artifacts establish UI identifiers and a subset of English literals. They do not establish the rendered position, exact widget colors, complete Arabic copy, all typeface bindings, icon assignments, screen transitions or all conditional branches. Data such as offers, payment references, demo notices and downloads is simulated. No original server was contacted.

The debug build invocation stopped before Dart analysis because the Flutter SDK was not installed. Network probes to Flutter's archive host, GitHub and pub.dev failed from this environment. The Android SDK is present. No debug APK, Dart analyzer result, Flutter test result or runtime visual parity result was produced.

