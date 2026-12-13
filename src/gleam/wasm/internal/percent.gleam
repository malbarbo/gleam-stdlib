//// The percent encoding of `gleam/uri`, for the WebAssembly target.

import gleam/wasm/internal/text

/// Three characters for each byte, from `%00` to `%FF`.
const escapes =
  "%00%01%02%03%04%05%06%07%08%09%0A%0B%0C%0D%0E%0F%10%11%12%13%14%15%16%17%18%19%1A%1B%1C%1D%1E%1F%20%21%22%23%24%25%26%27%28%29%2A%2B%2C%2D%2E%2F%30%31%32%33%34%35%36%37%38%39%3A%3B%3C%3D%3E%3F%40%41%42%43%44%45%46%47%48%49%4A%4B%4C%4D%4E%4F%50%51%52%53%54%55%56%57%58%59%5A%5B%5C%5D%5E%5F%60%61%62%63%64%65%66%67%68%69%6A%6B%6C%6D%6E%6F%70%71%72%73%74%75%76%77%78%79%7A%7B%7C%7D%7E%7F%80%81%82%83%84%85%86%87%88%89%8A%8B%8C%8D%8E%8F%90%91%92%93%94%95%96%97%98%99%9A%9B%9C%9D%9E%9F%A0%A1%A2%A3%A4%A5%A6%A7%A8%A9%AA%AB%AC%AD%AE%AF%B0%B1%B2%B3%B4%B5%B6%B7%B8%B9%BA%BB%BC%BD%BE%BF%C0%C1%C2%C3%C4%C5%C6%C7%C8%C9%CA%CB%CC%CD%CE%CF%D0%D1%D2%D3%D4%D5%D6%D7%D8%D9%DA%DB%DC%DD%DE%DF%E0%E1%E2%E3%E4%E5%E6%E7%E8%E9%EA%EB%EC%ED%EE%EF%F0%F1%F2%F3%F4%F5%F6%F7%F8%F9%FA%FB%FC%FD%FE%FF"

/// Keeps the letters, the digits and `-._~!$'()*+`.
pub fn encode(string: String) -> String {
  encode_loop(string, 0, 0, "")
}

/// `encoded` is the result before `start`. From `start` to `index` there is
/// nothing to encode.
fn encode_loop(
  string: String,
  start: Int,
  index: Int,
  encoded: String,
) -> String {
  let codepoint = text.codepoint_at(string, index)
  case codepoint < 0 {
    True if start == 0 -> string
    True -> encoded <> text.drop(string, start)
    False -> {
      let next = index + text.codepoint_size(codepoint)
      case is_kept(codepoint) {
        True -> encode_loop(string, start, next, encoded)
        False -> {
          let encoded = case start == index {
            True -> encoded
            False -> encoded <> text.slice(string, start, index - start)
          }
          encode_loop(string, next, next, encode_codepoint(encoded, codepoint))
        }
      }
    }
  }
}

fn is_kept(codepoint: Int) -> Bool {
  case codepoint {
    _ if codepoint >= 0x61 && codepoint <= 0x7A -> True
    _ if codepoint >= 0x41 && codepoint <= 0x5A -> True
    _ if codepoint >= 0x27 && codepoint <= 0x2B -> True
    _ if codepoint >= 0x30 && codepoint <= 0x39 -> True
    0x21 | 0x24 | 0x2D | 0x2E | 0x5F | 0x7E -> True
    _ -> False
  }
}

/// `encoded` followed by the UTF-8 bytes of `codepoint`, escaped.
fn encode_codepoint(encoded: String, codepoint: Int) -> String {
  case codepoint {
    _ if codepoint < 0x80 -> encoded <> escape(codepoint)
    _ if codepoint < 0x800 ->
      encoded
      <> escape(0xC0 + codepoint / 0x40)
      <> escape(continuation(codepoint))
    _ if codepoint < 0x10000 ->
      encoded
      <> escape(0xE0 + codepoint / 0x1000)
      <> escape(continuation(codepoint / 0x40))
      <> escape(continuation(codepoint))
    _ ->
      encoded
      <> escape(0xF0 + codepoint / 0x40000)
      <> escape(continuation(codepoint / 0x1000))
      <> escape(continuation(codepoint / 0x40))
      <> escape(continuation(codepoint))
  }
}

fn continuation(bits: Int) -> Int {
  0x80 + bits % 0x40
}

fn escape(byte: Int) -> String {
  text.slice(escapes, byte * 3, 3)
}

/// An error for an escape that is not valid and for bytes that are not UTF-8.
/// A `%` with fewer than two bytes after it is kept.
pub fn decode(string: String) -> Result(String, Nil) {
  case text.find(string, "%", 0) {
    -1 -> Ok(string)
    index -> decode_loop(string, 0, index, <<>>)
  }
}

/// `bits` are the bytes of the result before `start`, and `index` is the first
/// `%` from `start`, or -1.
fn decode_loop(
  string: String,
  start: Int,
  index: Int,
  bits: BitArray,
) -> Result(String, Nil) {
  case index < 0 || is_literal(string, index) {
    True -> text.bits_to_string(<<bits:bits, text.drop(string, start):utf8>>)
    False -> {
      let text = text.slice(string, start, index - start)
      decode_escapes(string, text, index, 0, 0, bits)
    }
  }
}

/// Whether the `%` at `index` has fewer than two bytes after it.
fn is_literal(string: String, index: Int) -> Bool {
  text.codeunit_at(string, index + 2) < 0
  && text.codeunit_at(string, index + 1) < 0x80
}

/// The escapes from `index`, which come after `text`, up to three at a time:
/// `bytes` has the value of the ones read, with `size` bits.
fn decode_escapes(
  string: String,
  text: String,
  index: Int,
  bytes: Int,
  size: Int,
  bits: BitArray,
) -> Result(String, Nil) {
  case
    size < 24
    && text.codeunit_at(string, index) == 0x25
    && !is_literal(string, index)
  {
    True -> {
      let high = hex_value(text.codeunit_at(string, index + 1))
      let low = hex_value(text.codeunit_at(string, index + 2))
      case high < 16 && low < 16 {
        True -> {
          let bytes = bytes * 256 + high * 16 + low
          decode_escapes(string, text, index + 3, bytes, size + 8, bits)
        }
        False -> Error(Nil)
      }
    }
    False -> {
      let bits = <<bits:bits, text:utf8, bytes:size(size)>>
      decode_loop(string, index, text.find(string, "%", index), bits)
    }
  }
}

/// The value of a digit in base 16, or 16 when `codeunit` is not one.
fn hex_value(codeunit: Int) -> Int {
  case codeunit {
    _ if codeunit >= 0x30 && codeunit <= 0x39 -> codeunit - 0x30
    _ if codeunit >= 0x41 && codeunit <= 0x46 -> codeunit - 0x37
    _ if codeunit >= 0x61 && codeunit <= 0x66 -> codeunit - 0x57
    _ -> 16
  }
}

/// The pairs `key=value` between each `&`. A pair without `=` has an empty
/// value, and `+` is a space.
pub fn parse_query(query: String) -> Result(List(#(String, String)), Nil) {
  case query {
    "" -> Ok([])
    _ -> parse_pairs(text.split(query, "&"), [])
  }
}

fn parse_pairs(
  pairs: List(String),
  parsed: List(#(String, String)),
) -> Result(List(#(String, String)), Nil) {
  case pairs {
    [] -> Ok(text.reverse_list(parsed))
    [pair, ..pairs] -> {
      let #(key, value) = case text.split_once(pair, "=") {
        Ok(pair) -> pair
        Error(Nil) -> #(pair, "")
      }
      case decode_query(key) {
        Error(Nil) -> Error(Nil)
        Ok(key) ->
          case decode_query(value) {
            Error(Nil) -> Error(Nil)
            Ok(value) -> parse_pairs(pairs, [#(key, value), ..parsed])
          }
      }
    }
  }
}

fn decode_query(string: String) -> Result(String, Nil) {
  case text.contains(string, "+") {
    True -> decode(text.replace(string, "+", " "))
    False -> decode(string)
  }
}
