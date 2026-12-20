# Petal

## Features

- Log, edit, and delete periods, including past dates.
- See your current cycle day and find your estimated next period on the calendar.
- Track symptoms and moods with daily check-ins.
- Review cycle lengths, period durations, and past check-ins.
- Export your complete journal as CSV or JSON from History.
- See research-based ovulation and fertile-day estimates, with optional discreet reminders.
- Keep your journal encrypted on your device, with no account or cloud sync.

Read the [Petal Privacy Policy](PRIVACY.md) for details about storage, reminders, exports, and deletion.

## Export

In **History**, tap **Export data**, choose CSV or JSON, then choose where to save the file. CSV has a `record_type` column for periods, check-ins, and your cycle setting, with separate true/false columns for each symptom and mood. JSON preserves the versioned journal format. Both include all saved data and use `YYYY-MM-DD` dates; an ongoing period has no end date.

**Exported files are not encrypted.** Save them somewhere private. Cloud folders may upload them, and deleting data or uninstalling Petal does not delete your exports.

## Fertility estimates

Today and Calendar show estimates only after four recorded period starts and a completed current period. The three to six recent cycle intervals used by the period forecast must be 21-35 days and vary by no more than seven days. These are conservative product safeguards, not validated accuracy thresholds. Petal estimates ovulation 14 days before the predicted next period and shows five days before through one day after that estimate. Stale estimates and windows overlapping the current recorded period are omitted.

**These dates cannot confirm ovulation, determine pregnancy risk, or be used as contraception.** Pregnancy is possible outside the estimated days; hormonal contraception can change or suppress ovulation. No AI model, account, or remote health-data processing is used. See [the primary-source research](docs/fertility-research.md).

In **Cycle settings**, enable **Notify me about estimates**, allow notifications, and save. Reminders default off and use discreet text around 9 AM on the first estimated fertile day and estimated ovulation day. Delivery can be delayed by the operating system. Android stores reminder dates encrypted and excluded from backup; iOS manages local notification triggers. Reboot and time-zone behavior should also be checked on real devices.

## Download

- **Android:** [Download the APK](https://github.com/Bryan-Cee/petal/releases/latest/download/Petal-Android.apk) and open it on your phone to install.
- **iPhone:** [Download the unsigned IPA](https://github.com/Bryan-Cee/petal/releases/latest/download/Petal-iOS-unsigned.ipa). Sign it with your Apple ID and sideload it using [AltStore Classic](https://faq.altstore.io/altstore-classic). The IPA won’t install directly.

## Release

See [Releasing to Google Play](docs/google-play.md) for setup, release steps, and store listing text.
