package com.aurora.music

import android.content.Context
import java.io.File
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Keeps the last uncaught exceptions in a small file so a crash can be read inside the app
 * (Settings > All settings > About > Last crash) instead of vanishing with the process.
 */
object CrashLog {
    private const val FILE = "crash.log"
    private const val MAX = 48_000

    fun install(context: Context) {
        val app = context.applicationContext
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            runCatching {
                val stamp = SimpleDateFormat("yyyy-MM-dd HH:mm:ss", Locale.US).format(Date())
                val text = "[$stamp] thread=${thread.name}\n${error.stackTraceToString()}\n\n"
                val f = File(app.filesDir, FILE)
                val old = if (f.exists()) f.readText() else ""
                f.writeText((text + old).take(MAX))
            }
            previous?.uncaughtException(thread, error)
        }
    }

    fun read(context: Context): String =
        runCatching { File(context.filesDir, FILE).takeIf { it.exists() }?.readText() ?: "" }.getOrDefault("")

    fun clear(context: Context) {
        runCatching { File(context.filesDir, FILE).delete() }
    }
}
