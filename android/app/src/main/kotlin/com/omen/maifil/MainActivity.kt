package com.omen.maifil

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.media.AudioManager
import android.media.MediaMetadataRetriever
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.provider.DocumentsContract
import android.provider.DocumentsContract.Document
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Access to the song folder through Android's own folder picker, which works the
 * same for internal storage and SD cards. Only read access is ever requested.
 */
class MainActivity : AudioServiceActivity() {
    private var pendingPick: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val app = applicationContext
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "maifil/volume")
            .setMethodCallHandler { call, result ->
                changeVolume(app, call.arguments as Int)
                result.success(null)
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "maifil/folder")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "dataDir" -> result.success(app.filesDir.path)
                    "pick" -> pick(result)
                    "canRead" -> {
                        val tree = Uri.parse(call.arguments as String)
                        inBackground(result) {
                            try {
                                children(app, tree, DocumentsContract.getTreeDocumentId(tree))
                                true
                            } catch (e: Exception) {
                                false
                            }
                        }
                    }
                    "cover" -> {
                        val song = Uri.parse(call.arguments as String)
                        inBackground(result) { cover(app, song) }
                    }
                    "release" -> {
                        try {
                            app.contentResolver.releasePersistableUriPermission(
                                Uri.parse(call.arguments as String),
                                Intent.FLAG_GRANT_READ_URI_PERMISSION
                            )
                        } catch (e: SecurityException) {
                            // Access was already gone.
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun pick(result: MethodChannel.Result) {
        pendingPick?.success(null)
        pendingPick = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
            .putExtra(Intent.EXTRA_LOCAL_ONLY, true)
            .addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
            )
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, PICK_FOLDER)
        } catch (e: Exception) {
            pendingPick = null
            result.error("failed", e.message, null)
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
        val tree = data?.data
        if (resultCode != Activity.RESULT_OK || tree == null) {
            result.success(null)
            return
        }
        val app = applicationContext
        inBackground(result) { checkAndKeep(app, tree) }
    }

    private class Problem(val code: String) : Exception(code)

    companion object {
        private const val PICK_FOLDER = 4107
        private val worker = Executors.newSingleThreadExecutor()
        private val main = Handler(Looper.getMainLooper())

        private fun inBackground(result: MethodChannel.Result, work: () -> Any?) {
            worker.execute {
                try {
                    val value = work()
                    main.post { result.success(value) }
                } catch (e: Exception) {
                    val code = (e as? Problem)?.code ?: "failed"
                    main.post { result.error(code, e.message, null) }
                }
            }
        }

        /** Access is only kept, so that it survives restarts, once the folder is right. */
        private fun checkAndKeep(context: Context, tree: Uri): Map<String, String> {
            val inside = children(context, tree, DocumentsContract.getTreeDocumentId(tree))
            fun folder(name: String) =
                inside.firstOrNull { it.second.equals(name, ignoreCase = true) }?.first
                    ?: throw Problem("missing")
            val artist = folder("ARTIST")
            val geetmala = folder("GEETMALA")

            // Songs are opened by name, without listing the folder. A few pickers,
            // such as Downloads, number their files, and that cannot work.
            val sample = children(context, tree, artist, limit = 1).firstOrNull()
            if (sample != null && sample.first != "$artist/${sample.second}") {
                throw Problem("unsupported")
            }

            context.contentResolver.takePersistableUriPermission(
                tree, Intent.FLAG_GRANT_READ_URI_PERMISSION
            )
            return mapOf(
                "uri" to tree.toString(),
                "artistId" to artist,
                "geetmalaId" to geetmala,
            )
        }

        /** The picture stored inside a song file, if there is one. */
        private fun cover(context: Context, song: Uri): ByteArray? {
            val reader = MediaMetadataRetriever()
            return try {
                reader.setDataSource(context, song)
                reader.embeddedPicture
            } catch (e: Exception) {
                null
            } finally {
                try {
                    reader.release()
                } catch (e: Exception) {
                    // Nothing useful to do.
                }
            }
        }

        /** Same as the phone's volume keys, with Android's own volume bar shown. */
        private fun changeVolume(context: Context, steps: Int) {
            val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
            val direction =
                if (steps > 0) AudioManager.ADJUST_RAISE else AudioManager.ADJUST_LOWER
            repeat(Math.abs(steps)) {
                audio.adjustStreamVolume(
                    AudioManager.STREAM_MUSIC, direction, AudioManager.FLAG_SHOW_UI
                )
            }
        }

        /** Id and name of what is directly inside a folder. */
        private fun children(
            context: Context,
            tree: Uri,
            folderId: String,
            limit: Int = Int.MAX_VALUE,
        ): List<Pair<String, String>> {
            val found = ArrayList<Pair<String, String>>()
            val cursor = context.contentResolver.query(
                DocumentsContract.buildChildDocumentsUriUsingTree(tree, folderId),
                arrayOf(Document.COLUMN_DOCUMENT_ID, Document.COLUMN_DISPLAY_NAME),
                null, null, null
            ) ?: throw Problem("failed")
            cursor.use {
                while (found.size < limit && it.moveToNext()) {
                    found.add(it.getString(0) to (it.getString(1) ?: ""))
                }
            }
            return found
        }
    }
}
