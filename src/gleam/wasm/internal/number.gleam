//// The functions of `gleam/int` that read and write an `Int` in a base from 2
//// to 36, for the WebAssembly target.

import gleam/wasm/internal/text

/// The most digits, in any base up to 36, of a number that always fits in 64
/// bits.
const short_size = 12

/// The bits of the largest `Int` of any size.
const max_bits = 4_194_240

/// Fewer digits than the ones of any number of more than `max_bits`, in any base
/// up to 36.
const safe_size = 800_000

/// Digits after an optional `+` or `-`. An error when the number does not fit
/// in an `Int`.
pub fn parse(string: String, base: Int) -> Result(Int, Nil) {
  let size = text.size(string)
  case text.codeunit_at(string, 0) {
    0x2D if size > 1 -> parse_from(string, 1, size, base, True)
    0x2B if size > 1 -> parse_from(string, 1, size, base, False)
    _ if size > 0 -> parse_from(string, 0, size, base, False)
    _ -> Error(Nil)
  }
}

/// The number of the digits from `index` on.
fn parse_from(
  string: String,
  index: Int,
  size: Int,
  base: Int,
  negative: Bool,
) -> Result(Int, Nil) {
  // A shift by more than the width of `Int` gives 0.
  let is_short = size - index <= short_size && shift_left(1, 62) != 0
  case is_short || has_any_size() {
    True -> {
      let opposite = case is_short {
        True -> parse_short(string, index, size, base, 0)
        False if size - index <= safe_size -> {
          let group = group(base, base, 1)
          parse_groups(string, index, size, base, group, NoLimit, 0)
        }
        False -> parse_long(string, skip_zeros(string, index, size), size, base)
      }
      case opposite {
        Ok(number) if !negative -> Ok(-number)
        _ -> opposite
      }
    }
    False -> {
      let limit = min_int() / base
      case parse_negative(string, index, size, base, limit, 0) {
        Ok(number) if !negative ->
          case number == min_int() {
            True -> Error(Nil)
            False -> Ok(-number)
          }
        opposite -> opposite
      }
    }
  }
}

/// The opposite of the number of the digits, which has 63 bits at most.
fn parse_short(
  string: String,
  index: Int,
  size: Int,
  base: Int,
  number: Int,
) -> Result(Int, Nil) {
  case index < size {
    False -> Ok(number)
    True -> {
      let digit = text.digit_value(text.codeunit_at(string, index))
      case digit < base {
        True ->
          parse_short(string, index + 1, size, base, number * base - digit)
        False -> Error(Nil)
      }
    }
  }
}

/// The digits that are read or written at once with an `Int` of any size, so
/// that most of the operations are of 64 bits: `count` of them, and `power` is
/// the base to the `count`.
type Group {
  Group(count: Int, power: Int)
}

/// The largest group whose power fits in 63 bits.
fn group(base: Int, power: Int, count: Int) -> Group {
  case power <= { shift_left(1, 62) - 1 } / base {
    True -> group(base, power * base, count + 1)
    False -> Group(count:, power:)
  }
}

/// The largest number that can be multiplied by the power of a group, and the
/// most that can be added to the product of that one.
type Limit {
  NoLimit
  Limit(number: Int, digits: Int)
}

/// `parse_groups` of digits that may have more than `max_bits`, the first of
/// which is not 0.
fn parse_long(
  string: String,
  index: Int,
  size: Int,
  base: Int,
) -> Result(Int, Nil) {
  case { size - index - 1 } * digit_bits(base) >= max_bits {
    // Without the time that so many digits take.
    True -> Error(Nil)
    False -> {
      let group = group(base, base, 1)
      let half = shift_left(1, max_bits - 1)
      let max = half - 1 + half
      let limit = Limit(max / group.power, max % group.power)
      parse_groups(string, index, size, base, group, limit, 0)
    }
  }
}

fn skip_zeros(string: String, index: Int, size: Int) -> Int {
  case index < size && text.codeunit_at(string, index) == 0x30 {
    True -> skip_zeros(string, index + 1, size)
    False -> index
  }
}

/// The logarithm of `base` in base 2, without its fraction.
fn digit_bits(base: Int) -> Int {
  case base < 2 {
    True -> 0
    False -> 1 + digit_bits(base / 2)
  }
}

/// `parse_short` of any number of digits. The first group is the one that
/// may have fewer digits.
fn parse_groups(
  string: String,
  index: Int,
  size: Int,
  base: Int,
  group: Group,
  limit: Limit,
  number: Int,
) -> Result(Int, Nil) {
  case index < size {
    False -> Ok(number)
    True -> {
      let end = size - { size - index - 1 } / group.count * group.count
      case parse_short(string, index, end, base, 0) {
        Ok(digits) ->
          case fits(number, digits, limit) {
            True -> {
              let number = number * group.power + digits
              parse_groups(string, end, size, base, group, limit, number)
            }
            False -> Error(Nil)
          }
        Error(Nil) -> Error(Nil)
      }
    }
  }
}

/// Whether `digits` can go after `number`. The two are not positive.
fn fits(number: Int, digits: Int, limit: Limit) -> Bool {
  case limit {
    NoLimit -> True
    Limit(number: least, digits: rest) ->
      number > -least || { number == -least && digits >= -rest }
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
      let digit = text.digit_value(text.codeunit_at(string, index))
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

/// The smallest `Int`, of 32 or 64 bits. A shift by the width of `Int` gives 0.
fn min_int() -> Int {
  case shift_left(1, 63) {
    0 -> shift_left(1, 31)
    min -> min
  }
}

/// Whether an `Int` has no limit of 32 or 64 bits.
fn has_any_size() -> Bool {
  shift_left(1, 63) > 0
}

pub fn to_base_string(number: Int, base: Int) -> String {
  case number < 0 {
    True -> text.from_codepoints([codepoint(0x2D), ..all_digits(number, base)])
    False -> text.from_codepoints(all_digits(-number, base))
  }
}

/// The digits of the opposite of `number`, which is not positive.
fn all_digits(number: Int, base: Int) -> List(UtfCodepoint) {
  // The shift is 0 with an `Int` of 32 bits.
  case number < -shift_left(1, 62) && has_any_size() {
    True -> groups(number, base, group(base, base, 1), [])
    False -> digits(number, base, [])
  }
}

/// `digits` for a number of any size.
fn groups(
  number: Int,
  base: Int,
  group: Group,
  digits_after: List(UtfCodepoint),
) -> List(UtfCodepoint) {
  case number > -group.power {
    True -> digits(number, base, digits_after)
    False -> {
      let rest = number / group.power
      let last = number - rest * group.power
      let digits_after = group_digits(last, base, group.count, digits_after)
      groups(rest, base, group, digits_after)
    }
  }
}

/// `digits` with zeros before them, so that there are `count` ones.
fn group_digits(
  number: Int,
  base: Int,
  count: Int,
  digits_after: List(UtfCodepoint),
) -> List(UtfCodepoint) {
  case count {
    0 -> digits_after
    _ -> {
      let rest = number / base
      let digits_after = [digit(rest * base - number), ..digits_after]
      group_digits(rest, base, count - 1, digits_after)
    }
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
  let digits_after = [digit(rest * base - number), ..digits_after]
  case rest {
    0 -> digits_after
    _ -> digits(rest, base, digits_after)
  }
}

fn digit(value: Int) -> UtfCodepoint {
  case value < 10 {
    True -> codepoint(value + 0x30)
    False -> codepoint(value + 0x37)
  }
}

fn codepoint(number: Int) -> UtfCodepoint {
  text.unsafe_int_to_codepoint(number)
}

@external(webassembly, "builtins", "int_bitwise_shift_left")
fn shift_left(_number: Int, _amount: Int) -> Int {
  panic as "only for WebAssembly"
}
