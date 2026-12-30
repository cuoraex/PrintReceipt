package com.printreceipt.print_receipt

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import java.io.File

/**
 * Lightweight invisible trampoline Activity that receives ACTION_SEND image
 * intents, copies the image safely to cacheDir, launches the single MainActivity
 * task cleanly (never trapping PrintReceipt inside GoPay/ShopeePay's task stack),
 * and immediately finishes itself.
 */
class ShareReceiverActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val sharedUri = extractImageUri(intent)
        val copiedPath = if (sharedUri != null) copyUriToCache(sharedUri) else null

        if (copiedPath != null) {
            val launchIntent = Intent(this, MainActivity::class.java).apply {
                action = MainActivity.ACTION_OPEN_SHARED_IMAGE
                putExtra(MainActivity.EXTRA_SHARED_IMAGE_PATH, copiedPath)
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP,
                )
            }
            startActivity(launchIntent)
        }

        finish()
    }

    private fun extractImageUri(src: Intent?): Uri? {
        if (src == null || src.action != Intent.ACTION_SEND) return null
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            src.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
        } else {
            @Suppress("DEPRECATION")
            src.getParcelableExtra(Intent.EXTRA_STREAM) as? Uri
        } ?: src.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
    }

    private fun copyUriToCache(uri: Uri): String? {
        return try {
            val dir = File(cacheDir, "incoming_share")
            if (!dir.exists()) dir.mkdirs()
            // Clean up any stale shared images older than 1 hour.
            val now = System.currentTimeMillis()
            dir.listFiles()?.forEach { old ->
                if (now - old.lastModified() > 3_600_000L) old.delete()
            }
            val dest = File(dir, "share_$now.jpg")
            contentResolver.openInputStream(uri)?.use { input ->
                dest.outputStream().use { output ->
                    input.copyTo(output)
                    output.flush()
                }
            } ?: return null
            if (dest.length() > 0) dest.absolutePath else null
        } catch (_: Exception) {
            null
        }
    }
}
