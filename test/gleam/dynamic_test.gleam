import gleam/dynamic
@target(webassembly)
import gleam/dynamic/decode
@target(webassembly)
import gleam/option.{None}
@target(webassembly)
import gleam/string
@target(webassembly)
import gleam/wasm/reflect

pub fn classify_true_test() {
  assert dynamic.classify(dynamic.bool(True)) == "Bool"
}

pub fn classify_false_test() {
  assert dynamic.classify(dynamic.bool(False)) == "Bool"
}

pub fn null_test() {
  assert dynamic.classify(dynamic.nil()) == "Nil"
}

pub fn classify_test() {
  assert dynamic.classify(dynamic.int(1)) == "Int"
  assert dynamic.classify(dynamic.float(1.5)) == "Float"
  assert dynamic.classify(dynamic.string("a")) == "String"
  assert dynamic.classify(dynamic.bit_array(<<1:1>>)) == "BitArray"
  assert dynamic.classify(dynamic.list([])) == "List"
  assert dynamic.classify(dynamic.list([dynamic.int(1)])) == "List"
  assert dynamic.classify(dynamic.array([dynamic.int(1)])) == "Array"
  assert dynamic.classify(dynamic.properties([])) == "Dict"
  assert dynamic.classify(
      dynamic.properties([#(dynamic.int(1), dynamic.int(2))]),
    )
    == "Dict"
}

// The values without a name of their own have other names on Erlang.
@target(webassembly)
pub fn classify_of_other_values_test() {
  let assert Ok(codepoint) = string.utf_codepoint(97)
  assert dynamic.classify(cast(codepoint)) == "Int"
  assert dynamic.classify(cast(Ok(1))) == "Result"
  assert dynamic.classify(cast(Wibble(1))) == "Object"
  assert dynamic.classify(cast(fn(x) { x + 1 })) == "Function"
}

@target(webassembly)
pub fn decode_of_a_codepoint_test() {
  let assert Ok(codepoint) = string.utf_codepoint(97)
  assert decode.run(cast(codepoint), decode.int) == Ok(97)
}

@target(webassembly)
pub fn reflect_test() {
  let one = dynamic.int(1)
  assert reflect.view(one) == reflect.Int(1)
  assert reflect.view(dynamic.nil()) == reflect.Nil
  assert reflect.view(dynamic.array([one])) == reflect.Tuple([one])
  assert reflect.view(dynamic.list([])) == reflect.Empty
  assert reflect.view(dynamic.list([one, one]))
    == reflect.Cons(first: one, rest: dynamic.list([one]))
  assert reflect.view(dynamic.properties([])) == reflect.EmptyDict
  assert reflect.view(dynamic.properties([#(one, one)]))
    == reflect.Entry(key: one, value: one, rest: dynamic.properties([]))
  assert reflect.view(cast(Wibble(1)))
    == reflect.Record(
      type_: reflect.Type("gleam/dynamic_test", "Wibble"),
      constructor: "Wibble",
      fields: [reflect.Field(label: None, value: one)],
      is_opaque: False,
    )
  assert reflect.view(cast(fn(x) { x + 1 })) == reflect.Function(1)
}

@target(webassembly)
type Wibble {
  Wibble(Int)
}

@target(webassembly)
@external(webassembly, "builtins", "_dynamic_cast")
fn cast(value: a) -> dynamic.Dynamic
