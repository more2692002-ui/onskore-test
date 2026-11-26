# Onskore 1.0.9 UI evidence

## Inputs

- `base.apk` SHA-256 `3cc5cffc6b9a98546fe36bc268b0f54d0431b058da9ee60a5f6d5bd2e7033d25`
- `split_config.arm64_v8a.apk` SHA-256 `eeafbcae823e891cfa1a0db232333c8cc5f08ce40cdb62efa06b2db186c66ca4`
- Craft Anything Deep Mode Android resources evidence `ev_128dfa231f07ad242964d717d357e70f344f06d3c0e2eca459ad067e2b5a762a`.
- Craft Anything Deep Mode Dart snapshot evidence `ev_c2cc4826c624572230a64bc4ed771fa87c63fae961c5b9ff1e474839e9f13338`. Targeted inspection of the serialized string region surfaced the UI literals below. Literal presence does not prove that a particular screen displays it in a given account state.

## Recovered English UI copy

| Area | Literal text found in the compiled package |
|---|---|
| Sign-in | `Welcome back`, `SIGN IN`, `Forgot password?`, `Continue with Google`, `Continue as Guest`, `Don't have an account?`, `Sign up`, `Sign In / Sign Up`, `Enter your phone or email.` |
| Sign-up | `Create your account`, `CREATE ACCOUNT`, `Full name`, `Phone (with country code)`, `Email (optional)`, `Username (optional)`, `Phone is required to sign up. Email and username are optional.`, `Password`, `Repeat password`, `Password must be at least 8 characters.`, `Already have an account?`, `Account created successfully!` |
| Password reset | `Reset Password`, `SEND CODE`, `Enter Reset Code`, `Enter the code we sent you and your new password.`, `Reset code`, `New password`, `Repeat new password`, `Enter the reset code.`, `Failed to send reset code`, `Failed to reset password`, `Your password has been reset successfully.` |
| Courses and learning | `Search courses...`, `Course Intro`, `About the Course`, `FREE COURSE`, `LOGIN TO ENROLL`, `Continue Learning`, `Sign in to see your enrolled courses and progress.`, `You are not enrolled in any courses yet.`, `Please enroll to view this content.`, `Please enroll to download this content.`, `Lesson unavailable`, `PREVIOUS LESSON`, `NEXT LESSON` |
| Subscriptions and checkout | `No subscriptions yet`, `Expired on `, `Extend Subscription`, `Payment Required`, `Pending payment`, `Complete payment`, `Waiting for payment confirmation...`, `Your subscription is now active.`, `Payment successful`, `Payment was not completed or was cancelled.`, `Renew your course subscription to continue your study plan.` |
| Profile and study | `Sign in to view your profile`, `Manage your details, password, and linked accounts.`, `Change Password`, `Profile updated successfully!`, `Study plan`, `Study notifications`, `Could not load notifications. Try again`, `Choose download quality`, `Delete Download`, `Privacy Policy`, `Terms & Conditions` |

The static evidence does not establish a complete English catalog or an actual Arabic UI catalog. Arabic in the implementation is a translation of the demo interface. Field validation, resend behavior, the minimum splash duration and the mock successful sign-up destination are working implementation choices wherever the original sequencing was not recoverable.

## Routes and interactions

| UI screen or container | Static evidence | Demo behavior |
|---|---|---|
| Splash / SplashScreen | `/splash` | Restores a mock session, then routes to sign-in or the main shell |
| Sign-in / LoginScreen | `/login` | Identifier and password, show/hide password, sign-up and reset links, Google mock, guest mock |
| Sign-up / SignupScreen | `/signup` | Name, country-coded phone, optional email and username, password and repeat password |
| Reset / ResetPasswordScreen | `/reset-password` | Request code, reset via code and new password, return to sign-in |
| Main shell / MainScreen | Compiled class and UI file identifiers | Shell and four navigation destinations. `/main` is a local route choice |
| Home / HomeScreen | Compiled UI file identifier | Shell landing destination |
| Courses / CoursesScreen | `/courses` | Shell destination |
| Details / CourseDetailsScreen | `/course-details`; pattern candidate `course-details/:slug` | Later batch |
| Learning / LearningScreen | `/learning` | Shell destination with role-based message |
| Course content player / CoursePlayerScreen | Compiled UI file identifier | Later batch |
| Standalone video / SecureVideoPlayerScreen | Compiled UI file identifier | Later batch |
| Profile hub / ProfileHubScreen | `/profile` | Shell destination with a subscription-status preview |
| Profile editor / ProfileScreen | `/profile/edit` | Later batch |
| Subscriptions / SubscriptionsScreen | `/profile/subscriptions` | Later batch |
| Checkout / CheckoutScreen | `/checkout`; payment WebView identifier | Later batch |
| Generic content / ContentPageScreen | `/profile/page`; class identifier | Later batch |
| Study plan / StudyPlanScreen | `/study-plan`, `/study-plan/:courseId`, `/study-plan/jump` | Later batch |
| Study notifications / StudyNotificationsScreen | Compiled UI file identifier | Later batch |
| Downloads / DownloadsScreen | `/profile/downloads` | Later batch |

The public API of the account mock has no course entitlement enforcement. The original literals indicate guest gating, enrollment gating, no-subscription, active, expired, and pending-payment states. A download-quality sheet and an embedded payment WebView are identifiable by name. Their full gesture sequences, destinations, option lists and exact popup layout were not recoverable from strings alone.

## Theme

- Android launcher background is `#FFFFFF`.
- Prominent source logo pixels are `#24339A` and `#2888E7`. These are verified brand-asset colors. The full Flutter component palette was not resolved.
- `app_theme.dart`, `lightTheme`, `darkTheme`, and `app_theme_mode` are present. The demo derives a light and dark Material palette from the source logo color and follows the system mode.
- `MaterialIcons-Regular.otf` and `CupertinoIcons.ttf` are in the original bundle. Compiled font-family names do not establish the active text font per screen, so the demo uses Flutter's platform typography.

## References needed for visual parity

Capture Splash, Login without and with validation errors, Signup with all fields, Reset Password before and after requesting a code, and Main/Home showing the bottom navigation. A short recording for those six states and optional dark-mode equivalents would establish positions, order, spacing, typography and transient behavior.


## Batch 2 Deep Mode evidence

Craft Anything snapshot `ev_c2cc4826c624572230a64bc4ed771fa87c63fae961c5b9ff1e474839e9f13338` plus targeted UI string reads from the ARM64 split. App presentation identifiers confirm course cards, continue-learning cards, a promo card, study stats, course search, reviews, quiz content, trailer players, a download-quality sheet and a standalone secure video screen. The labels below are examples of recovered UI literals, not a completeness claim.

| Feature | Recovered literals and implementation |
|---|---|
| Catalog and home | Featured Courses, All Courses, Search courses..., No courses found., FREE COURSE and Continue Learning. The demo implements catalog search, a free-course filter, featured cards and resume cards. |
| Details and curriculum | Course Intro, About the Course, Curriculum not available yet., No items available in this module., Reviews and No reviews yet. The demo uses three tabs, collapsible modules, an introduction preview and optional expanded description. Exact original tab order was not established. |
| Reviews | Rate this course, Edit your review, Submit Review, Update Review and Enroll in this course to leave a review. The demo includes modal star rating, comments and in-memory edits. |
| Learning and access | My Courses, Sign in to see your enrolled courses and progress., Please enroll to view this content., Pending payment, Extend Subscription and Renew your course subscription to continue your study plan. State-driven course access and preview bypass are centralized and applied in the demo UI and the mock source lookup. Checkout is deferred. |
| Course content and video | Course has no content yet, This lesson opens study material, PREVIOUS LESSON, NEXT LESSON, Playback speed and Video not available. The demo supports curriculum tabs, lesson selection, a sample article/quiz, playback, seeking, speed menu, an expanded player route, adjacent lessons and in-memory resume. |
| Offline and attachment identifiers | Choose download quality, Download course, No Downloads Yet and attachment viewers were identifiable. Offline downloading and its management flow remain with batch 3. |

Sample course titles, lesson content, quiz answers, catalog filter, demo asset and exact speed preset choices are fixtures or implementation choices. Arabic interface strings are translations. The original's exact gesture sequence, tab arrangement, private enrollment rules and screen visuals were not established by static extraction.


## Batch 3 Deep Mode evidence

Craft Anything decoded `base.apk` Android string resources in evidence `ev_419e21fcf744767199eb48f35f0ef09b6379086a2fb5962cc5d2c491dda52092` and inspected the ARM64 Flutter snapshot in `ev_c2cc4826c624572230a64bc4ed771fa87c63fae961c5b9ff1e474839e9f13338`. The Flutter screen and widget identifiers and the targeted packaged English literals below are the evidence for this batch. Static resources do not fully establish gesture order, screen layouts, backend preconditions or a complete localized text catalog.

| Area | Confirmed identifiers or English literals | Demo implementation |
|---|---|---|
| Profile and editor | ProfileHubScreen, ProfileScreen, Your profile, Manage your details, password, and linked accounts., Change Password, Current Password, New Password, Repeat new password, Profile updated successfully!, SIGN OUT | Profile hub, account form, validation, current-password check, confirmation feedback and sign-out dialog. Gallery avatar selection, mock phone/email verification and a mock Google link are provided. No SMS, email or OAuth request is sent. |
| General pages and browser | ContentPageScreen, InAppBrowserScreen, About Us, Legal & About, Privacy Policy, Terms & Conditions | Shared in-app pages with a local Android WebView. Legal and support text is sample content. |
| Subscriptions | SubscriptionsScreen, No subscriptions yet, Pending payment, Your subscription is now active., Expired on, No end date, Extend Subscription | Four mock account states, selectable plans, renewal, pending return and collapsible demo state controls. Prices and durations are fixtures. |
| Checkout and payment | CheckoutScreen, FawryCheckoutWebView, Checkout, Complete payment, Payment Required, Waiting for payment confirmation..., Payment successful, Payment was not completed or was cancelled. | Local checkout and Fawry WebView simulator with generated reference, copy, status check, simulation confirmation and cancellation. Reference format and test steps are demo choices. |
| Study plan and notices | StudyPlanScreen, StudyNotificationsScreen, Overall study plan progress, Week progress, Start the next week early. All scheduled dates stay the same., Enable study reminders, Study reminders enabled., Your study plan has an update. | Week expansion, lesson progress, manual advance preserving dates, in-app reminder preferences and read/unread updates. |
| Downloads | DownloadsScreen, Choose download quality, Already downloaded, No Downloads Yet, Delete Download, Are you sure you want to delete this downloaded video?, View All Downloaded Files | Mock download record creation from a video lesson, grouping by course, playback through the bundled sample, and single/group deletion with confirmation. |

The Arabic interface text is a translation. Visual parity remains intentionally deferred, including spacing, colors and screen composition.

