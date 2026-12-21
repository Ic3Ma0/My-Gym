package app.fortyfivelb.forty_five_lb

import java.net.URL
import java.security.KeyFactory
import java.security.Signature
import java.security.spec.X509EncodedKeySpec
import java.util.concurrent.ExecutorCompletionService
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

// Enable together only after the project's HTTPS origin and offline key are verified.
internal const val mirrorHost = ""
internal const val manifestKey = ""
internal const val releases = "https://github.com/Ic3Ma0/My-Gym/releases/download/"
internal const val latest = "https://api.github.com/repos/Ic3Ma0/My-Gym/releases/latest"
internal val mirrorRoot get() = if (mirrorHost.isEmpty() || manifestKey.isEmpty()) null
    else "https://$mirrorHost/my-gym/"

internal fun verifyManifest(payload: ByteArray, signature: ByteArray, key: ByteArray) {
    val publicKey = KeyFactory.getInstance("RSA").generatePublic(X509EncodedKeySpec(key))
    require(Signature.getInstance("SHA256withRSA").run {
        initVerify(publicKey)
        update(payload)
        verify(signature)
    })
}

internal fun validateUrl(url: URL, hosts: Set<String>) {
    require(url.protocol == "https" && url.host.isNotEmpty() && url.host in hosts &&
        url.port in listOf(-1,443) && url.userInfo == null && url.ref == null &&
        '\\' !in url.toExternalForm())
}

// Bound the wait for a second result. A dead route cannot hold up the good one.
internal fun <T : Any> race(routes: List<String>, timeoutMs: Long, graceMs: Long,
                            read: (String) -> T): List<T> {
    val pool = Executors.newFixedThreadPool(routes.size)
    val queue = ExecutorCompletionService<Result<T>>(pool)
    val values = mutableListOf<T>()
    var invalid = false
    var deadline = System.nanoTime() + timeoutMs * 1000000
    try {
        routes.forEach { route -> queue.submit { runCatching { read(route) } } }
        for (i in routes.indices) {
            val result = queue.poll(deadline - System.nanoTime(), TimeUnit.NANOSECONDS)?.get() ?: break
            result.onSuccess {
                if (values.isEmpty()) deadline = minOf(deadline, System.nanoTime() + graceMs * 1000000)
                values.add(it)
            }.onFailure { if (it is IllegalArgumentException) invalid = true }
        }
    } finally {
        pool.shutdownNow()
    }
    require(values.isNotEmpty() || !invalid)
    return values
}

internal data class Catalog(val raw: String, val full: Release, val selected: Release)

internal data class Release(val version: String, val code: Long, val size: Long,
                           val digest: String, val url: String, val notes: String, val abi: String? = null)

internal fun selectCatalog(results: List<Catalog>, cached: Catalog?, floor: Long): Catalog {
    val best = results.maxByOrNull { it.full.code } ?: throw java.io.IOException()
    require(best.full.code >= floor)
    for (other in results + listOfNotNull(cached)) {
        if (other.full.code == best.full.code) {
            require(other.full.digest == best.full.digest && other.full.version == best.full.version)
            if (other.selected.abi == best.selected.abi) require(other.selected.digest == best.selected.digest)
        }
    }
    return best
}
