// Concurrency limiting layer backed by `@moonward.Limiter` and an LRU
// result cache backed by `@moonkart`.

///|
/// Adaptive concurrency guard wrapping server calls via `@moonward.Limiter`.
struct ConcurrencyLimit {
  limiter : @moonward.Limiter
  operations : Array[Operation]
  mut rejected : Int32
}

///|
/// Build a concurrency guard with the given `@moonward.Limiter`.
pub fn ConcurrencyLimit::new(
  limiter~ : @moonward.Limiter = @moonward.Limiter::new(),
  operations~ : Array[Operation] = [CallTool, ReadResource, GetPrompt],
) -> ConcurrencyLimit {
  { limiter, operations, rejected: 0, }
}

///|
/// Number of calls rejected due to concurrency saturation.
pub fn ConcurrencyLimit::rejected(self : ConcurrencyLimit) -> Int32 {
  self.rejected
}

///|
/// Current number of in-flight calls permitted by the limiter.
pub fn ConcurrencyLimit::flying(self : ConcurrencyLimit) -> Int32 {
  self.limiter.flying()
}

///|
/// Installable middleware layer enforcing `@moonward.Limiter`.
pub fn ConcurrencyLimit::layer(self : ConcurrencyLimit) -> Layer {
  Layer::new(name="concurrency", run=async fn(
    call,
    next,
  ) -> Json raise @exceptions.McpError {
    guard self.operations.contains(call.operation) else {
      return next.then(call)
    }
    let now = @bench.monotonic_clock_start()
    ignore(now)
    match self.limiter.acquire(0L) {
      None => {
        self.rejected += 1
        raise @exceptions.Mcp({
          code: refused_code,
          message: "Concurrency limit exceeded",
          data: None,
        })
      }
      Some(lease) => {
        errdefer lease.fail(0L)
        let out = next.then(call)
        lease.pass(0L)
        out
      }
    }
  })
}

///|
/// LRU cache backed directly by `@moonkart.lru_cache` with optional TTL.
struct KartCache {
  inner : @moonkart.Cache[String, Json]
  operations : Array[Operation]
  shared : Bool
}

///|
/// Build a `@moonkart`-backed cache layer.
pub fn KartCache::new(
  cap~ : Int64 = 1000L,
  ttl_ns? : Int64,
  operations~ : Array[Operation] = [
    ListTools,
    ListResources,
    ListTemplates,
    ListPrompts,
    CallTool,
    ReadResource,
    GetPrompt,
  ],
  shared~ : Bool = false,
) -> KartCache {
  let expiry = ttl_ns.map(fn(ns) { @moonkart.ttl(ns) })
  let inner = @moonkart.lru_cache(cap~, expiry?)
  { inner, operations, shared, }
}

///|
/// Number of entries held in the `@moonkart` cache.
pub fn KartCache::size(self : KartCache) -> Int64 {
  self.inner.size()
}

///|
/// Cache statistics reported by `@moonkart`.
pub fn KartCache::stats(self : KartCache) -> @moonkart.CacheStats {
  self.inner.stats()
}

///|
/// Installable middleware layer backed by `@moonkart`.
pub fn KartCache::layer(self : KartCache) -> Layer {
  Layer::new(name="kart-cache", run=async fn(
    call,
    next,
  ) -> Json raise @exceptions.McpError {
    guard self.operations.contains(call.operation) else {
      return next.then(call)
    }
    let key = if self.shared {
      call.fingerprint()
    } else {
      @moonjson.dumps(
        Json([Json::string(call.subject()), Json::string(call.fingerprint())]),
      )
    }
    match self.inner.get(key) {
      Some(value) => value
      None => {
        let value = next.then(call)
        if worth_keeping(value) {
          self.inner.set(key, value)
        }
        value
      }
    }
  })
}
