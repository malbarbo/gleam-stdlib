//// The base 16 of `gleam/bit_array`, for the WebAssembly target.

import gleam/int
import gleam/wasm/internal/bits
import gleam/wasm/internal/text

const digits = "0123456789ABCDEF"

/// `input` has whole bytes.
pub fn encode(input: BitArray) -> String {
  let assert Ok(encoded) = text.bits_to_string(encode_loop(input, 0, <<>>))
  encoded
}

/// Two bytes at a time, as each bit array has a cost.
fn encode_loop(input: BitArray, index: Int, encoded: BitArray) -> BitArray {
  case bits.byte_at(input, index), bits.byte_at(input, index + 1) {
    -1, _ -> encoded
    byte, -1 -> <<encoded:bits, encode_byte(byte):size(16)>>
    first, second -> {
      let first = int.bitwise_shift_left(encode_byte(first), 16)
      let four = int.bitwise_or(first, encode_byte(second))
      encode_loop(input, index + 2, <<encoded:bits, four:size(32)>>)
    }
  }
}

/// The characters of the two digits, in 16 bits.
fn encode_byte(byte: Int) -> Int {
  let high = text.codeunit_at(digits, int.bitwise_shift_right(byte, 4))
  let low = text.codeunit_at(digits, int.bitwise_and(byte, 15))
  int.bitwise_or(int.bitwise_shift_left(high, 8), low)
}

/// Accepts both cases of letters.
pub fn decode(encoded: String) -> Result(BitArray, Nil) {
  decode_loop(encoded, 0, text.size(encoded), <<>>)
}

/// Two bytes at a time, as each bit array has a cost.
fn decode_loop(
  encoded: String,
  index: Int,
  size: Int,
  decoded: BitArray,
) -> Result(BitArray, Nil) {
  case size - index {
    0 -> Ok(decoded)
    1 -> Error(Nil)
    2 | 3 -> {
      let byte = decode_byte(encoded, index)
      case byte < 0x100 {
        True -> decode_loop(encoded, index + 2, size, <<decoded:bits, byte>>)
        False -> Error(Nil)
      }
    }
    _ -> {
      let first = decode_byte(encoded, index)
      let second = decode_byte(encoded, index + 2)
      case first < 0x100 && second < 0x100 {
        True -> {
          let two = int.bitwise_or(int.bitwise_shift_left(first, 8), second)
          let decoded = <<decoded:bits, two:size(16)>>
          decode_loop(encoded, index + 4, size, decoded)
        }
        False -> Error(Nil)
      }
    }
  }
}

/// The byte of the two digits at `index`, or at least 256 when one of them is
/// not a digit.
pub fn decode_byte(encoded: String, index: Int) -> Int {
  let high = text.digit_value(text.codeunit_at(encoded, index))
  let low = text.digit_value(text.codeunit_at(encoded, index + 1))
  case low < 16 {
    True -> int.bitwise_or(int.bitwise_shift_left(high, 4), low)
    False -> 256
  }
}
