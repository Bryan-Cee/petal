package app.petaljournal.petal

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.AtomicFile
import java.io.File
import java.security.KeyStore
import java.text.SimpleDateFormat
import java.util.GregorianCalendar
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

internal object LocalReminders {
    private const val action = "app.petaljournal.petal.REMINDER"
    private const val channel = "petal-reminders"
    private const val keyName = "petal-reminders-v1"

    fun allowed(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED
        ) return false
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(channel, "Reminders", NotificationManager.IMPORTANCE_DEFAULT)
            )
            if (manager.getNotificationChannel(channel).importance ==
                NotificationManager.IMPORTANCE_NONE
            ) return false
        }
        return manager.areNotificationsEnabled()
    }

    private fun file(context: Context) =
        AtomicFile(File(context.noBackupFilesDir, "reminders.bin"))

    private fun key(create: Boolean): SecretKey {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (store.containsAlias(keyName)) return store.getKey(keyName, null) as SecretKey
        check(create) { "Missing reminder key" }
        return KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore").apply {
            init(KeyGenParameterSpec.Builder(
                keyName, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            ).setKeySize(256).setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build())
        }.generateKey()
    }

    private fun readDays(context: Context): List<String> {
        val file = file(context)
        if (!file.baseFile.exists()) return emptyList()
        val bytes = file.readFully()
        require(bytes.size >= 28)
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, key(false), GCMParameterSpec(128, bytes.copyOfRange(0, 12)))
        return String(cipher.doFinal(bytes.copyOfRange(12, bytes.size)), Charsets.UTF_8)
            .split('\n').filter { it.isNotEmpty() }
    }

    private fun alarm(context: Context, index: Int) = PendingIntent.getBroadcast(
        context, 810 + index,
        Intent(context, ReminderReceiver::class.java).setAction(action),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    private fun cancel(context: Context) {
        val manager = context.getSystemService(AlarmManager::class.java)
        for (index in 0..1) manager.cancel(alarm(context, index))
        context.getSystemService(NotificationManager::class.java).cancel(801)
    }

    private fun time(day: String): Long {
        require(day.matches(Regex("\\d{4}-\\d{2}-\\d{2}")))
        val parts = day.split('-').map { it.toInt() }
        return GregorianCalendar(TimeZone.getDefault(), Locale.US).apply {
            isLenient = false
            clear()
            set(parts[0], parts[1] - 1, parts[2], 9, 0, 0)
        }.timeInMillis
    }

    fun schedule(context: Context, days: List<String>): Boolean {
        require(days.size <= 2)
        days.forEach { time(it) }
        cancel(context)
        val file = file(context)
        file.delete()
        check(!file.baseFile.exists()) { "Cannot clear reminders" }
        if (days.isEmpty()) return true
        if (!allowed(context)) return false
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key(true))
        val bytes = cipher.iv + cipher.doFinal(days.distinct().joinToString("\n").toByteArray(Charsets.UTF_8))
        val output = file.startWrite()
        try {
            output.write(bytes)
            file.finishWrite(output)
        } catch (error: Exception) {
            file.failWrite(output)
            throw error
        }
        reschedule(context)
        return true
    }

    fun reschedule(context: Context) {
        cancel(context)
        if (!allowed(context)) return
        val manager = context.getSystemService(AlarmManager::class.java)
        for ((index, day) in readDays(context).withIndex()) {
            val at = time(day)
            if (at > System.currentTimeMillis()) {
                manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, alarm(context, index))
            }
        }
    }

    fun receive(context: Context, intent: Intent) {
        if (intent.action != action) {
            reschedule(context)
            return
        }
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        if (!allowed(context) || today !in readDays(context)) return
        val open = PendingIntent.getActivity(
            context, 801, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, channel)
        } else {
            Notification.Builder(context)
        }
        context.getSystemService(NotificationManager::class.java).notify(
            801, builder.setSmallIcon(android.R.drawable.ic_popup_reminder)
                .setContentTitle("Reminder")
                .setContentText("Open Petal to view your latest estimate.")
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setContentIntent(open).setAutoCancel(true).build()
        )
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            LocalReminders.receive(context, intent)
        } catch (_: Exception) {
            // An unreadable schedule must never produce a stale health reminder.
            runCatching { LocalReminders.schedule(context, emptyList()) }
        }
    }
}
