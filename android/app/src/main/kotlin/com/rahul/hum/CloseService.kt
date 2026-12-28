package com.rahul.hum

import android.app.NotificationManager
import android.app.Service
import android.content.Intent
import android.os.IBinder
import android.os.Process

class CloseService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int) = START_NOT_STICKY

    override fun onTaskRemoved(rootIntent: Intent?) {
        getSystemService(NotificationManager::class.java).cancelAll()
        HumWidget.closed(this)
        synchronized(TagWriter.overwriting) { Process.killProcess(Process.myPid()) }
    }
}
