//// The functions of `gleam/int` that read and write an `Int` in a base from 2
//// to 36, for the WebAssembly target.

import gleam/wasm/internal/text

/// Digits after an optional `+` or `-`. An error when the number does not fit
/// in an `Int`.
pub fn parse(string: String, base: Int) -> Result(Int, Nil) {
  let size = text.size(string)
  let limit = min_int() / base
  case text.codeunit_at(string, 0) {
    0x2D if size > 1 -> parse_negative(string, 1, size, base, limit, 0)
    0x2B if size > 1 -> negate(parse_negative(string, 1, size, base, limit, 0))
    _ if size > 0 -> negate(parse_negative(string, 0, size, base, limit, 0))
    _ -> Error(Nil)
  }
}

/// The opposite of the number is read, as there is one more negative number
/// than positive ones. `limit` is the smallest number that can be multiplied
/// by `base`.
fn parse_negative(
  string: String,
  index: Int,
  size: Int,
  base: Int,
  limit: Int,
  number: Int,
) -> Result(Int, Nil) {
  case index < size {
    False -> Ok(number)
    True -> {
      let digit = digit_value(text.codeunit_at(string, index))
      case digit < base && number >= limit {
        False -> Error(Nil)
        True -> {
          let number = number * base
          case number > limit || number - min_int() >= digit {
            True -> {
              let number = number - digit
              parse_negative(string, index + 1, size, base, limit, number)
            }
            False -> Error(Nil)
          }
        }
      }
    }
  }
}

fn negate(number: Result(Int, Nil)) -> Result(Int, Nil) {
  case number {
    Ok(number) ->
      case number == min_int() {
        True -> Error(Nil)
        False -> Ok(-number)
      }
    Error(Nil) -> Error(Nil)
  }
}

/// The smallest `Int`, which has 32 or 64 bits. A shift by the width of `Int`
/// gives 0.
fn min_int() -> Int {
  case shift_left(1, 63) {
    0 -> shift_left(1, 31)
    min -> min
  }
}

/// The value of a digit in base 36, or 36 when `codeunit` is not one.
fn digit_value(codeunit: Int) -> Int {
  case codeunit {
    _ if codeunit >= 0x30 && codeunit <= 0x39 -> codeunit - 0x30
    _ if codeunit >= 0x41 && codeunit <= 0x5A -> codeunit - 0x37
    _ if codeunit >= 0x61 && codeunit <= 0x7A -> codeunit - 0x57
    _ -> 36
  }
}

pub fn to_base_string(number: Int, base: Int) -> String {
  case number < 0 {
    True -> text.from_codepoints([codepoint(0x2D), ..digits(number, base, [])])
    False -> text.from_codepoints(digits(-number, base, []))
  }
}

/// The digits of the opposite of `number`, which is not positive, followed by
/// `digits`.
fn digits(
  number: Int,
  base: Int,
  digits_after: List(UtfCodepoint),
) -> List(UtfCodepoint) {
  let rest = number / base
  let digit = rest * base - number
  let digit = case digit < 10 {
    True -> codepoint(digit + 0x30)
    False -> codepoint(digit + 0x37)
  }
  case rest {
    0 -> [digit, ..digits_after]
    _ -> digits(rest, base, [digit, ..digits_after])
  }
}

fn codepoint(number: Int) -> UtfCodepoint {
  text.unsafe_int_to_codepoint(number)
}

@external(webassembly, "builtins", "_int_bitwise_shift_left")
fn shift_left(_number: Int, _amount: Int) -> Int {
  panic as "only for WebAssembly"
}
