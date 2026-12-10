package com.elderdavid.nutrilens_ai

import android.content.ClipData
import android.content.Context
import android.content.Intent
import androidx.core.content.FileProvider
import java.io.File
import java.util.UUID

class TrialReportProvider : FileProvider()

internal fun trialShareIntent(context: Context, report: String): Intent {
    val directory = File(context.cacheDir, "weighed-trials")
    check(directory.isDirectory || directory.mkdirs())
    val expiry = System.currentTimeMillis() - 24L * 60 * 60 * 1000
    directory.listFiles()?.filter { it.isFile && it.lastModified() < expiry }?.forEach { it.delete() }
    val file = File(directory, "NutriLens-pruebas-${UUID.randomUUID()}.json")
    file.writeText(report, Charsets.UTF_8)
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.trialreports", file)
    val send = Intent(Intent.ACTION_SEND).apply {
        type = "application/json"
        putExtra(Intent.EXTRA_STREAM, uri)
        clipData = ClipData.newRawUri("Pruebas con báscula", uri)
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
    }
    return Intent.createChooser(send, "Compartir pruebas con báscula")
}
