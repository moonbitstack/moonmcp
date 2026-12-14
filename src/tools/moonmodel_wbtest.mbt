///|
test "tool_schema_of_model projects moonmodel fields and constraints into JSON Schema" {
  let model = @moonmodel.Model::new(
    "SearchArgs",
    [
      @moonmodel.Field::new(
        "query",
        @moonmodel.Type::Text,
        doc="Search text",
        check=@moonmodel.Check::new(shortest=1, longest=120),
      ),
      @moonmodel.Field::new(
        "limit",
        @moonmodel.Type::Int,
        required=false,
        default=Json::number(10.0),
        check=@moonmodel.Check::new(least=1.0, most=50.0),
      ),
    ],
    doc="Search parameters",
  )
  let schema = tool_schema_of_model(model)
  match schema {
    Object(m) => {
      assert_eq(m.get("type"), Some(Json::string("object")))
      assert_eq(m.get("required"), Some(Json::array([Json::string("query")])))
      assert_true(m.get("properties") is Some(Object(_)))
    }
    _ => fail("expected object schema")
  }
}
