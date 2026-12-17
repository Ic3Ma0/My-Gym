@file:Suppress("DEPRECATION")
package app.fortyfivelb.forty_five_lb

import android.app.Activity
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.util.zip.ZipFile

private const val latest = "https://api.github.com/repos/Ic3Ma0/My-Gym/releases/latest"
private const val releases = "https://github.com/Ic3Ma0/My-Gym/releases/download/"
private val hosts = setOf("api.github.com", "github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com")

private data class Release(val version: String, val code: Long, val size: Long,
                           val digest: String, val url: String, val notes: String, val abi: String? = null)

private val PackageInfo.code get() = if (Build.VERSION.SDK_INT >= 28) longVersionCode else versionCode.toLong()
private val PackageInfo.signers get() = if (Build.VERSION.SDK_INT >= 28)
    signingInfo?.apkContentsSigners else signatures

internal class AppUpdate(private val activity: Activity, engine: FlutterEngine) {
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "45lb/update")
    private val pm = activity.packageManager
    private val flags = if (Build.VERSION.SDK_INT >= 28) PackageManager.GET_SIGNING_CERTIFICATES else PackageManager.GET_SIGNATURES
    private val current by lazy { pm.getPackageInfo(activity.packageName, flags) }
    private val prefs = activity.getSharedPreferences("updates", 0)
    private val directory = File(activity.cacheDir, "verified-updates")
    private var release: Release? = null
    private val partials = File(activity.cacheDir, "update-parts")
    private var universal: Release? = null
    @Volatile private var job: UpdateDownload? = null
    private var busy = false
    @Volatile private var cancelled = false
    @Volatile private var connection: HttpURLConnection? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "version" -> result.success(current.versionName)
                "cancel" -> {
                    cancelled = true
                    job?.cancel()
                    val active = connection
                    Thread { active?.disconnect() }.start()
                    result.success(null)
                }
                "check", "download", "install", "universal" -> {
                    if (busy) {
                        result.error("busy", null, null)
                        return@setMethodCallHandler
                    }
                    busy = true
                    cancelled = false
                    Thread {
                        val outcome = runCatching {
                            synchronized(AppUpdate::class.java) {
                                when (call.method) {
                                    "check" -> checkLatest(call.arguments == true)
                                    "download" -> download(requireNotNull(release))
                                    "universal" -> describe(requireNotNull(universal))
                                    else -> verify(requireNotNull(release))
                                }
                            }
                        }
                        activity.runOnUiThread {
                            busy = false
                            if (cancelled) result.error("cancel", null, null)
                            else runCatching {
                                val value = outcome.getOrThrow()
                                result.success(if (value is File) install(value) else value)
                            }.onFailure {
                                val reason = when (it) {
                                    is LowSpace -> "space"
                                    is java.io.IOException -> "network"
                                    is IllegalArgumentException -> "invalid"
                                    else -> "failed"
                                }
                                result.error(reason, null, null)
                            }
                        }
                    }.start()
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun <T> request(address: String, read: (HttpURLConnection) -> T): T {
        var url = URL(address)
        repeat(5) {
            require(url.protocol == "https" && url.host in hosts && url.port in listOf(-1,443) && url.userInfo == null)
            val http = url.openConnection() as HttpURLConnection
            connection = http
            try {
                check(!cancelled)
                http.instanceFollowRedirects = false
                http.connectTimeout = 12000
                http.readTimeout = 20000
                http.setRequestProperty("User-Agent", "My-Gym-Updater")
                when (http.responseCode) {
                    200 -> return read(http)
                    301,302,303,307,308 -> url = URL(url, http.getHeaderField("Location"))
                    404 -> if (address == latest) return read(http) else throw java.io.IOException()
                    else -> throw java.io.IOException()
                }
            } finally {
                connection = null
                http.disconnect()
            }
        }
        error("redirects")
    }

    private fun checkLatest(auto: Boolean): Map<String,Any>? {
        val now = System.currentTimeMillis()
        directory.listFiles()?.filter { now - it.lastModified() > 7 * 86400000L }?.forEach { it.delete() }
        partials.listFiles()?.filter { now - it.lastModified() > 7 * 86400000L }?.forEach { it.deleteRecursively() }
        val cached = prefs.getString("latest", null)
        val raw = if (auto && now - prefs.getLong("time", 0) in 0L until 86400000L) {
            cached ?: return null
        } else {
            prefs.edit().putLong("time", now).apply()
            request(latest) { http ->
                if (http.responseCode == 404) "" else http.inputStream.bufferedReader().use { reader ->
                    buildString {
                        val buffer = CharArray(4096)
                        while (true) {
                            val n = reader.read(buffer)
                            if (n < 0) break
                            require(length + n <= 512000)
                            append(buffer, 0, n)
                        }
                    }
                }
            }
        }
        val next = if (raw.isEmpty()) null else parse(JSONObject(raw))
        prefs.edit().putString("latest", raw).apply()
        if (next == null) universal = null
        return describe(next)
    }

    private fun describe(next: Release?): Map<String,Any>? {
        release = next
        return next?.let {
            mapOf("version" to it.version, "notes" to it.notes, "size" to it.size,
                "optimized" to (it.abi != null), "cached" to (file(it).length() == it.size),
                "resume" to File(File(partials, it.digest), "offsets").isFile)
        }
    }

    private fun parse(json: JSONObject): Release? {
        require(!json.getBoolean("draft") && !json.getBoolean("prerelease"))
        val tag = json.getString("tag_name")
        require(tag.matches(Regex("""v[0-9]+\.[0-9]+\.[0-9]+""")))
        val assets = json.getJSONArray("assets")
        val asset = (0 until assets.length()).map { assets.getJSONObject(it) }
            .single { it.getString("name").endsWith(".apk") }
        val name = asset.getString("name")
        require(name.matches(Regex("""My-Gym-[1-9][0-9]*\.apk""")))
        val code = name.removePrefix("My-Gym-").removeSuffix(".apk").toLong()
        if (code <= current.code) return null
        fun candidate(item: JSONObject, abi: String?): Release {
            val size = item.getLong("size")
            val digest = item.getString("digest")
            val url = releases + tag + "/" + item.getString("name")
            require(item.getString("browser_download_url") == url && size in 1L..536870912L)
            require(digest.matches(Regex("sha256:[a-f0-9]{64}")))
            return Release(tag.drop(1), code, size, digest.drop(7), url, json.optString("body").take(3000), abi)
        }
        val full = candidate(asset, null)
        universal = full
        val abi = Build.SUPPORTED_ABIS.firstOrNull() ?: return full
        if (abi !in setOf("arm64-v8a", "armeabi-v7a", "x86_64")) return full
        val split = (0 until assets.length()).map { assets.getJSONObject(it) }
            .singleOrNull { it.optString("name") == "My-Gym-$code-$abi.bin" } ?: return full
        return runCatching { candidate(split, abi) }.getOrNull()?.takeIf {
            it.size < full.size && it.digest != full.digest
        } ?: full
    }

    private fun file(r: Release) = File(directory, r.digest + ".apk")

    private fun download(r: Release): Boolean {
        directory.mkdirs()
        val target = file(r)
        val worker = UpdateDownload(partials, r.url, r.size, r.digest, { done, rate ->
            activity.runOnUiThread {
                if (!cancelled) channel.invokeMethod("progress", mapOf("bytes" to done, "speed" to rate))
            }
        })
        job = worker
        try {
            check(!cancelled)
            val part = if (target.isFile) target else worker.fetch()
            check(!cancelled)
            activity.runOnUiThread { channel.invokeMethod("verifying", null) }
            verify(r, part)
            check(!cancelled)
            if (part != target) {
                check(part.renameTo(target))
                File(partials, r.digest).deleteRecursively()
            }
            return true
        } catch (e: IllegalArgumentException) {
            target.delete()
            File(partials, r.digest).deleteRecursively()
            throw e
        } finally {
            job = null
        }
    }

    private fun verify(r: Release, apk: File = file(r)): File {
        require(apk.length() == r.size && r.code > current.code)
        require(sha256(apk) == r.digest)
        val info = requireNotNull(pm.getPackageArchiveInfo(apk.path, flags))
        if (r.abi != null) ZipFile(apk).use {
            require(it.getEntry("lib/${r.abi}/libflutter.so") != null &&
                it.getEntry("lib/${r.abi}/libapp.so") != null)
        }
        require(info.packageName == current.packageName && info.code == r.code && info.versionName == r.version)
        val signer = requireNotNull(current.signers?.singleOrNull())
        require(info.signers?.singleOrNull() == signer)
        return apk
    }

    private fun install(apk: File): Boolean {
        check(!activity.isFinishing && !activity.isDestroyed && activity.hasWindowFocus())
        if (Build.VERSION.SDK_INT >= 26 && !pm.canRequestPackageInstalls()) {
            activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:" + activity.packageName)))
            return false
        }
        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".cards", apk)
        activity.startActivity(Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION))
        return true
    }
}
