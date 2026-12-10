package com.elderdavid.nutrilens_ai

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract as Docs
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.security.SecureRandom
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone
import java.util.UUID
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

class MainActivity : FlutterActivity() {
    private val io = Executors.newSingleThreadExecutor()
    private val prefs by lazy { getSharedPreferences("nutrilens_folder", MODE_PRIVATE) }
    private var pending: Pair<MethodCall, MethodChannel.Result>? = null
    private val grants = Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_WRITE_URI_PERMISSION
    private val limit = 8 * 1024 * 1024
    private val magic = "NutriLens01".toByteArray()
    private fun folder(): Uri? = prefs.getString("folder", null)?.let(Uri::parse)

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nutrilens/planner").setMethodCallHandler { call, result ->
            val intent = when (call.method) {
                "dictate" -> Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                    putExtra(RecognizerIntent.EXTRA_LANGUAGE, "es-CO")
                    putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                }
                "link" -> Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).addFlags(grants or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                "saveTrials" -> Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/json"
                    putExtra(Intent.EXTRA_TITLE, "NutriLens-pruebas.json")
                }
                "export" -> Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "application/octet-stream"
                    putExtra(Intent.EXTRA_TITLE, fileName())
                }
                "import" -> Intent(Intent.ACTION_OPEN_DOCUMENT).apply { addCategory(Intent.CATEGORY_OPENABLE); type = "*/*" }
                else -> null
            }
            if (intent == null) {
                if (call.method !in setOf("shareTrials","linked","unlink","versions","push","pull","delete")) { result.notImplemented(); return@setMethodCallHandler }
                background(call, result, null)
            } else if (pending != null) {
                result.error("busy","Hay otra operación en curso.",null)
            } else {
                pending = call to result
                try { startActivityForResult(intent, 7243) }
                catch (e: Exception) { pending = null; result.error("unavailable","El servicio de Android no está disponible.",null) }
            }
        }
    }
    @Deprecated("Android activity result bridge")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 7243) return
        val (call,result) = pending ?: return
        pending = null
        if (resultCode != Activity.RESULT_OK || data == null) { result.success(null); return }
        if (call.method == "dictate") { result.success(data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()); return }
        background(call,result,data.data)
    }
    private fun fileName(): String {
        val date = SimpleDateFormat("yyyy-MM-dd_HHmmss",Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }
        return "NutriLens_" + date.format(Date()) + "_" + UUID.randomUUID().toString().take(8) + ".nlbackup"
    }
    private fun background(call: MethodCall,result: MethodChannel.Result,uri: Uri?) {
        io.execute {
            try {
                val value: Any? = when(call.method) {
                    "shareTrials" -> trialShareIntent(this, requireNotNull(call.argument<String>("report")))
                    "saveTrials" -> {
                        val report = requireNotNull(call.argument<String>("report"))
                        requireNotNull(contentResolver.openOutputStream(requireNotNull(uri), "wt")).bufferedWriter(Charsets.UTF_8).use { it.write(report) }
                        true
                    }
                    "linked" -> folder()!=null
                    "link" -> {
                        val chosen = requireNotNull(uri)
                        contentResolver.takePersistableUriPermission(chosen,grants)
                        val old = folder()
                        prefs.edit().putString("folder",chosen.toString()).apply()
                        if(old!=null && old!=chosen) release(old)
                        true
                    }
                    "unlink" -> { folder()?.let(::release); prefs.edit().remove("folder").apply(); true }
                    "versions" -> versions().map { mapOf("id" to it.first.toString(),"name" to it.second) }
                    "push","export" -> {
                        val plain = call.argument<String>("snapshot")!!.toByteArray()
                        require(plain.size <= limit)
                        val sealed = encrypt(plain,call.argument<String>("password")!!)
                        val target = if(call.method=="export") requireNotNull(uri) else {
                            val tree = requireNotNull(folder())
                            val parent = Docs.buildDocumentUriUsingTree(tree,Docs.getTreeDocumentId(tree))
                            requireNotNull(Docs.createDocument(contentResolver,parent,"application/octet-stream",fileName()))
                        }
                        try { requireNotNull(contentResolver.openOutputStream(target,"wt")).use { it.write(sealed) } }
                        catch (e: Exception) { if(call.method=="push") runCatching { Docs.deleteDocument(contentResolver,target) }; throw e }
                        true
                    }
                    "pull","import" -> {
                        val target = if(call.method=="import") requireNotNull(uri) else selected(call)
                        val bytes = requireNotNull(contentResolver.openInputStream(target)).use { input ->
                            val out = ByteArrayOutputStream()
                            val buffer = ByteArray(8192)
                            while(true){ val n=input.read(buffer); if(n < 0) break; require(out.size()+n<=limit+128); out.write(buffer,0,n) }
                            out.toByteArray()
                        }
                        decrypt(bytes,call.argument<String>("password")!!).toString(Charsets.UTF_8)
                    }
                    "delete" -> { check(Docs.deleteDocument(contentResolver, selected(call))); true }
                    else -> error("Unknown operation")
                }
                runOnUiThread {
                    if (value is Intent) {
                        try { startActivity(value); result.success(true) }
                        catch (e: Exception) { result.error("share", "No se pudo abrir el menú de compartir.", null) }
                    } else result.success(value)
                }
            } catch (e: Exception) {
                runOnUiThread { result.error("storage","Comprueba la contraseña, el archivo y el acceso al destino. Tamaño máximo: 8 MiB.",null) }
            }
        }
    }
    private fun release(uri: Uri) { runCatching { contentResolver.releasePersistableUriPermission(uri, grants) } }
    private fun selected(call: MethodCall): Uri = versions().first { it.first.toString()==call.argument<String>("id") }.first
    private fun versions(): List<Pair<Uri,String>> {
        val tree = requireNotNull(folder())
        val children = Docs.buildChildDocumentsUriUsingTree(tree,Docs.getTreeDocumentId(tree))
        val columns = arrayOf(Docs.Document.COLUMN_DOCUMENT_ID,Docs.Document.COLUMN_DISPLAY_NAME)
        val list = mutableListOf<Pair<Uri,String>>()
        requireNotNull(contentResolver.query(children,columns,null,null,null)).use { c ->
            while(c.moveToNext()){
                val name=c.getString(1) ?: continue
                if(name.startsWith("NutriLens_") && name.endsWith(".nlbackup")) list.add(Docs.buildDocumentUriUsingTree(tree,c.getString(0)) to name)
            }
        }
        return list.sortedByDescending { it.second }
    }
    private fun cipher(mode: Int, password: String, salt: ByteArray, iv: ByteArray): Cipher {
        require(password.length in 10..256)
        val spec = PBEKeySpec(password.toCharArray(),salt,600000,256)
        val key = try { SecretKeyFactory.getInstance("PBKDF2WithHmacSHA1").generateSecret(spec).encoded } finally { spec.clearPassword() }
        return Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(mode,SecretKeySpec(key,"AES"),GCMParameterSpec(128,iv))
            key.fill(0)
            updateAAD(magic)
        }
    }
    private fun encrypt(data: ByteArray,password: String): ByteArray {
        val rng=SecureRandom()
        val salt=ByteArray(16).also(rng::nextBytes)
        val iv=ByteArray(12).also(rng::nextBytes)
        return magic + salt + iv + cipher(Cipher.ENCRYPT_MODE,password,salt,iv).doFinal(data)
    }
    private fun decrypt(data: ByteArray,password: String): ByteArray {
        val i=magic.size
        require(data.size>=i+44 && data.copyOfRange(0,i).contentEquals(magic))
        return cipher(Cipher.DECRYPT_MODE,password,data.copyOfRange(i,i+16),data.copyOfRange(i+16,i+28))
            .doFinal(data,i+28,data.size-i-28)
    }
    override fun onDestroy() { io.shutdown(); super.onDestroy() }
}
