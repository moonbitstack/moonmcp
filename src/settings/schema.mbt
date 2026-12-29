// `@moonknob` schema & provenance metadata for `Settings`.

///|
/// Return the `@moonknob.KnobSchema` describing every setting field, with
/// `sensitive = true` on credentials and encryption keys so traces redact them.
pub fn Settings::schema() -> @moonknob.KnobSchema {
  @moonknob.KnobSchema::new([
    @moonknob.KnobMeta::new(
      "host",
      type_name="String",
      default_repr="127.0.0.1",
      doc="HTTP bind host.",
    ),
    @moonknob.KnobMeta::new(
      "port",
      type_name="Int32",
      default_repr="8000",
      doc="HTTP bind port.",
    ),
    @moonknob.KnobMeta::new(
      "log_level",
      type_name="String",
      default_repr="INFO",
      doc="Minimum log severity.",
    ),
    @moonknob.KnobMeta::new(
      "stateless_http",
      type_name="Bool",
      default_repr="false",
      doc="Serve Streamable HTTP without server-side session state.",
    ),
    @moonknob.KnobMeta::new(
      "mask_error_details",
      type_name="Bool",
      default_repr="false",
      doc="Redact internal error messages from client replies.",
    ),
    @moonknob.KnobMeta::new(
      "server_auth",
      type_name="String?",
      default_repr="None",
      doc="Bearer / OAuth guard identifier.",
      sensitive=true,
    ),
    @moonknob.KnobMeta::new(
      "oauth_encryption_key",
      type_name="String?",
      default_repr="None",
      doc="Symmetric key encrypting persisted OAuth tokens.",
      sensitive=true,
    ),
  ])
}
