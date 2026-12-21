package app.fortyfivelb.forty_five_lb

import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.net.HttpURLConnection
import java.net.URI
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference

internal class LowSpace : IOException()
private class NoRanges : IOException()
private class Slow : IOException()
private const val MIB = 1048576L
private val assetHosts = setOf("github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com")

internal fun sha256(file: File): String {
    val hash = MessageDigest.getInstance("SHA-256")
    file.inputStream().use { input ->
        val buffer = ByteArray(65536)
        while (true) {
            val n = input.read(buffer)
            if (n < 0) break
            hash.update(buffer, 0, n)
        }
    }
    return hash.digest().joinToString("") { "%02x".format(it) }
}

// One instance per attempt. Only durable offsets are reused after process death.
// The private directory is keyed by the expected digest, never by a redirect URL.
internal class UpdateDownload(
    private val root: File,
    private val source: String,
    private val size: Long,
    private val digest: String,
    private val progress: (Long, Long) -> Unit,
    private val open: (URL) -> HttpURLConnection = { it.openConnection() as HttpURLConnection },
    private val mirror: String? = null,
    private val allowedMirror: String = mirrorHost,
    private val status: (String) -> Unit = {}
) {
    private val dir = File(root, digest)
    private val data = File(dir, "payload.apk")
    private val journal = File(dir, "offsets")
    private val count = if (size >= 2 * MIB) 4 else 1
    private val offsets = LongArray(count)
    private val durable = LongArray(count)
    private val active = ConcurrentHashMap.newKeySet<HttpURLConnection>()
    private val failure = AtomicReference<Throwable>()
    private val direct = ConcurrentHashMap<String, URL>()
    private var routes = listOf(source)
    @Volatile private var preferred = source
    @Volatile private var cancelled = false
    private var sample = 0L
    private var last = 0L
    private var rate = 0L
    private var rangeIgnored = false

    fun cancel() {
        cancelled = true
        Thread { disconnect() }.start()
    }

    private fun disconnect() {
        for (connection in active) runCatching { connection.disconnect() }
    }
    private fun checkActive() {
        if (Thread.currentThread().isInterrupted || cancelled || failure.get() != null) throw IOException("stopped")
    }

    private fun start(index: Int) = size * index / count
    private fun length(index: Int) = start(index + 1) - start(index)

    private fun restore() {
        if (!journal.exists() || !data.exists()) return
        val saved = journal.readText().split(',').mapNotNull { it.toLongOrNull() }
        if (saved.size == count && saved.indices.all {
            saved[it] in 0..length(it) && (saved[it] == 0L || start(it) + saved[it] <= data.length())
        }) saved.forEachIndexed { i, value -> offsets[i] = value }
    }

    @Synchronized private fun checkpoint() {
        val tmp = File(dir, "next")
        tmp.writeText(durable.joinToString(","))
        if (!tmp.renameTo(journal)) throw IOException("checkpoint")
    }

    @Synchronized private fun commit(index: Int, partial: Boolean) {
        if (partial) durable[index] = offsets[index] else offsets.copyInto(durable)
        checkpoint()
    }

    @Synchronized private fun report(index: Int, position: Long, force: Boolean = false) {
        offsets[index] = position
        val now = System.nanoTime() / 1000000
        val done = offsets.sum()
        if (last == 0L || done < sample) {
            last = now
            sample = done
            rate = 0
        } else if (now - last >= 750) {
            rate = (done - sample) * 1000 / (now - last)
            last = now
            sample = done
        } else if (!force) return
        progress(done, rate)
    }

    private fun probe(route: String): Long {
        val bytes = minOf(size, 65536L)
        val begin = System.nanoTime()
        var first = 0L
        request(route, 0, bytes, true, true) { http ->
            require(http.responseCode == 206 &&
                http.getHeaderField("Content-Range") == "bytes 0-${bytes-1}/$size")
            require(http.contentEncoding == null || http.contentEncoding.equals("identity", true))
            http.getHeaderField("Content-Length")?.let { require(it.toLongOrNull() == bytes) }
            http.inputStream.use { input ->
                val buffer = ByteArray(8192)
                var left = bytes
                while (left > 0) {
                    checkActive()
                    val n = input.read(buffer, 0, minOf(left, buffer.size.toLong()).toInt())
                    if (n <= 0) throw IOException("probe")
                    if (first == 0L) first = System.nanoTime()
                    left -= n
                }
                require(input.read() == -1)
            }
        }
        // Estimate time to receive 1 MiB, including the initial handshake once.
        return first - begin + (System.nanoTime() - first) * MIB / bytes
    }

    private fun selectRoute() {
        val other = mirror ?: return
        status("probe")
        val candidates = listOf(source, other)
        val scores = race(candidates, 4500, 650) { it to probe(it) }.toMap()
        routes = candidates.sortedBy { scores[it] ?: Long.MAX_VALUE }
        preferred = routes.first()
        status(if (preferred == source) "github" else "mirror")
    }

    fun fetch(): File {
        require(size in 1..512*MIB && digest.matches(Regex("[a-f0-9]{64}")))
        if (!dir.isDirectory && !dir.mkdirs()) throw IOException("storage")
        restore()
        offsets.copyInto(durable)
        report(0, offsets[0], true)
        val first = offsets.indices.firstOrNull { offsets[it] < length(it) } ?: return data
        if (dir.usableSpace < size - offsets.sum() + 8*MIB) throw LowSpace()
        selectRoute()
        val pool = ThreadPoolExecutor(1, count, 0L, TimeUnit.SECONDS, LinkedBlockingQueue())
        var launched = false
        try {
            // Start the remaining stripes only once this server has proved Range support.
            transfer(first, true) { fast ->
                if (!launched) {
                    launched = true
                    if (count > 1) pool.corePoolSize = if (fast) 1 else count - 1
                    for (i in offsets.indices) if (i != first && offsets[i] < length(i)) {
                        pool.submit {
                            try { transfer(i, true) {} } catch (e: Throwable) { stop(e) }
                        }
                    }
                }
            }
        } catch (e: Throwable) {
            stop(e)
        } finally {
            pool.shutdown()
            while (!pool.isTerminated) pool.awaitTermination(1, java.util.concurrent.TimeUnit.SECONDS)
        }
        val error = failure.get()
        if (error is NoRanges && !cancelled) {
            failure.set(null)
            direct.clear()
            transfer(0, false) {}
        } else if (error != null) throw error
        checkActive()
        return data
    }

    private fun stop(e: Throwable) {
        if (failure.compareAndSet(null, e)) disconnect()
    }

    private fun transfer(index: Int, ranged: Boolean, onRange: (Boolean) -> Unit) {
        var route = preferred
        for (attempt in 0..2) {
            checkActive()
            val from = if (ranged) start(index) + offsets[index] else 0
            val end = if (ranged) start(index+1) else size
            if (from == end) return
            try {
                request(route, from, end, ranged, false) { http ->
                    val partial = http.responseCode == 206
                    if (partial) {
                        require(ranged && http.getHeaderField("Content-Range") == "bytes $from-${end-1}/$size")
                    } else {
                        require(http.getHeaderField("Content-Range") == null)
                        if (ranged && (mirror != null || from != 0L || attempt > 0)) throw NoRanges()
                        rangeIgnored = true
                    }
                    val bytes = if (partial) end-from else size
                    require(http.contentEncoding == null || http.contentEncoding.equals("identity",true))
                    http.getHeaderField("Content-Length")?.let { require(it.toLongOrNull() == bytes) }
                    if (!partial) {
                        if (dir.usableSpace + data.length() < size + 8*MIB) throw LowSpace()
                        offsets.fill(0)
                        commit(0, false)
                        report(0, 0, true)
                    }
                    copy(http, index, if (partial) from else 0L, bytes, partial, attempt, onRange)
                }
                return
            } catch (e: Exception) {
                if (e !is IOException && e !is IllegalArgumentException) throw e
                if (e is LowSpace || attempt == 2 || rangeIgnored ||
                    (mirror == null && (e is NoRanges || e is IllegalArgumentException || !ranged))) throw e
                if (dir.usableSpace < 4*MIB) throw LowSpace()
                checkActive()
                direct.remove(route)
                if (mirror != null) {
                    route = routes.first { it != route }
                    if (preferred != route) {
                        preferred = route
                        status(if (route == source) "switchGithub" else "switchMirror")
                    }
                }
                Thread.sleep(250L * (attempt+1))
            }
        }
    }

    private fun copy(http: HttpURLConnection, index: Int, from: Long, bytes: Long,
                     partial: Boolean, attempt: Int, onRange: (Boolean) -> Unit) {
        http.inputStream.use { input ->
            RandomAccessFile(data, "rw").use { output ->
                if (!partial) output.setLength(0)
                output.seek(from)
                val buffer = ByteArray(65536)
                var written = 0L
                var saved = 0L
                val begin = System.nanoTime()
                var window = begin
                var baseline = 0L
                var started = false
                try {
                    while (written < bytes) {
                        checkActive()
                        val n = input.read(buffer, 0, minOf(buffer.size.toLong(), bytes-written).toInt())
                        if (n < 0) throw IOException("short response")
                        checkActive()
                        output.write(buffer, 0, n)
                        written += n
                        val now = System.nanoTime()
                        if (partial && !started && (written >= 128*1024 || now-begin > 350000000L)) {
                            started = true
                            onRange(written * 1000000000L / maxOf(1L, now-begin) >= 4*MIB)
                        }
                        if (partial && written < bytes && attempt == 0 && now-window > 8000000000L) {
                            if (written-baseline < 256*1024) throw Slow()
                            window = now
                            baseline = written
                        }
                        if (written == bytes) require(input.read() == -1)
                        val pos = from + written
                        val slot = if (partial) index else offsets.indices.first { pos <= start(it+1) }
                        if (!partial) for (i in 0 until slot) offsets[i] = length(i)
                        report(slot, pos-start(slot), written == bytes)
                        if (written-saved >= MIB) {
                            output.fd.sync()
                            commit(index, partial)
                            saved = written
                            if (dir.usableSpace < 4*MIB) throw LowSpace()
                        }
                    }
                    if (partial && !started) onRange(false)
                } finally {
                    output.fd.sync()
                    commit(index, partial)
                }
            }
        }
    }

    private fun request(route: String, from: Long, end: Long, ranged: Boolean, probing: Boolean, read: (HttpURLConnection) -> Unit) {
        val hosts = if (route == mirror) setOf(allowedMirror) else assetHosts
        var url = direct[route] ?: URI(route).toURL()
        repeat(5) {
            validateUrl(url, hosts)
            val http = open(url)
            active.add(http)
            try {
                checkActive()
                http.instanceFollowRedirects = false
                http.connectTimeout = if (probing) 3000 else 6000
                http.readTimeout = if (probing) 3000 else 7000
                http.setRequestProperty("User-Agent", "My-Gym-Updater")
                http.setRequestProperty("Accept-Encoding", "identity")
                if (ranged) http.setRequestProperty("Range", "bytes=$from-${end-1}")
                when (http.responseCode) {
                    200,206 -> {
                        direct[route] = url
                        read(http)
                        return
                    }
                    301,302,303,307,308 -> url = url.toURI().resolve(requireNotNull(http.getHeaderField("Location"))).toURL()
                    416 -> if (ranged) throw NoRanges() else throw IOException()
                    else -> throw IOException("HTTP ${http.responseCode}")
                }
            } finally {
                active.remove(http)
                http.disconnect()
            }
        }
        throw IOException("redirects")
    }
}
