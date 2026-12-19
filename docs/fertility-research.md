# Fertility estimates and private reminders

## Clinical evidence

ASRM describes ovulation as occurring approximately 14 days before the next period and defines the fertile window as the five days before ovulation through ovulation. ACOG notes that pregnancy can also occur after ovulation. These are biological descriptions, not guarantees that a calendar can identify an individual's ovulation date.

- [ASRM: Optimizing natural fertility](https://www.asrm.org/practice-guidance/practice-committee-documents/optimizing-natural-fertility-a-committee-opinion-2021/)
- [ACOG: Trying to get pregnant](https://www.acog.org/womens-health/experts-and-stories/the-latest/trying-to-get-pregnant-heres-when-to-have-sex)

A prospective study found substantial timing variation even among people with regular cycles. In observed 28-day cycles, ovulation occurred exactly 14 days before the next period in only 10% of cycles. Calendar estimates must not identify "safe" days, calculate individual pregnancy probabilities, or be presented as contraception.

- [Wilcox et al., BMJ: The timing of the fertile window](https://www.bmj.com/content/321/7271/1259.full)

## Petal's conservative product rule

These eligibility thresholds are product safeguards, **not clinically validated accuracy thresholds**:

- Require four recorded period starts and a completed current period.
- Use the same median as the period forecast, from three to six recent start-to-start intervals. Omit estimates if any of those intervals is outside 21-35 days or their range exceeds seven days.
- Estimate the next start by adding that median to the latest start. Estimate ovulation 14 calendar days before that date.
- Show estimated fertile days from five days before estimated ovulation through one day after it. Explicitly state that pregnancy is possible outside those days.
- Omit stale estimates after the predicted next start, and omit a window that overlaps the recorded current period. Do not extrapolate unrecorded future cycles.

Example: a period starting July 1 and a 28-day interval give a predicted next start of July 29 and estimated ovulation of July 15. This uses elapsed calendar days, not an assertion that everyone ovulates on cycle day 14.

Calendar assumptions may not apply during hormonal contraception or other circumstances that affect ovulation. The combined pill, for example, suppresses ovulation. Petal cannot establish whether ovulation actually occurs and must say so.

- [NHS: How the combined pill works](https://www.nhs.uk/contraception/methods-of-contraception/combined-pill/what-is-it/)

If a period is late, an in-app notice can conditionally suggest a pregnancy test without claiming pregnancy. NHS advises testing from the first missed-period day, or at least 21 days after unprotected sex if the expected period date is unknown.

- [NHS: Doing a pregnancy test](https://www.nhs.uk/pregnancy/trying-for-a-baby/doing-a-pregnancy-test/)

No AI model or remote health-data processing is necessary for this transparent calculation.

## Local notifications

Reminders must default off. Request permission only after explicit opt-in; denial must leave in-app estimates usable. Use generic notification text without fertility dates or pregnancy details in the payload. The app identity may still be visible.

- [Apple: Requesting notification authorization](https://developer.apple.com/documentation/usernotifications/unusernotificationcenter/requestauthorization(options:completionhandler:))
- [Android: Notification permission](https://developer.android.com/develop/ui/compose/notifications/notification-permission)
- [Apple: Notification design guidance](https://developer.apple.com/design/human-interface-guidelines/notifications)

Android inexact alarms do not require exact-alarm permission and can be delayed by power restrictions. Restore future alarms after reboot and reconcile them after time or time-zone changes. iOS supports local calendar triggers; reconcile pending requests whenever settings or history change and when the app resumes. Reboot and terminated-app time-zone behavior still require real-device verification.

- [Android: Schedule alarms](https://developer.android.com/develop/background-work/services/alarms)
- [Android: Broadcast exceptions](https://developer.android.com/develop/background-work/background-tasks/broadcasts/broadcast-exceptions)
- [Apple: Scheduling local notifications](https://developer.apple.com/library/archive/documentation/NetworkingInternet/Conceptual/RemoteNotificationsPG/SchedulingandHandlingLocalNotifications.html)
- [Apple: Calendar notification triggers](https://developer.apple.com/documentation/usernotifications/uncalendarnotificationtrigger)

Keep any persisted reminder dates encrypted and excluded from backup. Apple backup exclusion can need reapplication after file operations; Android backup controls must cover any added storage.

- [Apple: Backup exclusion](https://developer.apple.com/documentation/foundation/urlresourcekey/isexcludedfrombackupkey)
- [Android: Auto Backup](https://developer.android.com/identity/data/autobackup)
