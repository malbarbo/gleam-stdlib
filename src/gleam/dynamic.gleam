import gleam/dict

/// `Dynamic` data is data that we don't know the type of yet.
/// We likely get data like this from interop with Erlang, or from
/// IO with the outside world.
///
/// This module contains code for forming dynamic data, and the
/// `gleam/dynamic/decode` module contains code for turning dynamic data back
/// into Gleam data with known types. You will likely mostly use the other
/// module in your projects.
///
/// The exact runtime representation of dynamic values will depend on the
/// compilation target used.
///
@external(webassembly, "builtins", "Dynamic")
pub type Dynamic

/// Return a string indicating the type of the dynamic value.
///
/// This function may be useful for constructing error messages or logs. If you
/// want to turn dynamic data into well typed data then you want the
/// `gleam/dynamic/decode` module.
///
/// ```gleam
/// assert dynamic.classify(dynamic.string("Hello")) == "String"
/// ```
///
@external(erlang, "gleam_stdlib", "classify_dynamic")
@external(javascript, "../gleam_stdlib.mjs", "classify_dynamic")
pub fn classify(data: Dynamic) -> String {
  view(
    data,
    int: fn(_) { "Int" },
    float: fn(_) { "Float" },
    string: fn(_) { "String" },
    bool: fn(_) { "Bool" },
    nil: "Nil",
    bit_array: fn(_) { "BitArray" },
    utf_codepoint: fn(_) { "Int" },
    tuple: fn(_) { "Array" },
    list: fn(_) { "List" },
    dict: fn(_) { "Dict" },
    record: fn(module, name, _, _, _, _) {
      case module, name {
        "gleam", "Result" -> "Result"
        _, _ -> "Object"
      }
    },
    function: fn(_) { "Function" },
    external: fn(_, _) { "Object" },
  )
}

/// Create a dynamic value from a bool.
///
@external(erlang, "gleam_stdlib", "identity")
@external(javascript, "../gleam_stdlib.mjs", "identity")
pub fn bool(a: Bool) -> Dynamic {
  cast(a)
}

/// Create a dynamic value from a string.
///
/// On Erlang this will be a binary string rather than a character list.
///
@external(erlang, "gleam_stdlib", "identity")
@external(javascript, "../gleam_stdlib.mjs", "identity")
pub fn string(a: String) -> Dynamic {
  cast(a)
}

/// Create a dynamic value from a float.
///
@external(erlang, "gleam_stdlib", "identity")
@external(javascript, "../gleam_stdlib.mjs", "identity")
pub fn float(a: Float) -> Dynamic {
  cast(a)
}

/// Create a dynamic value from an int.
///
@external(erlang, "gleam_stdlib", "identity")
@external(javascript, "../gleam_stdlib.mjs", "identity")
pub fn int(a: Int) -> Dynamic {
  cast(a)
}

/// Create a dynamic value from a bit array.
///
@external(erlang, "gleam_stdlib", "identity")
@external(javascript, "../gleam_stdlib.mjs", "identity")
pub fn bit_array(a: BitArray) -> Dynamic {
  cast(a)
}

/// Create a dynamic value from a list.
///
@external(erlang, "gleam_stdlib", "identity")
@external(javascript, "../gleam_stdlib.mjs", "identity")
pub fn list(a: List(Dynamic)) -> Dynamic {
  cast(a)
}

/// Create a dynamic value from a list, converting it to a sequential runtime
/// format rather than the regular list format.
///
/// On Erlang this will be a tuple, on JavaScript this will be an array.
///
@external(erlang, "erlang", "list_to_tuple")
@external(javascript, "../gleam_stdlib.mjs", "list_to_array")
@external(webassembly, "builtins", "dynamic_array")
pub fn array(a: List(Dynamic)) -> Dynamic

/// Create a dynamic value made of an unordered series of keys and values, where
/// the keys are unique.
///
/// On Erlang this will be a map, on JavaScript this will be a Gleam dict
/// object.
///
pub fn properties(entries: List(#(Dynamic, Dynamic))) -> Dynamic {
  cast(dict.from_list(entries))
}

/// A dynamic value representing nothing.
///
/// On Erlang this will be the atom `nil`, on JavaScript this will be
/// `undefined`.
///
pub fn nil() -> Dynamic {
  cast(Nil)
}

@external(erlang, "gleam_stdlib", "identity")
@external(javascript, "../gleam_stdlib.mjs", "identity")
@external(webassembly, "builtins", "dynamic_cast")
fn cast(a: anything) -> Dynamic

/// Opens one level of `data` on WebAssembly, calling the function for its
/// kind. `gleam/wasm/reflect` gives the same as a type.
///
/// `tuple` takes a function that makes the list of the items, and `dict` one
/// that gives a key, its value and the dict of the other entries, or an error
/// when the dict is empty: their time depends on the size of the value.
/// `record` takes the module, the type and the constructor of the value, the labels of
/// its fields (`""` for a field without one), the fields, and whether its type
/// is opaque. `external` takes the module and the type.
///
@external(webassembly, "builtins", "dynamic_view")
@internal
pub fn view(
  _data: Dynamic,
  int _int: fn(Int) -> v,
  float _float: fn(Float) -> v,
  string _string: fn(String) -> v,
  bool _bool: fn(Bool) -> v,
  nil _nil: v,
  bit_array _bit_array: fn(BitArray) -> v,
  utf_codepoint _utf_codepoint: fn(UtfCodepoint) -> v,
  tuple _tuple: fn(fn() -> List(Dynamic)) -> v,
  list _list: fn(List(Dynamic)) -> v,
  dict _dict: fn(fn() -> Result(#(Dynamic, Dynamic, Dynamic), Nil)) -> v,
  record _record: fn(String, String, String, List(String), List(Dynamic), Bool) ->
    v,
  function _function: fn(Int) -> v,
  external _external: fn(String, String) -> v,
) -> v {
  panic as "only for WebAssembly"
}
