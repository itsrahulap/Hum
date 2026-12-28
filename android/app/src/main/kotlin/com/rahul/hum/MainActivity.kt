package com.rahul.hum

import android.Manifest
import android.app.Activity
import android.content.ActivityNotFoundException
import android.app.RecoverableSecurityException
import android.content.ContentUris
import android.content.ContentValues
import android.content.Intent
import android.content.IntentSender
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Bundle
import android.os.Build
import android.provider.MediaStore
import android.util.Log
import android.util.Size
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executor
import java.util.concurrent.Executors

private const val PERMISSION_REQUEST = 4101
private const val DELETE_REQUEST = 4102
private const val BACKUP_REQUEST = 4103
private const val WRITE_REQUEST = 4104
private const val BACKUP_LIMIT = 5 * 1024 * 1024

class MainActivity : AudioServiceActivity() {
    private val io = Executors.newSingleThreadExecutor()
    private val artwork = Executors.newFixedThreadPool(2)
    private var permissionResult: MethodChannel.Result? = null
    private var deleteResult: MethodChannel.Result? = null
    private var pendingDelete = emptyList<Uri>()
    private val deleted = mutableListOf<Uri>()
    private var tagResult: MethodChannel.Result? = null
    private var tagJob: Triple<Uri, String, String?>? = null
    private var backupResult: MethodChannel.Result? = null
    private val audioPermission
        get() =
            if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO
            else Manifest.permission.READ_EXTERNAL_STORAGE

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startService(Intent(this, CloseService::class.java))
    }

    override fun popSystemNavigator() = moveTaskToBack(true)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "hum/media").setMethodCallHandler { call, result ->
            when (call.method) {
                "permission" -> permission(result)
                "art" -> background(result, artwork) {
                    art(Uri.parse(call.argument<String>("uri")!!), call.argument<Int>("size")!!)
                }
                "scan" -> background(result) { scan() }
                "save" -> background(result) {
                    save(
                        call.argument<String>("path")!!,
                        call.argument<String>("fileName")!!,
                        call.argument<String>("title")!!,
                        call.argument<String>("mimeType")!!,
                    )
                }
                "delete" -> delete(call.argument<List<String>>("uris")!!.map(Uri::parse), result)
                "writeTags" -> writeTags(
                    Triple(Uri.parse(call.argument<String>("uri")!!), call.argument<String>("title")!!, call.argument<String>("artist")),
                    result,
                )
                "exportBackup" -> background(result) {
                    exportBackup(call.argument<String>("fileName")!!, call.argument<String>("json")!!)
                }
                "pickBackup" -> pickBackup(result)
                "widget" -> {
                    HumWidget.update(
                        applicationContext,
                        call.argument<String>("title")!!,
                        call.argument<String>("artist")!!,
                        call.argument<Boolean>("playing")!!,
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun background(result: MethodChannel.Result, on: Executor = io, work: () -> Any?) {
        on.execute {
            try {
                val value = work()
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error(if (e is IllegalArgumentException) "not-audio" else "media", e.message, null) }
            }
        }
    }

    private fun permission(result: MethodChannel.Result) {
        if (checkSelfPermission(audioPermission) == PackageManager.PERMISSION_GRANTED) return result.success(true)
        if (permissionResult != null) return result.success(false)
        permissionResult = result
        requestPermissions(arrayOf(audioPermission), PERMISSION_REQUEST)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != PERMISSION_REQUEST) return
        permissionResult?.success(grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED)
        permissionResult = null
    }

    private fun scan(): List<Map<String, Any>> {
        val columns = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.RELATIVE_PATH,
        )
        val songs = mutableListOf<Map<String, Any>>()
        contentResolver.query(
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
            columns,
            "${MediaStore.Audio.Media.IS_MUSIC} != 0",
            null,
            "${MediaStore.Audio.Media.DATE_ADDED} DESC",
        )?.use { cursor ->
            while (cursor.moveToNext()) {
                val artist = cursor.getString(2)
                songs.add(
                    mapOf(
                        "uri" to songUri(cursor.getLong(0)).toString(),
                        "title" to (cursor.getString(1) ?: "Unknown title"),
                        "artist" to if (artist == null || artist == MediaStore.UNKNOWN_STRING) "Unknown artist" else artist,
                        "durationMs" to cursor.getLong(3),
                        "addedMs" to cursor.getLong(4) * 1000,
                        "folder" to (cursor.getString(5)?.ifEmpty { null } ?: "/"),
                    ),
                )
            }
        }
        return songs
    }

    private fun art(uri: Uri, size: Int): ByteArray {
        val bytes = ByteArrayOutputStream()
        contentResolver.loadThumbnail(uri, Size(size, size), null).compress(Bitmap.CompressFormat.JPEG, 90, bytes)
        return bytes.toByteArray()
    }

    private fun songUri(id: Long) = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)

    private fun tags(path: String, title: String): Map<String, Any> {
        val reader = MediaMetadataRetriever()
        try {
            reader.setDataSource(path)
            fun read(key: Int) = reader.extractMetadata(key)?.takeIf { it.isNotBlank() }
            require(read(MediaMetadataRetriever.METADATA_KEY_HAS_AUDIO) != null) { "No audio" }
            return mapOf(
                "title" to (read(MediaMetadataRetriever.METADATA_KEY_TITLE) ?: title),
                "artist" to (read(MediaMetadataRetriever.METADATA_KEY_ARTIST) ?: "Unknown artist"),
                "durationMs" to (read(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toIntOrNull() ?: 0),
            )
        } catch (e: RuntimeException) {
            throw IllegalArgumentException("Not an audio file", e)
        } finally {
            reader.release()
        }
    }

    private fun save(path: String, fileName: String, title: String, mimeType: String): Map<String, Any> {
        val tags = tags(path, title)
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, fileName)
            put(MediaStore.Audio.Media.TITLE, tags["title"] as String)
            put(MediaStore.Audio.Media.ARTIST, tags["artist"] as String)
            put(MediaStore.Audio.Media.MIME_TYPE, mimeType)
            put(MediaStore.Audio.Media.RELATIVE_PATH, "Music/Hum")
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        val collection = MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = contentResolver.insert(collection, values) ?: error("Could not create the file")
        var saved = false
        try {
            (contentResolver.openOutputStream(uri) ?: error("Could not open the file")).use { out ->
                File(path).inputStream().use { it.copyTo(out) }
            }
            val done = ContentValues().apply { put(MediaStore.Audio.Media.IS_PENDING, 0) }
            check(contentResolver.update(uri, done, null, null) == 1) { "Could not publish the file" }
            saved = true
        } finally {
            if (!saved) contentResolver.delete(uri, null, null)
        }
        return tags + ("uri" to songUri(ContentUris.parseId(uri)).toString())
    }

    private fun delete(uris: List<Uri>, result: MethodChannel.Result) {
        if (deleteResult != null) return result.success(emptyList<String>())
        deleteResult = result
        deleted.clear()
        runDelete(uris, null)
    }

    private fun runDelete(uris: List<Uri>, asked: Uri?) {
        io.execute {
            val denied = mutableListOf<Pair<Uri, SecurityException>>()
            for (uri in uris) {
                try {
                    if (contentResolver.delete(uri, null, null) > 0 || isGone(uri)) deleted.add(uri)
                } catch (e: SecurityException) {
                    if (isGone(uri)) deleted.add(uri) else denied.add(uri to e)
                } catch (e: Exception) {
                    Log.w("hum", "delete failed", e)
                }
            }
            runOnUiThread {
                if (denied.isEmpty() || denied.first().first == asked) finishDelete() else askDelete(denied)
            }
        }
    }

    private fun isGone(uri: Uri): Boolean {
        if (checkSelfPermission(audioPermission) != PackageManager.PERMISSION_GRANTED) return false
        val columns = arrayOf(MediaStore.Audio.Media._ID)
        return runCatching { contentResolver.query(uri, columns, null, null, null)?.use { it.count == 0 } }
            .getOrNull() == true
    }

    private fun askDelete(denied: List<Pair<Uri, SecurityException>>) {
        pendingDelete = denied.map { it.first }
        try {
            val sender = if (Build.VERSION.SDK_INT >= 30) {
                MediaStore.createDeleteRequest(contentResolver, pendingDelete).intentSender
            } else {
                (denied.first().second as? RecoverableSecurityException)?.userAction?.actionIntent?.intentSender
                    ?: return finishDelete()
            }
            startIntentSenderForResult(sender, DELETE_REQUEST, null, 0, 0, 0)
        } catch (failed: IntentSender.SendIntentException) {
            finishDelete()
        } catch (failed: IllegalArgumentException) {
            finishDelete()
        }
    }

    private fun finishDelete() {
        pendingDelete = emptyList()
        deleteResult?.success(deleted.map { it.toString() })
        deleteResult = null
    }

    private fun writeTags(job: Triple<Uri, String, String?>, result: MethodChannel.Result) {
        if (tagResult != null) return result.success("failed")
        tagResult = result
        tagJob = job
        runWriteTags(true)
    }

    private fun runWriteTags(mayAsk: Boolean) {
        val (uri, title, artist) = tagJob ?: return finishTags("failed")
        io.execute {
            try {
                val written = TagWriter.write(this, uri, title, artist)
                runOnUiThread { finishTags(if (written) "ok" else "unsupported") }
            } catch (e: SecurityException) {
                runOnUiThread { if (mayAsk) askWrite(uri, e) else finishTags("failed") }
            } catch (e: Throwable) {
                Log.w("hum", "tags not written", e)
                runOnUiThread { finishTags("failed") }
            }
        }
    }

    private fun askWrite(uri: Uri, e: SecurityException) {
        try {
            val sender = if (Build.VERSION.SDK_INT >= 30) {
                MediaStore.createWriteRequest(contentResolver, listOf(uri)).intentSender
            } else {
                (e as? RecoverableSecurityException)?.userAction?.actionIntent?.intentSender
                    ?: return finishTags("failed")
            }
            startIntentSenderForResult(sender, WRITE_REQUEST, null, 0, 0, 0)
        } catch (failed: IntentSender.SendIntentException) {
            finishTags("failed")
        } catch (failed: IllegalArgumentException) {
            finishTags("failed")
        }
    }

    private fun finishTags(outcome: String) {
        tagJob = null
        tagResult?.success(outcome)
        tagResult = null
    }

    private fun exportBackup(fileName: String, json: String): Any? {
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, fileName)
            put(MediaStore.Downloads.MIME_TYPE, "application/json")
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val collection = MediaStore.Downloads.getContentUri(MediaStore.VOLUME_EXTERNAL_PRIMARY)
        val uri = contentResolver.insert(collection, values) ?: error("Could not create the file")
        var saved = false
        try {
            (contentResolver.openOutputStream(uri) ?: error("Could not open the file")).use {
                it.write(json.toByteArray())
            }
            val done = ContentValues().apply { put(MediaStore.Downloads.IS_PENDING, 0) }
            check(contentResolver.update(uri, done, null, null) == 1) { "Could not publish the file" }
            saved = true
        } finally {
            if (!saved) contentResolver.delete(uri, null, null)
        }
        return null
    }

    private fun pickBackup(result: MethodChannel.Result) {
        if (backupResult != null) return result.success(null)
        backupResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*")
        try {
            startActivityForResult(intent, BACKUP_REQUEST)
        } catch (e: ActivityNotFoundException) {
            backupResult = null
            result.error("media", e.message, null)
        }
    }

    private fun readBackup(uri: Uri): String {
        val input = contentResolver.openInputStream(uri) ?: error("Could not open the file")
        input.use {
            val out = ByteArrayOutputStream()
            val chunk = ByteArray(8192)
            while (true) {
                val read = it.read(chunk)
                if (read < 0) break
                out.write(chunk, 0, read)
                check(out.size() <= BACKUP_LIMIT) { "File too large" }
            }
            return out.toString("UTF-8")
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == BACKUP_REQUEST) {
            val result = backupResult ?: return
            backupResult = null
            val uri = data?.data
            if (resultCode != Activity.RESULT_OK || uri == null) return result.success(null)
            return background(result) { readBackup(uri) }
        }
        if (requestCode == WRITE_REQUEST) {
            return if (resultCode == Activity.RESULT_OK) runWriteTags(false) else finishTags("failed")
        }
        if (requestCode != DELETE_REQUEST) return
        when {
            resultCode != Activity.RESULT_OK -> finishDelete()
            Build.VERSION.SDK_INT >= 30 -> {
                deleted.addAll(pendingDelete)
                finishDelete()
            }
            else -> runDelete(pendingDelete, pendingDelete.firstOrNull())
        }
    }
}
