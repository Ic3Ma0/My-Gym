package app.fortyfivelb.forty_five_lb

import java.io.ByteArrayInputStream
import java.io.File
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL
import java.nio.file.Files
import java.util.concurrent.atomic.AtomicInteger
import kotlin.system.measureTimeMillis

// Standalone JVM regression, no Android runtime or live service.
private val payload = ByteArray(4*1024*1024+7) { ((it*37) xor (it/113)).toByte() }
private const val source = "https://github.com/Ic3Ma0/My-Gym/releases/download/v1.0.2/My-Gym-3.apk"

private class Fixture(val mode: String, val delay: Long = 0) {
    val bytes = AtomicInteger()
    val requests = AtomicInteger()
    fun open(url: URL) = object : HttpURLConnection(url) {
        val attempt = requests.incrementAndGet()
        val range by lazy { getRequestProperty("Range")?.removePrefix("bytes=")?.split("-") }
        val partial get() = range != null && mode != "single"
        val from get() = if (partial) range!![0].toInt() else 0
        val end get() = if (partial) range!![1].toInt()+1 else payload.size
        override fun getResponseCode() = when {
            mode == "expired" && attempt == 1 -> 403
            mode == "redirect" -> 302
            mode == "416" && partial -> 416
            mode == "offline" -> throw IOException()
            partial -> 206
            else -> 200
        }
        override fun getHeaderField(key: String?) = when(key) {
            "Location" -> "https://example.org/fake"
            "Content-Range" -> if (partial)
                "bytes $from-${end-1}/${if(mode=="bad") 1 else payload.size}" else null
            "Content-Length" -> if(mode=="long") null else
                (end-from+if(mode=="length") 1 else 0).toString()
            else -> null
        }
        override fun getInputStream(): ByteArrayInputStream {
            val body = payload.copyOfRange(from, end + if (mode=="long") 1 else 0)
            if (mode=="tamper") body[0]++
            return object: ByteArrayInputStream(body) {
                override fun read(b: ByteArray, off: Int, len: Int): Int {
                    if (mode=="loss" && end-from>65536 && pos>=65536) throw IOException()
                    if (mode=="drop" && attempt==1 && pos>=65536) throw IOException()
                    if (mode=="short" && pos >= 32768) return -1
                    if (delay>0) Thread.sleep(delay)
                    val n=super.read(b,off,minOf(32768,len))
                    if (n>0) bytes.addAndGet(n)
                    return n
                }
            }
        }
        override fun disconnect() {}
        override fun usingProxy() = false
        override fun connect() {}
    }
}

fun main() {
    val root = Files.createTempDirectory("gym-transfer").toFile()
    try {
        val reference = File(root,"golden").apply { writeBytes(payload) }
        val digest = sha256(reference)
        fun job(f:Fixture, dir:String=f.mode, progress:(Long,Long)->Unit={_,_->}) =
            UpdateDownload(File(root,dir),source,payload.size.toLong(),digest,progress,f::open)
        fun run(mode:String, delay:Long=0) {
            val f=Fixture(mode,delay)
            val ms=measureTimeMillis { check(sha256(job(f).fetch())==digest) }
            check(f.bytes.get()==payload.size)
            println("$mode ${f.bytes.get()} bytes ${f.requests.get()} requests ${ms}ms")
        }
        val old=Fixture("old",16)
        val legacy=File(root,"legacy")
        val oldTime=measureTimeMillis {
            old.open(java.net.URI(source).toURL()).inputStream.use { input ->
                legacy.outputStream().use { input.copyTo(it,65536) }
            }
            check(sha256(legacy)==digest)
        }
        println("old ${old.bytes.get()} bytes ${oldTime}ms")
        run("parallel",16)
        for (mode in listOf("expired","drop","single","416")) run(mode)
        for (mode in listOf("bad","length","short","long","redirect","offline","tamper")) {
            val f=Fixture(mode)
            check(runCatching { check(sha256(job(f).fetch())==digest) }.isFailure) { mode }
            if (mode=="redirect") check(f.requests.get()==1)
        }
        fun pair(primary:Fixture, backup:Fixture, label:String) {
            val events=java.util.Collections.synchronizedList(mutableListOf<String>())
            val job=UpdateDownload(File(root,primary.mode+label),source,payload.size.toLong(),digest,{_,_->},
                { url -> if(url.host=="mirror.test") backup.open(url) else primary.open(url) },
                "https://mirror.test/v1.0.2/My-Gym-3.apk","mirror.test",{ events.add(it) })
            check(sha256(job.fetch())==digest)
            check(events.first()=="probe" && events.last()==label) { events }
            check(primary.bytes.get()+backup.bytes.get()<=payload.size+2*65536)
            println("$events primary=${primary.bytes} backup=${backup.bytes}")
        }
        pair(Fixture("slow",60),Fixture("fast"),"mirror")
        pair(Fixture("offline"),Fixture("online"),"mirror")
        pair(Fixture("loss"),Fixture("slow",15),"switchMirror")
        pair(Fixture("fast"),Fixture("redirect"),"github")
        val keys=java.security.KeyPairGenerator.getInstance("RSA").apply { initialize(2048) }.generateKeyPair()
        val signed=java.security.Signature.getInstance("SHA256withRSA").run {
            initSign(keys.private)
            update(payload)
            sign()
        }
        verifyManifest(payload,signed,keys.public.encoded)
        signed[0]++
        check(runCatching { verifyManifest(payload,signed,keys.public.encoded) }.isFailure)
        check(race(listOf("api","mirror"),1000,100) {
            if (it=="api") throw IOException() else "signed"
        }==listOf("signed"))
        val full=Release("1.0.3",4,104343010,digest,source,"")
        val known=Catalog("",full,full)
        val newer=known.copy(full=full.copy(code=5))
        check(selectCatalog(listOf(known,newer),known,4)==newer)
        check(runCatching { selectCatalog(listOf(known),newer,5) }.isFailure)
        val conflict=known.copy(full=full.copy(digest="0".repeat(64)))
        check(runCatching { selectCatalog(listOf(conflict),known,4) }.isFailure)
        for (url in listOf("http://mirror.test/a","https://mirror.test:8080/a",
            "https://mirror.test.evil/a","https://user@mirror.test/a")) {
            check(runCatching { validateUrl(java.net.URI(url).toURL(),setOf("mirror.test")) }.isFailure)
        }
        val interrupted=Fixture("resume",35)
        lateinit var attempt:UpdateDownload
        attempt=job(interrupted) { done,_-> if(done>0) attempt.cancel() }
        check(runCatching { attempt.fetch() }.isFailure)
        val second=Fixture("continued")
        val resumed=job(second,"resume").fetch()
        check(sha256(resumed)==digest && second.bytes.get() in 1 until payload.size)
        val cached=Fixture("offline")
        check(sha256(job(cached,"resume").fetch())==digest && cached.requests.get()==0)
        println("resume ${second.bytes.get()} bytes, cached 0. PASS")
    } finally { root.deleteRecursively() }
}
