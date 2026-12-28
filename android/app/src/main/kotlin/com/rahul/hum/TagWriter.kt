package com.rahul.hum

import android.content.ContentResolver
import android.content.ContentUris
import android.content.Context
import android.media.MediaExtractor
import android.media.MediaFormat
import android.net.Uri
import android.os.ParcelFileDescriptor
import android.provider.MediaStore
import com.kyant.taglib.TagLib
import java.io.File
import java.io.FileOutputStream
import java.nio.ByteBuffer
import kotlin.math.abs

object TagWriter {
    val overwriting = Any()

    private data class Audio(val durationUs: Long, val samples: Int, val bytes: Long) {
        fun matches(other: Audio) =
            samples == other.samples && bytes == other.bytes && abs(durationUs - other.durationUs) < 1_000_000
    }

    fun write(context: Context, uri: Uri, title: String, artist: String?): Boolean {
        val resolver = context.contentResolver
        val name = resolver.query(uri, arrayOf(MediaStore.Audio.Media.DISPLAY_NAME), null, null, null)
            ?.use { if (it.moveToFirst()) it.getString(0) else null } ?: error("Song not found")
        val type = name.substringAfterLast('.', "").lowercase()
        if (type != "mp3" && type != "m4a") return false
        resolver.openFileDescriptor(uri, "rw")!!.close()

        val folder = File(context.filesDir, "tag-backup").apply { mkdirs() }
        val backup = File(folder, "${ContentUris.parseId(uri)}.$type")
        val copy = File(context.cacheDir, "tag-edit.$type")
        if (backup.exists()) {
            val intact = runCatching { audio { setDataSource(context, uri, null) }.matches(audio(backup)) }
            if (intact.getOrDefault(false)) backup.delete() else synchronized(overwriting) { overwrite(resolver, backup, uri) }
        }
        var touched = false
        var safe = false
        try {
            val part = File(folder, "part")
            resolver.openInputStream(uri)!!.use { from -> part.outputStream().use { from.copyTo(it) } }
            check(part.renameTo(backup)) { "Could not keep a copy" }
            backup.copyTo(copy, overwrite = true)
            retag(copy, title, artist)
            check(audio(copy).matches(audio(backup))) { "Audio changed" }
            synchronized(overwriting) {
                touched = true
                try {
                    overwrite(resolver, copy, uri)
                } catch (e: Exception) {
                    overwrite(resolver, backup, uri)
                    safe = true
                    throw e
                }
                safe = true
            }
        } finally {
            copy.delete()
            if (safe || !touched) backup.delete()
        }
        return true
    }

    private fun retag(file: File, title: String, artist: String?) {
        ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_WRITE).use { fd ->
            val before = TagLib.getMetadata(fd.dup().detachFd(), true) ?: error("Unreadable tags")
            val tags = HashMap(before.propertyMap)
            tags["TITLE"] = arrayOf(title)
            if (artist != null) tags["ARTIST"] = arrayOf(artist)
            check(TagLib.savePropertyMap(fd.dup().detachFd(), tags)) { "Could not write tags" }
            val after = TagLib.getMetadata(fd.dup().detachFd(), true) ?: error("Unreadable tags")
            check(after.propertyMap["TITLE"]?.firstOrNull() == title) { "Title not written" }
            check(after.propertyMap.keys.containsAll(before.propertyMap.keys)) { "Tags lost" }
            check(after.pictures.map { it.data.size } == before.pictures.map { it.data.size }) { "Artwork lost" }
        }
    }

    private fun audio(file: File) = audio { setDataSource(file.path) }

    private fun audio(source: MediaExtractor.() -> Unit): Audio {
        val extractor = MediaExtractor()
        try {
            extractor.source()
            val track = (0 until extractor.trackCount).first {
                extractor.getTrackFormat(it).getString(MediaFormat.KEY_MIME)!!.startsWith("audio/")
            }
            val format = extractor.getTrackFormat(track)
            val duration = if (format.containsKey(MediaFormat.KEY_DURATION)) format.getLong(MediaFormat.KEY_DURATION) else 0
            extractor.selectTrack(track)
            val buffer = ByteBuffer.allocate(1 shl 20)
            var samples = 0
            var bytes = 0L
            while (true) {
                val size = extractor.readSampleData(buffer, 0)
                if (size < 0) break
                samples++
                bytes += size
                extractor.advance()
            }
            check(samples > 0) { "No audio" }
            return Audio(duration, samples, bytes)
        } finally {
            extractor.release()
        }
    }

    private fun overwrite(resolver: ContentResolver, from: File, to: Uri) {
        resolver.openFileDescriptor(to, "rwt")!!.use { fd ->
            val out = FileOutputStream(fd.fileDescriptor)
            from.inputStream().use { it.copyTo(out) }
            out.fd.sync()
        }
    }
}
