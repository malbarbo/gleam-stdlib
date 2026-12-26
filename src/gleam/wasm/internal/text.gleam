//// The functions of `gleam/string` for the WebAssembly target, over the
//// primitives of the compiler that read a string by index.
////
//// An index counts the code units of the representation: bytes, or UTF-16
//// units with `string = "js_string"`. A part of a string is a view of it, not a
//// copy, unless it is small.

// It imports nothing, so that any module of the library can use it.

// The code points below this one are graphemes of their own, except for
// `\r\n`.
const first_combining = 0x300

/// The index after the grapheme that starts at `start`, which is `start` at the
/// end of the string.
pub fn grapheme_end(string: String, start: Int) -> Int {
  let first = codepoint_at(string, start)
  grapheme_end_loop(string, start, start + codepoint_size(first), first)
}

/// `end` is a candidate for the end, and `last` the code point before it.
fn grapheme_end_loop(string: String, start: Int, end: Int, last: Int) -> Int {
  let next = codepoint_at(string, end)
  let next_end = end + codepoint_size(next)
  case next < 0 || is_boundary(string, start, last, next, next_end) {
    True -> end
    False -> grapheme_end_loop(string, start, next_end, next)
  }
}

/// Whether the grapheme that starts at `start` ends between its code point
/// `last` and `next`, which ends at `next_end`.
fn is_boundary(
  string: String,
  start: Int,
  last: Int,
  next: Int,
  next_end: Int,
) -> Bool {
  case break_between(last, next) {
    0 -> False
    1 -> True
    _ -> length(slice(string, start, next_end - start)) > 1
  }
}

/// Whether a grapheme ends between two neighbor code points: 0 for never, 1
/// for always, and 2 when it depends on the code points before them.
fn break_between(last: Int, next: Int) -> Int {
  case last < first_combining && next < first_combining {
    True if last == 0xD && next == 0xA -> 0
    True -> 1
    False -> grapheme_break(last, next)
  }
}

/// The index of the grapheme that ends at `end`, which is 0 at the start of the
/// string.
pub fn grapheme_start(string: String, end: Int) -> Int {
  case codepoint_start(string, end) {
    -1 -> 0
    start ->
      case boundary_before(string, start, codepoint_at(string, start)) {
        boundary if boundary == start -> start
        boundary -> last_grapheme_start(string, boundary, end)
      }
  }
}

/// The closest index up to `index` where a grapheme starts whatever comes
/// before. `next` is the code point at `index`.
fn boundary_before(string: String, index: Int, next: Int) -> Int {
  case codepoint_start(string, index) {
    -1 -> index
    start -> {
      let last = codepoint_at(string, start)
      case break_between(last, next) {
        1 -> index
        _ -> boundary_before(string, start, last)
      }
    }
  }
}

/// The start of the last grapheme between `start` and `end`.
fn last_grapheme_start(string: String, start: Int, end: Int) -> Int {
  case grapheme_end(string, start) {
    next if next < end -> last_grapheme_start(string, next, end)
    _ -> start
  }
}

/// The index after `count` graphemes from `start`, or the end of the string.
pub fn skip_graphemes(string: String, start: Int, count: Int) -> Int {
  case count <= 0 {
    True -> start
    False ->
      case grapheme_end(string, start) {
        end if end == start -> end
        end -> skip_graphemes(string, end, count - 1)
      }
  }
}

/// The graphemes of `string` in reverse order.
pub fn reversed_graphemes(string: String) -> List(String) {
  reversed_graphemes_loop(string, 0, [])
}

fn reversed_graphemes_loop(
  string: String,
  start: Int,
  graphemes: List(String),
) -> List(String) {
  case grapheme_end(string, start) {
    end if end == start -> graphemes
    end -> {
      let grapheme = slice(string, start, end - start)
      reversed_graphemes_loop(string, end, [grapheme, ..graphemes])
    }
  }
}

/// The last grapheme.
pub fn last_grapheme(string: String) -> Result(String, Nil) {
  case string {
    "" -> Error(Nil)
    _ -> Ok(drop(string, grapheme_start(string, size(string))))
  }
}

/// `string` without its last `count` graphemes.
pub fn drop_end(string: String, count: Int) -> String {
  slice(string, 0, drop_end_loop(string, size(string), count))
}

fn drop_end_loop(string: String, end: Int, count: Int) -> Int {
  case count <= 0 || end == 0 {
    True -> end
    False -> drop_end_loop(string, grapheme_start(string, end), count - 1)
  }
}

pub fn trim_start(string: String) -> String {
  drop(string, trim_start_loop(string, 0))
}

fn trim_start_loop(string: String, start: Int) -> Int {
  let codepoint = codepoint_at(string, start)
  case is_whitespace(codepoint) {
    True -> trim_start_loop(string, start + codepoint_size(codepoint))
    False -> start
  }
}

pub fn trim_end(string: String) -> String {
  slice(string, 0, trim_end_loop(string, size(string)))
}

fn trim_end_loop(string: String, end: Int) -> Int {
  let start = codepoint_start(string, end)
  case is_whitespace(codepoint_at(string, start)) {
    True -> trim_end_loop(string, start)
    False -> end
  }
}

/// Pattern_White_Space of Unicode.
fn is_whitespace(codepoint: Int) -> Bool {
  case codepoint {
    0x20 | 0x9 | 0xA | 0xB | 0xC | 0xD -> True
    0x85 | 0x200E | 0x200F | 0x2028 | 0x2029 -> True
    _ -> False
  }
}

pub fn contains(string: String, pattern: String) -> Bool {
  find(string, pattern, 0) >= 0
}

/// `string` from the first `pattern`, or all of it without one.
pub fn crop(string: String, pattern: String) -> String {
  case find(string, pattern, 0) {
    -1 -> string
    start -> drop(string, start)
  }
}

pub fn split_once(
  string: String,
  pattern: String,
) -> Result(#(String, String), Nil) {
  // An empty pattern is found nowhere, as with `string.split_once` on the
  // other targets.
  case pattern {
    "" -> Error(Nil)
    _ ->
      case find(string, pattern, 0) {
        -1 -> Error(Nil)
        end -> Ok(#(slice(string, 0, end), drop(string, end + size(pattern))))
      }
  }
}

/// The parts between each `pattern`, or the graphemes for an empty one.
pub fn split(string: String, pattern: String) -> List(String) {
  case pattern {
    "" -> reversed_graphemes(string)
    _ -> split_loop(string, pattern, 0, [])
  }
  |> reverse_list
}

fn split_loop(
  string: String,
  pattern: String,
  start: Int,
  parts: List(String),
) -> List(String) {
  case find(string, pattern, start) {
    -1 -> [drop(string, start), ..parts]
    end -> {
      let part = slice(string, start, end - start)
      split_loop(string, pattern, end + size(pattern), [part, ..parts])
    }
  }
}

/// An empty pattern gives `string`.
pub fn replace(string: String, pattern: String, substitute: String) -> String {
  case pattern {
    "" -> string
    _ -> join(split(string, pattern), substitute)
  }
}

pub fn reverse(string: String) -> String {
  join(reversed_graphemes(string), "")
}

pub fn to_codepoints(string: String) -> List(UtfCodepoint) {
  to_codepoints_loop(string, size(string), [])
}

/// From the end, so the list is built in order.
fn to_codepoints_loop(
  string: String,
  end: Int,
  codepoints: List(UtfCodepoint),
) -> List(UtfCodepoint) {
  case codepoint_start(string, end) {
    -1 -> codepoints
    start -> {
      let codepoint = unsafe_int_to_codepoint(codepoint_at(string, start))
      to_codepoints_loop(string, start, [codepoint, ..codepoints])
    }
  }
}

pub fn from_codepoints(codepoints: List(UtfCodepoint)) -> String {
  let assert Ok(string) = bits_to_string(from_codepoints_loop(codepoints, <<>>))
  string
}

fn from_codepoints_loop(
  codepoints: List(UtfCodepoint),
  bits: BitArray,
) -> BitArray {
  case codepoints {
    [] -> bits
    // Each bit array has a cost, so it takes many at a time.
    [a, b, c, d, e, f, g, h, ..codepoints] ->
      from_codepoints_loop(codepoints, <<
        bits:bits,
        a:utf8_codepoint,
        b:utf8_codepoint,
        c:utf8_codepoint,
        d:utf8_codepoint,
        e:utf8_codepoint,
        f:utf8_codepoint,
        g:utf8_codepoint,
        h:utf8_codepoint,
      >>)
    [codepoint, ..codepoints] ->
      from_codepoints_loop(codepoints, <<bits:bits, codepoint:utf8_codepoint>>)
  }
}

/// The value of a digit in base 36, or 36 when `codeunit` is not one.
pub fn digit_value(codeunit: Int) -> Int {
  case codeunit {
    _ if codeunit >= 0x30 && codeunit <= 0x39 -> codeunit - 0x30
    _ if codeunit >= 0x41 && codeunit <= 0x5A -> codeunit - 0x37
    _ if codeunit >= 0x61 && codeunit <= 0x7A -> codeunit - 0x57
    _ -> 36
  }
}

pub fn reverse_list(list: List(a)) -> List(a) {
  reverse_list_loop(list, [])
}

fn reverse_list_loop(list: List(a), reversed: List(a)) -> List(a) {
  case list {
    [] -> reversed
    [first, ..rest] -> reverse_list_loop(rest, [first, ..reversed])
  }
}

/// `string` from `start` to its end.
pub fn drop(string: String, start: Int) -> String {
  slice(string, start, size(string) - start)
}

/// The number of code units.
@external(webassembly, "builtins", "string_codeunit_size")
pub fn size(_string: String) -> Int {
  panic as "only for WebAssembly"
}

/// The `size` code units from `start`.
@external(webassembly, "builtins", "string_codeunit_slice")
pub fn slice(_string: String, _start: Int, _size: Int) -> String {
  panic as "only for WebAssembly"
}

/// The code unit at `index`, or -1 out of range.
@external(webassembly, "builtins", "string_codeunit_at")
pub fn codeunit_at(_string: String, _index: Int) -> Int {
  panic as "only for WebAssembly"
}

/// The index of the first `pattern` from `start`, or -1 without one.
@external(webassembly, "builtins", "string_find")
pub fn find(_string: String, _pattern: String, _start: Int) -> Int {
  panic as "only for WebAssembly"
}

/// The code point at `index`, or -1 out of range.
@external(webassembly, "builtins", "string_codepoint_at")
pub fn codepoint_at(_string: String, _index: Int) -> Int {
  panic as "only for WebAssembly"
}

/// The index of the code point that ends at `end`, or -1 when there is none.
@external(webassembly, "builtins", "string_codepoint_start")
pub fn codepoint_start(_string: String, _end: Int) -> Int {
  panic as "only for WebAssembly"
}

/// The number of code units of a code point, 0 for -1.
@external(webassembly, "builtins", "string_codepoint_size")
pub fn codepoint_size(_codepoint: Int) -> Int {
  panic as "only for WebAssembly"
}

/// The number of graphemes.
@external(webassembly, "builtins", "string_length")
fn length(_string: String) -> Int {
  panic as "only for WebAssembly"
}

/// The answer of `break_between`, from the tables of Unicode.
@external(webassembly, "builtins", "grapheme_break")
fn grapheme_break(_last: Int, _next: Int) -> Int {
  panic as "only for WebAssembly"
}

@external(webassembly, "builtins", "string_join")
pub fn join(_strings: List(String), _separator: String) -> String {
  panic as "only for WebAssembly"
}

@external(webassembly, "builtins", "unsafe_int_to_utf_codepoint")
pub fn unsafe_int_to_codepoint(_codepoint: Int) -> UtfCodepoint {
  panic as "only for WebAssembly"
}

@external(webassembly, "builtins", "bit_array_to_string")
pub fn bits_to_string(_bits: BitArray) -> Result(String, Nil) {
  panic as "only for WebAssembly"
}

@external(webassembly, "builtins", "string_lowercase")
pub fn lowercase(_string: String) -> String {
  panic as "only for WebAssembly"
}

@external(webassembly, "builtins", "string_uppercase")
pub fn uppercase(_string: String) -> String {
  panic as "only for WebAssembly"
}
