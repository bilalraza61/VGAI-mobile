package com.visionguard.vgai_mobile

import android.app.NotificationChannel
import android.app.NotificationManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createIncidentChannel()
    }

    // Incident pushes use this channel (the backend sends channel_id
    // "incident_alerts"). High importance makes them pop up on screen with
    // sound; the default FCM channel would only show a silent icon.
    private fun createIncidentChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(
            "incident_alerts",
            "Incident alerts",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "Weapon, fire and fall detections from your cameras"
            enableVibration(true)
            lockscreenVisibility = android.app.Notification.VISIBILITY_PRIVATE
        }
        getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
    }
}
