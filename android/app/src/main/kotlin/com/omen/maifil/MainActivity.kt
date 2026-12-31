package com.omen.maifil

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.IOException
import java.util.concurrent.Executors

/**
 * Folder access through Android's own folder picker, which works the same for
 * internal storage and SD cards. Only read access is ever requested.
 */
class MainActivity : AudioServiceActivity() {
    private val main = Handler(Looper.getMainLooper())
    private var pendingPick: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val app = applicationContext
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "maifil/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "dataDir" -> result.success(app.filesDir.path)
                    "pickFolder" -> pickFolder(result)
                    "listAudio" -> {
                        val uri = Uri.parse(call.arguments as String)
                        inBackground(result) { listAudio(app, uri) }
                    }
                    "readInfo" -> {
                        val uris = (call.arguments as List<*>).map { Uri.parse(it as String) }
                        inBackground(result) { uris.map { readInfo(app, it) } }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun inBackground(result: MethodChannel.Result, work: () -> Any) {
        worker.execute {
            try {
                val value = work()
                main.post { result.success(value) }
            } catch (e: Exception) {
                main.post { result.error("device", e.message ?: e.toString(), null) }
            }
        }
    }

    private fun pickFolder(result: MethodChannel.Result) {
        pendingPick?.success(null)
        pendingPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
            .addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
            )
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, PICK_FOLDER)
        } catch (e: Exception) {
            pendingPick = null
            result.error("device", "This device has no folder picker.", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PICK_FOLDER) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pendingPick ?: return
        pendingPick = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        try {
            contentResolver.takePersistableUriPermission(
                uri, Intent.FLAG_GRANT_READ_URI_PERMISSION
            )
            result.success(mapOf("uri" to uri.toString(), "name" to folderName(uri)))
        } catch (e: Exception) {
            result.error("device", e.message ?: e.toString(), null)
        }
    }

    /** Document ids look like `primary:Music/Hindi`, or `1A2B-3C4D:` for a whole card. */
    private fun folderName(tree: Uri): String {
        val id = DocumentsContract.getTreeDocumentId(tree)
        val name = id.substringAfterLast('/').substringAfterLast(':')
        return name.ifEmpty { "SD card" }
    }

    companion object {
        private const val PICK_FOLDER = 4107
        private val worker = Executors.newSingleThreadExecutor()
        private val audioName =
            Regex(""".*\.(mp3|m4a|aac|flac|ogg|opus|wav|wma)""", RegexOption.IGNORE_CASE)

        /**
         * Every audio file below [tree]. Fails as a whole if any folder cannot be
         * read, so a removed SD card never looks like an empty library.
         */
        private fun listAudio(context: Context, tree: Uri): List<Map<String, Any>> {
            val found = ArrayList<Map<String, Any>>()
            val folders = ArrayDeque<Pair<String, String>>()
            folders.add(DocumentsContract.getTreeDocumentId(tree) to "")
            val columns = arrayOf(
                Document.COLUMN_DOCUMENT_ID,
                Document.COLUMN_DISPLAY_NAME,
                Document.COLUMN_MIME_TYPE,
                Document.COLUMN_SIZE,
                Document.COLUMN_LAST_MODIFIED,
            )
            while (folders.isNotEmpty()) {
                val (folderId, prefix) = folders.removeFirst()
                val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, folderId)
                val cursor = context.contentResolver.query(children, columns, null, null, null)
                    ?: throw IOException("Cannot read folder $prefix")
                cursor.use {
                    while (it.moveToNext()) {
                        val id = it.getString(0)
                        val name = it.getString(1) ?: continue
                        val type = it.getString(2) ?: ""
                        if (name.startsWith(".")) continue
                        if (type == Document.MIME_TYPE_DIR) {
                            folders.add(id to "$prefix$name/")
                        } else if (audioName.matches(name)) {
                            found.add(
                                mapOf(
                                    "path" to prefix + name,
                                    "uri" to DocumentsContract
                                        .buildDocumentUriUsingTree(tree, id).toString(),
                                    "size" to it.getLong(3),
                                    "modified" to it.getLong(4),
                                )
                            )
                        }
                    }
                }
            }
            return found
        }

        private fun readInfo(context: Context, uri: Uri): Map<String, Any?> {
            val reader = MediaMetadataRetriever()
            return try {
                reader.setDataSource(context, uri)
                val ms = reader
                    .extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                    ?.toLongOrNull()
                mapOf(
                    "title" to reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_TITLE),
                    "artist" to reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ARTIST),
                    "album" to reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ALBUM),
                    "composer" to
                        reader.extractMetadata(MediaMetadataRetriever.METADATA_KEY_COMPOSER),
                    "ms" to ms,
                )
            } catch (e: Exception) {
                mapOf("damaged" to true)
            } finally {
                try {
                    reader.release()
                } catch (e: Exception) {
                    // Nothing useful to do.
                }
            }
        }
    }
}
