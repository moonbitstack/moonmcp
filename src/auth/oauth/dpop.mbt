// RFC 9449 OAuth 2.0 DPoP proof helpers and `jti` replay guard.

///|
/// Bounded in-memory replay store for DPoP `jti` values.
struct MemoryReplayStore {
  seen : Map[String, Int64]
  capacity : Int32
}

///|
/// Create a replay store retaining at most `capacity` active `jti` entries.
pub fn MemoryReplayStore::new(capacity~ : Int32 = 1024) -> MemoryReplayStore {
  { seen: Map([]), capacity: if capacity < 1 { 1 } else { capacity }, }
}

///|
/// Number of currently tracked `jti` values.
pub fn MemoryReplayStore::len(self : MemoryReplayStore) -> Int32 {
  self.seen.length()
}

///|
pub impl @jwt.ReplayStore for MemoryReplayStore with fn check_and_mark(
  self,
  jti,
  expires_at,
) -> Bool {
  if self.seen.contains(jti) {
    return false
  }
  if self.seen.length() >= self.capacity {
    let mut oldest_key : String? = None
    let mut oldest_exp = 0x7fffffffffffffffL
    for k, exp in self.seen {
      if exp < oldest_exp {
        oldest_exp = exp
        oldest_key = Some(k)
      }
    }
    if oldest_key is Some(k) {
      self.seen.remove(k)
    }
  }
  self.seen[jti] = expires_at.unwrap_or(0L)
  true
}

///|
/// Sign a DPoP proof JWT for an HTTP request using `@mooncred/dpop`.
pub fn sign_dpop_proof(
  htm~ : String,
  htu~ : String,
  alg~ : @jwt.Alg,
  signer~ : &@spec.Signer,
  pub_jwk~ : @jwk.Jwk,
  iat~ : Int64,
  jti~ : String,
  access_token? : String,
  nonce? : String,
) -> String raise @dpop.Refused {
  @dpop.prove(
    htm~,
    htu~,
    alg~,
    signer~,
    pub_jwk~,
    iat~,
    jti~,
    access_token?,
    nonce?,
  )
}

///|
/// Verify an incoming DPoP proof JWT, binding method, target URI, optional
/// access token hash (`ath`), thumbprint (`cnf.jkt`), and `jti` replay store.
pub fn verify_dpop_proof(
  proof : StringView,
  htm~ : String,
  htu~ : String,
  alg~ : @jwt.Alg,
  verifier~ : &@spec.Verifier,
  now~ : Int64,
  max_age? : Int64,
  expected_jkt? : String,
  access_token? : String,
  expected_nonce? : String,
  replay? : &@jwt.ReplayStore,
) -> @dpop.DpopProof raise @dpop.Refused {
  @dpop.verify_proof(
    proof,
    htm~,
    htu~,
    alg~,
    verifier~,
    now~,
    max_age?,
    expected_jkt?,
    access_token?,
    expected_nonce?,
    replay?,
  )
}

///|
/// Parse a JWKS JSON document and select a verification key by `alg` and
/// optional `kid` (RFC 7517 key rotation).
pub fn pick_jwks_key(
  jwks_json : StringView,
  alg~ : String,
  kid? : String,
) -> @jwk.Jwk? raise @jwk.Refused {
  let set = @jwk.Set::parse(jwks_json, skip=true)
  set.pick(alg~, id?=kid)
}
