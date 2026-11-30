package com.tungsten.fclcore.mod

import com.google.gson.reflect.TypeToken
import com.tungsten.fclauncher.utils.FCLPath
import com.tungsten.fclcore.util.Logging.LOG
import com.tungsten.fclcore.util.gson.JsonUtils
import java.io.File
import java.lang.reflect.Type
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.util.concurrent.Callable
import java.util.logging.Level

/**
 * 模组仓库（CurseForge / Modrinth）远程查询结果缓存。
 *
 * <p>本分支（iOS/纯 JVM）不依赖 Room：用「内存 Map + 单个 JSON 文件」实现同样的
 * key-value 语义。条目按需读写，落盘是整份快照（300 条上限、10 MB 上限，
 * 对本地文件来说足够，且少了数据库依赖）。</p>
 *
 * <p>json 为 NULL 的条目表示"负缓存"（远程确认未命中），同样防止反复白查。</p>
 */
object RemoteModCache {

    /** 永不过期 */
    const val TTL_PERMANENT = 0L

    /** 模组详情 */
    const val TTL_DETAIL = 24 * 60 * 60 * 1000L

    /** 版本列表：短过期，避免影响检查更新的新鲜度 */
    const val TTL_VERSIONS = 10 * 60 * 1000L

    /** 分类列表 */
    const val TTL_CATEGORIES = 7 * 24 * 60 * 60 * 1000L

    private const val MAX_ENTRIES = 300
    private const val MAX_TOTAL_BYTES = 10L * 1024 * 1024
    private const val MAX_ENTRY_BYTES = 2L * 1024 * 1024

    private class Entry() {
        @JvmField var time: Long = 0
        @JvmField var ttl: Long = 0
        @JvmField var json: String? = null

        constructor(time: Long, ttl: Long, json: String?) : this() {
            this.time = time
            this.ttl = ttl
            this.json = json
        }
    }

    private val lock = Any()
    private var entries: MutableMap<String, Entry>? = null

    private fun file(): File = File(FCLPath.CACHE_DIR, "mod_repository_cache.json")

    private fun map(): MutableMap<String, Entry> {
        entries?.let { return it }
        synchronized(lock) {
            entries?.let { return it }
            val loaded = LinkedHashMap<String, Entry>()
            try {
                val f = file()
                if (f.isFile && f.length() > 0) {
                    val type: Type = object : TypeToken<Map<String, Entry>>() {}.type
                    val m: Map<String, Entry>? = JsonUtils.GSON.fromJson(f.readText(), type)
                    m?.let { loaded.putAll(it) }
                }
            } catch (e: Exception) {
                LOG.log(Level.WARNING, "Failed to load mod cache", e)
            }
            entries = loaded
            return loaded
        }
    }

    private fun persist(m: Map<String, Entry>) {
        try {
            val f = file()
            f.parentFile?.mkdirs()
            val tmp = File(f.parentFile, f.name + ".tmp")
            tmp.writeText(JsonUtils.GSON.toJson(m))
            Files.move(tmp.toPath(), f.toPath(), StandardCopyOption.REPLACE_EXISTING)
        } catch (e: Exception) {
            LOG.log(Level.WARNING, "Failed to persist mod cache", e)
        }
    }

    /**
     * 优先返回未过期的缓存结果，否则执行 fetcher（网络请求）并缓存其结果。
     * fetcher 返回 null 写负缓存；fetcher 抛异常（网络失败）不写任何缓存，直接向上传播。
     */
    @JvmStatic
    fun <T> getOrFetch(key: String, ttlMillis: Long, type: Type, fetcher: Callable<T>): T {
        val hit = try {
            lookup(key, type)
        } catch (e: Exception) {
            LOG.log(Level.WARNING, "Failed to read mod cache entry: $key", e)
            null
        }
        if (hit != null) {
            LOG.info("Mod cache hit: $key")
            @Suppress("UNCHECKED_CAST")
            return hit.value as T
        }
        val result = fetcher.call()
        try {
            store(key, ttlMillis, if (result == null) null else JsonUtils.GSON.toJson(result, type))
        } catch (e: Exception) {
            LOG.log(Level.WARNING, "Failed to write mod cache entry: $key", e)
        }
        return result
    }

    /** 清空全部缓存条目（设置页"清除模组缓存"入口调用，须在后台线程） */
    @JvmStatic
    fun clear() {
        synchronized(lock) {
            entries?.clear()
            entries = null
            file().delete()
        }
    }

    private class Hit(val value: Any?)

    /** 命中且未过期时返回缓存值（value 为 null 即负缓存命中），未命中或已过期返回 null；命中刷新 time 实现 LRU */
    private fun lookup(key: String, type: Type): Hit? {
        val m = map()
        synchronized(lock) {
            val e = m[key] ?: return null
            if (e.ttl != TTL_PERMANENT && System.currentTimeMillis() - e.time >= e.ttl) return null
            e.time = System.currentTimeMillis()
            return Hit(e.json?.let { JsonUtils.GSON.fromJson<Any>(it, type) })
        }
    }

    private fun store(key: String, ttl: Long, json: String?) {
        if (json != null && json.length > MAX_ENTRY_BYTES) {
            LOG.warning("Mod cache entry too large, skipped: $key")
            return
        }
        val m = map()
        synchronized(lock) {
            m[key] = Entry(System.currentTimeMillis(), ttl, json)
            evict(m)
            persist(m)
        }
    }

    /** 清理已过期条目；条数与总字节双限制，超限按 time 淘汰最旧 */
    private fun evict(m: MutableMap<String, Entry>) {
        val now = System.currentTimeMillis()
        m.entries.removeIf { it.value.ttl != TTL_PERMANENT && now - it.value.time >= it.value.ttl }
        var totalBytes = m.values.sumOf { (it.json?.length ?: 0).toLong() }
        if (m.size <= MAX_ENTRIES && totalBytes <= MAX_TOTAL_BYTES) return
        val ordered = m.entries.sortedBy { it.value.time }
        for ((k, v) in ordered) {
            if (m.size <= MAX_ENTRIES && totalBytes <= MAX_TOTAL_BYTES) break
            totalBytes -= (v.json?.length ?: 0)
            m.remove(k)
        }
    }
}
