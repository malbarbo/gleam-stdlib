//// The base 64 of `gleam/bit_array`, for the WebAssembly target.

import gleam/int
import gleam/wasm/internal/bits
import gleam/wasm/internal/text

const digits = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

const url_digits =
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"

/// `input` has whole bytes.
pub fn encode(input: BitArray, padding: Bool) -> String {
  encode_with(input, padding, digits)
}

/// `encode` with `-` and `_` in place of `+` and `/`.
pub fn url_encode(input: BitArray, padding: Bool) -> String {
  encode_with(input, padding, url_digits)
}

fn encode_with(input: BitArray, padding: Bool, digits: String) -> String {
  let encoded = encode_loop(input, padding, digits, 0, <<>>)
  let assert Ok(encoded) = text.bits_to_string(encoded)
  encoded
}

fn encode_loop(
  input: BitArray,
  padding: Bool,
  digits: String,
  index: Int,
  encoded: BitArray,
) -> BitArray {
  let first = bits.byte_at(input, index)
  let second = bits.byte_at(input, index + 1)
  let third = bits.byte_at(input, index + 2)
  case first, second, third {
    -1, _, _ -> encoded
    _, -1, _ -> {
      let two = encode_two(digits, int.bitwise_shift_left(first, 4))
      case padding {
        True -> <<encoded:bits, two:size(16), "==":utf8>>
        False -> <<encoded:bits, two:size(16)>>
      }
    }
    _, _, -1 -> {
      let group = int.bitwise_shift_left(append_byte(first, second), 2)
      let two = encode_two(digits, int.bitwise_shift_right(group, 6))
      let last = text.codeunit_at(digits, int.bitwise_and(group, 63))
      case padding {
        True -> <<encoded:bits, two:size(16), last, "=":utf8>>
        False -> <<encoded:bits, two:size(16), last>>
      }
    }
    _, _, _ -> {
      let group = append_byte(append_byte(first, second), third)
      let high = encode_two(digits, int.bitwise_shift_right(group, 12))
      let low = encode_two(digits, int.bitwise_and(group, 0xFFF))
      let four = int.bitwise_or(int.bitwise_shift_left(high, 16), low)
      let encoded = <<encoded:bits, four:size(32)>>
      encode_loop(input, padding, digits, index + 3, encoded)
    }
  }
}

/// The characters of the two digits of a value of 12 bits, in 16 bits.
fn encode_two(digits: String, value: Int) -> Int {
  append_byte(
    text.codeunit_at(digits, int.bitwise_shift_right(value, 6)),
    text.codeunit_at(digits, int.bitwise_and(value, 63)),
  )
}

fn append_byte(bytes: Int, byte: Int) -> Int {
  int.bitwise_or(int.bitwise_shift_left(bytes, 8), byte)
}

/// As on Erlang, skips spaces, tabs and line breaks, and ignores the bits
/// after the last byte of a group with `=`.
pub fn decode(encoded: String) -> Result(BitArray, Nil) {
  decode_loop(encoded, False, 0, <<>>)
}

/// `decode` that also takes `-` and `_` as `+` and `/`.
pub fn url_decode(encoded: String) -> Result(BitArray, Nil) {
  decode_loop(encoded, True, 0, <<>>)
}

/// Decodes the groups with 4 digits in sequence.
fn decode_loop(
  encoded: String,
  url: Bool,
  index: Int,
  decoded: BitArray,
) -> Result(BitArray, Nil) {
  let first = digit_value(text.codeunit_at(encoded, index), url)
  let second = digit_value(text.codeunit_at(encoded, index + 1), url)
  let third = digit_value(text.codeunit_at(encoded, index + 2), url)
  let fourth = digit_value(text.codeunit_at(encoded, index + 3), url)
  case first < 64 && second < 64 && third < 64 && fourth < 64 {
    True -> {
      let group =
        first
        |> append_digit(second)
        |> append_digit(third)
        |> append_digit(fourth)
      let decoded = <<decoded:bits, group:size(24)>>
      decode_loop(encoded, url, index + 4, decoded)
    }
    False -> decode_group(encoded, url, index, decoded, 0, 0, 0)
  }
}

/// Decodes a group character by character. `group` has the `count` digits
/// read, followed by `pads` `=`.
fn decode_group(
  encoded: String,
  url: Bool,
  index: Int,
  decoded: BitArray,
  group: Int,
  count: Int,
  pads: Int,
) -> Result(BitArray, Nil) {
  let next = index + 1
  case text.codeunit_at(encoded, index) {
    -1 ->
      case count, pads {
        0, 0 -> Ok(decoded)
        // The digits have 4 or 2 bits more than the bytes.
        2, 2 -> Ok(<<decoded:bits, { group / 16 }:size(8)>>)
        3, 1 -> Ok(<<decoded:bits, { group / 4 }:size(16)>>)
        _, _ -> Error(Nil)
      }
    0x20 | 0x09 | 0x0A | 0x0D ->
      decode_group(encoded, url, next, decoded, group, count, pads)
    0x3D -> decode_group(encoded, url, next, decoded, group, count, pads + 1)
    char -> {
      let value = digit_value(char, url)
      case value < 64 && pads == 0 {
        False -> Error(Nil)
        True -> {
          let group = append_digit(group, value)
          case count {
            3 -> {
              let decoded = <<decoded:bits, group:size(24)>>
              decode_loop(encoded, url, next, decoded)
            }
            _ -> decode_group(encoded, url, next, decoded, group, count + 1, 0)
          }
        }
      }
    }
  }
}

fn append_digit(group: Int, digit: Int) -> Int {
  int.bitwise_or(int.bitwise_shift_left(group, 6), digit)
}

/// The value of a digit, or 64 when `char` is not one.
fn digit_value(char: Int, url: Bool) -> Int {
  case char {
    _ if char >= 0x61 && char <= 0x7A -> char - 71
    _ if char >= 0x41 && char <= 0x5A -> char - 65
    _ if char >= 0x30 && char <= 0x39 -> char + 4
    0x2B -> 62
    0x2F -> 63
    0x2D if url -> 62
    0x5F if url -> 63
    _ -> 64
  }
}
