# Medication Reminder — App Store Connect listing pack (PREPARED, not submitted)

Copy mirrors the live Google Play listing for the same app (source:
`/home/hatch/workspace/google-play-apps/med-reminder/release/listing/listing-text.md`),
with store wording adapted for the App Store. Pricing parity verified
2026-12-14 from the shipped core + BUILD-RECORD: FREE (up to 3
medications, reminder notifications, taken/skipped dose log, today's
doses) + $0.99 `pro_unlock` IAP (unlimited medications, refill tracking
with run-out countdown, dose-history export CSV + PDF, backup &
restore).

## Identity
- **Name:** `Medication Reminder` (19 — exact Play title parity)
- **Subtitle:** `Dose log & refill countdown` (27)
- **Bundle ID:** com.mergifystudios.medreminder
- **SKU:** medreminder-ios
- **Categories:** Medical (primary) / Health & Fitness (secondary) — Play: Health & Fitness
- **Price:** Free app + one $0.99 non-consumable IAP `pro_unlock` (StoreKit product `medreminder_pro_unlock`, submitted with the version; paywall screenshot in the review pack). No subscriptions.
- **Age rating:** expected 4+ (questionnaire at submission; no objectionable content).

## Promotional text (170 chars)
A notebook with an alarm clock for your medicines. Enter your meds and the times on your prescription label — reminders, dose log and refill countdown stay on your phone.

## Description
Medication reminders should be the simplest thing on your phone. The big medication apps answer with monthly subscriptions, mandatory accounts, ads, and free tiers that cap how many medicines you can track.

Medication Reminder is a notebook with an alarm clock, not a service. You type in your medicines and the times on your prescription label, and the reminders, the dose log and the refill countdown all live on this phone. No account. No cloud. No ads. Nothing that can be taken away.

REMINDERS ONLY — READ THIS PART
This app reminds you about the medicines and schedules you enter, exactly as you enter them. It does not check drug interactions and it never advises on doses. It is not a medical device. Follow your prescription, and talk to your clinician or pharmacist with questions.

HOW IT WORKS
• Add a medicine: name and strength exactly as they appear on your label, the form (tablet, capsule, liquid, drops, inhaler, injection, cream, patch), the times of day, and the days it applies to.
• At each dose time, a notification lands. Take your medicine as prescribed, then tap Taken — or Skip, so the log stays honest.
• Today's doses, your next dose with a countdown, and your full history are always one tap away.
• Pro adds a refill countdown: enter how many you have left and see the run-out date coming, with a low-supply flag inside the last week.

FREE vs PRO
Free, forever: up to 3 medications, reminder notifications, the taken/skipped dose log, today's doses at a glance.
Pro — $0.99, one time: unlimited medications, refill tracking with run-out countdown, dose-history export (CSV and PDF), and backup & restore in a plain file you own.
One payment. No subscription. Yours for good.

PRIVATE BY CONSTRUCTION
The app works fully offline, so your medication list never leaves your phone through the app. No account, no analytics, no ads, no crash reporting. Your data is yours: export it, back it up, erase it — all from inside the app.

Built by Mergify Studios — one person, one price, no games.

## Keywords (100 chars)
medication reminder,pill reminder,dose log,refill tracker,prescription,med tracker

## URLs
- **Privacy Policy URL:** https://mergifystudios.com/medreminder/privacy.html
- **Support URL:** https://mergifystudios.com/ (fleet site; app page where published)

## App Privacy label
Data Not Collected — verified against the shipped core 2026-12-14:
the app is fully on-device (localStorage only), holds no network
functionality, and contains no accounts, analytics, advertising or
tracking; medication schedules and the dose log are user-entered
health records stored only on the device (health-log discipline:
log-only, no interaction checking, no dosage advice — stated in-app
and in the listing). Reminder notifications are scheduled and
delivered entirely on-device. Declare "Data Not Collected" at
submission.

## App Review Information
- **Sign-in required:** No.
- **Notes:** see the app's BUILD-RECORD-IOS.md for the bridge surface
  and the iOS cuts applied to the core (promo-code entry removed on
  iOS per the fleet ruling; the free tier is never paywalled beyond
  the 3-medication limit; Pro is the $0.99 non-consumable
  `pro_unlock`). Health discipline: the app is a reminder and
  record-keeping tool, not a medical device; it does not check drug
  interactions and never advises on doses; the compliance lines
  ("Reminders only… Follow your prescription, and talk to your
  clinician or pharmacist with questions") are carried verbatim from
  the Android build in the landing, the About card and the PDF export.
