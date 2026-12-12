import gleam/list
import gleam/wasm/internal/text

/// `StringTree` is a type used for efficiently building text content to be
/// written to a file or a socket. Internally it is represented as a tree so to
/// append or prepend to a string tree is a constant time operation that
/// allocates a new node in the tree without copying any of the content. When
/// writing to an output stream the tree is traversed and the content is sent
/// directly rather than copying it into a single buffer beforehand.
///
/// On Erlang this type is compatible with Erlang's iodata. On JavaScript this
/// type is compatible with normal strings.
///
/// The BEAM virtual machine has an optimisation for appending strings, where it
/// will mutate the string buffer when safe to do so, so if you are looking to
/// build a string through appending many small strings then you may get better
/// performance by not using a string tree. Always benchmark your performance
/// sensitive code.
///
@external(webassembly, "builtins", "StringTree")
pub type StringTree

/// Create an empty `StringTree`. Useful as the start of a pipe chaining many
/// trees together.
///
pub fn new() -> StringTree {
  from_strings([])
}

/// Prepends a `String` onto the start of some `StringTree`.
///
/// Runs in constant time.
///
pub fn prepend(to tree: StringTree, prefix prefix: String) -> StringTree {
  append_tree(from_string(prefix), tree)
}

/// Appends a `String` onto the end of some `StringTree`.
///
/// Runs in constant time.
///
pub fn append(to tree: StringTree, suffix second: String) -> StringTree {
  append_tree(tree, from_string(second))
}

/// Prepends some `StringTree` onto the start of another.
///
/// Runs in constant time.
///
pub fn prepend_tree(
  to tree: StringTree,
  prefix prefix: StringTree,
) -> StringTree {
  append_tree(prefix, tree)
}

/// Appends some `StringTree` onto the end of another.
///
/// Runs in constant time.
///
@external(erlang, "gleam_stdlib", "iodata_append")
@external(javascript, "../gleam_stdlib.mjs", "add")
pub fn append_tree(
  to tree: StringTree,
  suffix suffix: StringTree,
) -> StringTree {
  concat([tree, suffix])
}

/// Converts a list of strings into a `StringTree`.
///
/// Runs in constant time.
///
@external(erlang, "gleam_stdlib", "identity")
@external(javascript, "../gleam_stdlib.mjs", "string_tree_concat")
pub fn from_strings(strings: List(String)) -> StringTree {
  concat(list.map(strings, from_string))
}

/// Joins a list of trees into a single tree.
///
/// Runs in constant time.
///
@external(erlang, "gleam_stdlib", "identity")
@external(webassembly, "builtins", "string_tree_concat")
pub fn concat(trees: List(StringTree)) -> StringTree {
  string_tree_concat(trees)
}

@external(javascript, "../gleam_stdlib.mjs", "string_tree_concat")
fn string_tree_concat(trees: List(StringTree)) -> StringTree

/// Converts a string into a `StringTree`.
///
/// Runs in constant time.
///
@external(erlang, "gleam_stdlib", "identity")
@external(webassembly, "builtins", "string_tree_from_string")
pub fn from_string(string: String) -> StringTree {
  javascript_from_string(string)
}

@external(javascript, "../gleam_stdlib.mjs", "identity")
fn javascript_from_string(string: String) -> StringTree

/// Turns a `StringTree` into a `String`.
///
/// This function is implemented natively by the virtual machine and is highly
/// optimised.
///
@external(erlang, "unicode", "characters_to_binary")
@external(webassembly, "builtins", "string_tree_to_string")
pub fn to_string(tree: StringTree) -> String {
  javascript_to_string(tree)
}

@external(javascript, "../gleam_stdlib.mjs", "identity")
fn javascript_to_string(tree: StringTree) -> String

/// Returns the size of the `StringTree` in bytes.
///
@external(erlang, "erlang", "iolist_size")
@external(webassembly, "builtins", "string_tree_byte_size")
pub fn byte_size(tree: StringTree) -> Int {
  length(tree)
}

@external(javascript, "../gleam_stdlib.mjs", "length")
fn length(tree: StringTree) -> Int

/// Joins the given trees into a new tree separated with the given string.
///
pub fn join(trees: List(StringTree), with sep: String) -> StringTree {
  trees
  |> list.intersperse(from_string(sep))
  |> concat
}

/// Converts a `StringTree` to a new one where the contents have been
/// lowercased.
///
@external(erlang, "string", "lowercase")
@external(javascript, "../gleam_stdlib.mjs", "string_lowercase")
pub fn lowercase(tree: StringTree) -> StringTree {
  from_string(text.lowercase(to_string(tree)))
}

/// Converts a `StringTree` to a new one where the contents have been
/// uppercased.
///
@external(erlang, "string", "uppercase")
@external(javascript, "../gleam_stdlib.mjs", "string_uppercase")
pub fn uppercase(tree: StringTree) -> StringTree {
  from_string(text.uppercase(to_string(tree)))
}

/// Converts a `StringTree` to a new one with the contents reversed.
///
pub fn reverse(tree: StringTree) -> StringTree {
  do_reverse(tree)
}

@target(webassembly)
fn do_reverse(tree: StringTree) -> StringTree {
  from_string(text.reverse(to_string(tree)))
}

@target(erlang)
@external(erlang, "string", "reverse")
fn do_reverse(tree: StringTree) -> StringTree

@target(javascript)
fn do_reverse(tree: StringTree) -> StringTree {
  tree
  |> to_string
  |> do_to_graphemes
  |> list.reverse
  |> from_strings
}

@target(javascript)
@external(javascript, "../gleam_stdlib.mjs", "graphemes")
fn do_to_graphemes(string: String) -> List(String)

@target(erlang)
type Direction {
  All
}

/// Splits a `StringTree` on a given pattern into a list of trees.
///
pub fn split(tree: StringTree, on pattern: String) -> List(StringTree) {
  do_split(tree, pattern)
}

@target(webassembly)
fn do_split(tree: StringTree, on pattern: String) -> List(StringTree) {
  text.split(to_string(tree), pattern)
  |> list.map(from_string)
}

@target(erlang)
fn do_split(tree: StringTree, on pattern: String) -> List(StringTree) {
  erl_split(tree, pattern, All)
}

@target(erlang)
@external(erlang, "string", "split")
fn erl_split(a: StringTree, b: String, c: Direction) -> List(StringTree)

@target(javascript)
@external(javascript, "../gleam_stdlib.mjs", "split")
fn do_split(tree: StringTree, on pattern: String) -> List(StringTree)

/// Replaces all instances of a pattern with a given string substitute.
///
@external(erlang, "gleam_stdlib", "string_replace")
@external(javascript, "../gleam_stdlib.mjs", "string_replace")
pub fn replace(
  in tree: StringTree,
  each pattern: String,
  with substitute: String,
) -> StringTree {
  from_string(text.replace(to_string(tree), pattern, substitute))
}

/// Compares two string trees to determine if they have the same textual
/// content.
///
/// Comparing two string trees using the `==` operator may return `False` even
/// if they have the same content as they may have been built in different ways,
/// so using this function is often preferred.
///
/// ## Examples
///
/// ```gleam
/// assert string_tree.from_strings(["a", "b"]) != string_tree.from_string("ab")
/// ```
///
/// ```gleam
/// assert string_tree.is_equal(
///   string_tree.from_strings(["a", "b"]),
///   string_tree.from_string("ab"),
/// )
/// ```
///
@external(erlang, "string", "equal")
pub fn is_equal(a: StringTree, b: StringTree) -> Bool {
  a == b
}

/// Inspects a `StringTree` to determine if it is equivalent to an empty string.
///
/// ## Examples
///
/// ```gleam
/// assert !{ string_tree.from_string("ok") |> string_tree.is_empty }
/// ```
///
/// ```gleam
/// assert string_tree.from_string("") |> string_tree.is_empty
/// ```
///
/// ```gleam
/// assert string_tree.from_strings([]) |> string_tree.is_empty
/// ```
///
pub fn is_empty(tree: StringTree) -> Bool {
  do_is_empty(tree)
}

@target(webassembly)
fn do_is_empty(tree: StringTree) -> Bool {
  byte_size(tree) == 0
}

@target(erlang)
@external(erlang, "string", "is_empty")
fn do_is_empty(tree: StringTree) -> Bool

@target(javascript)
fn do_is_empty(tree: StringTree) -> Bool {
  from_string("") == tree
}
