import gleam/int
import gleam/list
import gleam/order
import gleam/string

pub fn absolute_value_positive_test() {
  assert int.absolute_value(123) == 123
}

pub fn absolute_value_negative_test() {
  assert int.absolute_value(-123) == 123
}

pub fn clamp_within_range_test() {
  assert int.clamp(40, min: 30, max: 50) == 40
}

pub fn clamp_below_min_test() {
  assert int.clamp(20, min: 30, max: 50) == 30
}

pub fn clamp_above_max_test() {
  assert int.clamp(60, min: 30, max: 50) == 50
}

pub fn clamp_inverted_range_above_test() {
  assert int.clamp(100, min: 50, max: 30) == 50
}

pub fn clamp_inverted_range_within_test() {
  assert int.clamp(40, min: 50, max: 30) == 40
}

pub fn to_string_positive_test() {
  assert int.to_string(123) == "123"
}

pub fn to_string_negative_test() {
  assert int.to_string(-123) == "-123"
}

pub fn to_string_positive_2_test() {
  assert int.to_string(123) == "123"
}

pub fn parse_positive_test() {
  assert int.parse("123") == Ok(123)
}

pub fn parse_negative_test() {
  assert int.parse("-123") == Ok(-123)
}

pub fn parse_leading_zero_test() {
  assert int.parse("0123") == Ok(123)
}

pub fn parse_empty_test() {
  assert int.parse("") == Error(Nil)
}

pub fn parse_invalid_test() {
  assert int.parse("what") == Error(Nil)
}

pub fn parse_float_test() {
  assert int.parse("1.23") == Error(Nil)
}

pub fn parse_sign_test() {
  assert int.parse("+123") == Ok(123)
  assert int.parse("-0") == Ok(0)
  assert int.parse("+") == Error(Nil)
  assert int.parse("-") == Error(Nil)
  assert int.parse("--1") == Error(Nil)
  assert int.parse("+-1") == Error(Nil)
}

pub fn parse_not_digits_test() {
  assert int.parse("1_000") == Error(Nil)
  assert int.parse(" 1") == Error(Nil)
  assert int.parse("1 ") == Error(Nil)
  assert int.parse("0x10") == Error(Nil)
  assert int.parse("1a") == Error(Nil)
  assert int.parse("١") == Error(Nil)
}

@target(webassembly)
pub fn parse_limits_test() {
  use min <- when_limited
  let max = int.bitwise_not(min)
  assert int.parse(int.to_string(max)) == Ok(max)
  assert int.parse(int.to_string(min)) == Ok(min)
  let #(after_max, before_min) = case max == 2_147_483_647 {
    True -> #("2147483648", "-2147483649")
    False -> #("9223372036854775808", "-9223372036854775809")
  }
  assert int.parse(after_max) == Error(Nil)
  assert int.parse(before_min) == Error(Nil)
  assert int.parse(int.to_string(max) <> "0") == Error(Nil)
  assert int.parse("-99999999999999999999999999") == Error(Nil)
}

// JavaScript does not take the sign.
@target(webassembly)
pub fn base_parse_plus_test() {
  assert int.base_parse("+101", 2) == Ok(5)
}

@target(webassembly)
pub fn base_limits_test() {
  use min <- when_limited
  let max = int.bitwise_not(min)
  use base <- list.each([2, 3, 8, 10, 16, 35, 36])
  let assert Ok(text) = int.to_base_string(max, base)
  assert int.base_parse(text, base) == Ok(max)
  assert int.base_parse(text <> "0", base) == Error(Nil)
  let assert Ok(text) = int.to_base_string(min, base)
  assert int.base_parse(text, base) == Ok(min)
  let assert "-" <> digits = text
  assert int.base_parse(digits, base) == Error(Nil)
}

@target(webassembly)
/// Runs `test` with the smallest `Int`, if there is one.
fn when_limited(test_: fn(Int) -> Nil) -> Nil {
  case int.bitwise_shift_left(1, 63) {
    0 -> test_(int.bitwise_shift_left(1, 31))
    min if min < 0 -> test_(min)
    _ -> Nil
  }
}

// The powers of the base are a 1 and zeros, and the numbers before them have
// only the last digit of the base.
pub fn base_any_size_test() {
  use <- when_any_size
  use _, base <- int.range(from: 2, to: 37, with: Nil)
  let assert Ok(last) = int.to_base_string(base - 1, base)
  use count <- list.each([1, 10, 11, 12, 13, 24, 25, 39, 62, 63, 64, 65, 200])
  let power = list.fold(list.repeat(base, count), 1, int.multiply)
  let text = "1" <> string.repeat("0", count)
  let before = string.repeat(last, count)
  assert int.to_base_string(power, base) == Ok(text)
  assert int.to_base_string(-power, base) == Ok("-" <> text)
  assert int.to_base_string(power - 1, base) == Ok(before)
  assert int.to_base_string(1 - power, base) == Ok("-" <> before)
  assert int.base_parse(text, base) == Ok(power)
  assert int.base_parse("-" <> text, base) == Ok(-power)
  assert int.base_parse("000" <> before, base) == Ok(power - 1)
  assert int.base_parse("-" <> before, base) == Ok(1 - power)
}

pub fn parse_any_size_test() {
  use <- when_any_size
  let text = "123456789012345678901234567890"
  let assert Ok(number) = int.parse(text)
  assert int.to_string(number) == text
  assert number % 1_000_000_007 == 197_434_842
  assert int.parse("+" <> text) == Ok(number)
  assert int.parse("-" <> text) == Ok(-number)
  assert int.parse(text <> "a") == Error(Nil)
  assert int.parse("a" <> text) == Error(Nil)
  assert int.parse("1234567890-12345678901234567890") == Error(Nil)
}

// The largest number has 4194240 bits.
pub fn parse_too_large_test() {
  use <- when_any_size
  let zeros = string.repeat("0", 4_194_240)
  assert int.base_parse("1" <> zeros, 2) == Error(Nil)
  assert int.base_parse("-1" <> zeros, 2) == Error(Nil)
  assert int.base_parse("1" <> string.repeat("0", 1_048_560), 16) == Error(Nil)
  assert int.parse("1" <> zeros) == Error(Nil)
  assert int.parse(zeros <> "12") == Ok(12)
  assert int.parse(zeros) == Ok(0)
}

// The count of digits alone does not tell that it is too large.
@target(webassembly)
pub fn parse_too_large_digits_test() {
  use <- when_any_size
  assert int.parse(string.repeat("9", 1_300_000)) == Error(Nil)
}

// Erlang/OTP 27 takes two signs before many digits.
@target(webassembly)
pub fn parse_two_signs_any_size_test() {
  assert int.parse("--123456789012345678901234567890") == Error(Nil)
  assert int.parse("+-123456789012345678901234567890") == Error(Nil)
}

/// Runs `test` when an `Int` has no limit: not on JavaScript, and on WebAssembly
/// only with `int = "big"`.
fn when_any_size(test_: fn() -> Nil) -> Nil {
  let power = list.fold(list.repeat(2, 100), 1, int.multiply)
  case power > 0 && power + 1 - power == 1 {
    True -> test_()
    False -> Nil
  }
}

pub fn base_parse_digits_test() {
  assert int.base_parse("Ff", 16) == Ok(255)
  assert int.base_parse("zZ", 36) == Ok(1295)
  assert int.base_parse("102", 2) == Error(Nil)
  assert int.base_parse("", 16) == Error(Nil)
  assert int.base_parse("-", 16) == Error(Nil)
  assert int.base_parse("0x1", 16) == Error(Nil)
  assert int.to_base_string(0, 2) == Ok("0")
}

// Above 2^53, where a JavaScript Number is no longer exact, so only the
// targets with exact ints and the BigInt mode of sgleam can pass it.
@target(erlang)
pub fn base_parse_above_2_53_test() {
  assert int.base_parse("20000000000001", 16) == Ok(9_007_199_254_740_993)
  assert int.base_parse("-20000000000001", 16) == Ok(-9_007_199_254_740_993)
}

@target(webassembly)
pub fn base_parse_above_2_53_test() {
  assert int.base_parse("20000000000001", 16) == Ok(9_007_199_254_740_993)
  assert int.base_parse("-20000000000001", 16) == Ok(-9_007_199_254_740_993)
}

pub fn base_parse_hex_test() {
  assert int.base_parse("100", 16) == Ok(256)
}

pub fn base_parse_hex_negative_test() {
  assert int.base_parse("-100", 16) == Ok(-256)
}

pub fn base_parse_base_1_test() {
  assert int.base_parse("100", 1) == Error(Nil)
}

pub fn base_parse_base_37_test() {
  assert int.base_parse("100", 37) == Error(Nil)
}

pub fn base_parse_invalid_hex_test() {
  assert int.base_parse("AG", 16) == Error(Nil)
}

pub fn to_base_string_hex_test() {
  assert int.to_base_string(100, 16) == Ok("64")
}

pub fn to_base_string_hex_negative_test() {
  assert int.to_base_string(-100, 16) == Ok("-64")
}

pub fn to_base_string_base_1_test() {
  assert int.to_base_string(100, 1) == Error(Nil)
}

pub fn to_base_string_base_37_test() {
  assert int.to_base_string(100, 37) == Error(Nil)
}

pub fn to_base2_positive_test() {
  assert int.to_base2(100) == "1100100"
}

pub fn to_base2_negative_test() {
  assert int.to_base2(-100) == "-1100100"
}

pub fn to_base8_positive_test() {
  assert int.to_base8(100) == "144"
}

pub fn to_base8_negative_test() {
  assert int.to_base8(-100) == "-144"
}

pub fn to_base16_positive_test() {
  assert int.to_base16(100) == "64"
}

pub fn to_base16_negative_test() {
  assert int.to_base16(-100) == "-64"
}

pub fn to_base16_large_test() {
  assert int.to_base16(43_981) == "ABCD"
}

pub fn to_base16_large_negative_test() {
  assert int.to_base16(-43_981) == "-ABCD"
}

pub fn to_base36_positive_test() {
  assert int.to_base36(100) == "2S"
}

pub fn to_base36_negative_test() {
  assert int.to_base36(-100) == "-2S"
}

pub fn to_float_one_test() {
  assert int.to_float(1) == 1.0
}

pub fn to_float_five_test() {
  assert int.to_float(5) == 5.0
}

pub fn to_float_zero_test() {
  assert int.to_float(0) == 0.0
}

pub fn to_float_negative_test() {
  assert int.to_float(-5) == -5.0
}

pub fn compare_equal_zero_test() {
  assert int.compare(0, 0) == order.Eq
}

pub fn compare_equal_one_test() {
  assert int.compare(1, 1) == order.Eq
}

pub fn compare_lt_test() {
  assert int.compare(0, 1) == order.Lt
}

pub fn compare_negative_lt_test() {
  assert int.compare(-2, -1) == order.Lt
}

pub fn compare_gt_test() {
  assert int.compare(2, 1) == order.Gt
}

pub fn compare_negative_gt_test() {
  assert int.compare(-1, -2) == order.Gt
}

pub fn min_equal_test() {
  assert int.min(0, 0) == 0
}

pub fn min_first_smaller_test() {
  assert int.min(0, 1) == 0
}

pub fn min_second_smaller_test() {
  assert int.min(1, 0) == 0
}

pub fn min_negative_smaller_test() {
  assert int.min(-1, 2) == -1
}

pub fn min_both_mixed_test() {
  assert int.min(2, -2) == -2
}

pub fn min_both_negative_test() {
  assert int.min(-1, -1) == -1
}

pub fn max_equal_test() {
  assert int.max(0, 0) == 0
}

pub fn max_second_larger_test() {
  assert int.max(0, 1) == 1
}

pub fn max_first_larger_test() {
  assert int.max(1, 0) == 1
}

pub fn max_positive_larger_test() {
  assert int.max(-1, 2) == 2
}

pub fn max_mixed_test() {
  assert int.max(2, -2) == 2
}

pub fn max_both_negative_test() {
  assert int.max(-1, -1) == -1
}

pub fn is_even_zero_test() {
  assert int.is_even(0)
}

pub fn is_even_two_test() {
  assert int.is_even(2)
}

pub fn is_even_negative_two_test() {
  assert int.is_even(-2)
}

pub fn is_even_large_test() {
  assert int.is_even(10_006)
}

pub fn is_even_one_false_test() {
  assert !int.is_even(1)
}

pub fn is_even_negative_three_false_test() {
  assert !int.is_even(-3)
}

pub fn is_even_large_odd_false_test() {
  assert !int.is_even(10_005)
}

pub fn is_odd_zero_false_test() {
  assert !int.is_odd(0)
}

pub fn is_odd_two_false_test() {
  assert !int.is_odd(2)
}

pub fn is_odd_negative_two_false_test() {
  assert !int.is_odd(-2)
}

pub fn is_odd_large_even_false_test() {
  assert !int.is_odd(10_006)
}

pub fn is_odd_one_test() {
  assert int.is_odd(1)
}

pub fn is_odd_negative_three_test() {
  assert int.is_odd(-3)
}

pub fn is_odd_large_test() {
  assert int.is_odd(10_005)
}

pub fn power_two_squared_test() {
  assert int.power(2, 2.0) == Ok(4.0)
}

pub fn power_negative_cubed_test() {
  assert int.power(-5, 3.0) == Ok(-125.0)
}

pub fn power_zero_exponent_test() {
  assert int.power(10, 0.0) == Ok(1.0)
}

pub fn power_fractional_exponent_test() {
  assert int.power(16, 0.5) == Ok(4.0)
}

pub fn power_negative_exponent_test() {
  assert int.power(2, -1.0) == Ok(0.5)
}

pub fn power_negative_base_fractional_exponent_error_test() {
  // int.power(-1, 0.5) is equivalent to int.square_root(-1) and should
  // return an error as an imaginary number would otherwise have to be
  // returned
  assert int.power(-1, 0.5) == Error(Nil)
}

pub fn power_negative_base_fractional_exponent_error_2_test() {
  // Check another case with a negative base and fractional exponent
  assert int.power(-1, 1.5) == Error(Nil)
}

pub fn power_zero_base_negative_exponent_error_test() {
  // float.power(0, -1) is equivalent to 1 / 0 and is expected
  // to be an error
  assert int.power(0, -1.0) == Error(Nil)
}

pub fn power_negative_base_negative_exponent_test() {
  // Check that a negative base and exponent is fine as long as the
  // exponent is not fractional
  assert int.power(-2, -1.0) == Ok(-0.5)
}

pub fn square_root_four_test() {
  assert int.square_root(4) == Ok(2.0)
}

pub fn square_root_sixteen_test() {
  assert int.square_root(16) == Ok(4.0)
}

pub fn square_root_zero_test() {
  assert int.square_root(0) == Ok(0.0)
}

pub fn square_root_negative_error_test() {
  assert int.square_root(-4) == Error(Nil)
}

pub fn negate_negative_test() {
  assert int.negate(-1) == 1
}

pub fn negate_positive_test() {
  assert int.negate(2) == -2
}

pub fn negate_zero_test() {
  assert int.negate(0) == 0
}

pub fn sum_empty_test() {
  assert int.sum([]) == 0
}

pub fn sum_non_empty_test() {
  assert int.sum([1, 2, 3]) == 6
}

pub fn product_empty_test() {
  assert int.product([]) == 1
}

pub fn product_single_test() {
  assert int.product([4]) == 4
}

pub fn product_multiple_test() {
  assert int.product([1, 2, 3]) == 6
}

pub fn random_test() {
  use _, _ <- int.range(from: 0, to: 101, with: Nil)

  assert int.random(0) == 0

  assert int.random(1) == 0

  assert int.random(-1) == -1

  assert list.contains([0, 1], int.random(2))

  assert list.contains([0, 1, 2], int.random(3))

  Nil
}

pub fn divide_by_self_test() {
  assert int.divide(1, 1) == Ok(1)
}

pub fn divide_by_zero_test() {
  assert int.divide(1, 0) == Error(Nil)
}

pub fn divide_zero_by_one_test() {
  assert int.divide(0, by: 1) == Ok(0)
}

pub fn divide_one_by_zero_test() {
  assert int.divide(1, by: 0) == Error(Nil)
}

pub fn divide_truncates_test() {
  assert int.divide(5, by: 2) == Ok(2)
}

pub fn divide_negative_test() {
  assert int.divide(-99, by: 2) == Ok(-49)
}

pub fn remainder_basic_test() {
  assert int.remainder(3, 2) == Ok(1)
}

pub fn remainder_by_zero_test() {
  assert int.remainder(1, 0) == Error(Nil)
}

pub fn remainder_negative_divisor_test() {
  assert int.remainder(10, -1) == Ok(0)
}

pub fn remainder_positive_test() {
  assert int.remainder(13, by: 3) == Ok(1)
}

pub fn remainder_negative_dividend_test() {
  assert int.remainder(-13, by: 3) == Ok(-1)
}

pub fn remainder_positive_by_negative_test() {
  assert int.remainder(13, by: -3) == Ok(1)
}

pub fn remainder_both_negative_test() {
  assert int.remainder(-13, by: -3) == Ok(-1)
}

pub fn modulo_basic_test() {
  assert int.modulo(3, 2) == Ok(1)
}

pub fn modulo_by_zero_test() {
  assert int.modulo(1, 0) == Error(Nil)
}

pub fn modulo_negative_divisor_test() {
  assert int.modulo(10, -1) == Ok(0)
}

pub fn modulo_positive_test() {
  assert int.modulo(13, by: 3) == Ok(1)
}

pub fn modulo_negative_dividend_test() {
  assert int.modulo(-13, by: 3) == Ok(2)
}

pub fn modulo_positive_by_negative_test() {
  assert int.modulo(13, by: -3) == Ok(-2)
}

pub fn modulo_both_negative_test() {
  assert int.modulo(-13, by: -3) == Ok(-1)
}

pub fn modulo_product_beyond_64_bits_test() {
  assert int.modulo(-4_000_000_000, by: 3_000_000_000_000)
    == Ok(2_996_000_000_000)
}

pub fn floor_divide_by_self_test() {
  assert int.floor_divide(1, 1) == Ok(1)
}

pub fn floor_divide_by_zero_test() {
  assert int.floor_divide(1, 0) == Error(Nil)
}

pub fn floor_divide_zero_by_one_test() {
  assert int.floor_divide(0, by: 1) == Ok(0)
}

pub fn floor_divide_one_by_zero_test() {
  assert int.floor_divide(1, by: 0) == Error(Nil)
}

pub fn floor_divide_truncates_test() {
  assert int.floor_divide(5, by: 2) == Ok(2)
}

pub fn floor_divide_negative_divisor_test() {
  assert int.floor_divide(6, by: -4) == Ok(-2)
}

pub fn floor_divide_negative_dividend_test() {
  assert int.floor_divide(-99, by: 2) == Ok(-50)
}

pub fn floor_divide_negative_small_test() {
  assert int.floor_divide(-1, by: 2) == Ok(-1)
}

pub fn floor_divide_product_beyond_64_bits_test() {
  assert int.floor_divide(-4_000_000_000_000, by: 3_000_000_001) == Ok(-1334)
}

pub fn add_test() {
  assert int.add(1, 2) == 3
}

pub fn add_larger_test() {
  assert int.add(3, 2) == 5
}

pub fn multiply_test() {
  assert int.multiply(2, 4) == 8
}

pub fn multiply_larger_test() {
  assert int.multiply(3, 2) == 6
}

pub fn subtract_test() {
  assert int.subtract(3, 1) == 2
}

pub fn subtract_smaller_test() {
  assert int.subtract(3, 2) == 1
}

pub fn subtract_negative_result_test() {
  assert int.subtract(2, 3) == -1
}

pub fn bitwise_and_test() {
  assert int.bitwise_and(9, 3) == 1
}

pub fn bitwise_and_32bit_test() {
  // To check compatibility with JavaScript, try a 32 bit unsigned integer
  // (signed integers are in the range -2147483648 to +2147483647, while
  //  32 bit unsigned integers are in the range 0 to +4294967295).
  assert int.bitwise_and(2_147_483_648, 2_147_483_648) == 2_147_483_648
}

pub fn bitwise_not_test() {
  assert int.bitwise_not(2) == -3
}

pub fn bitwise_not_32bit_test() {
  // To check compatibility with JavaScript, try a 32 bit unsigned integer.
  assert int.bitwise_not(2_147_483_648) == -2_147_483_649
}

pub fn bitwise_or_test() {
  assert int.bitwise_or(9, 3) == 11
}

pub fn bitwise_or_32bit_test() {
  // To check compatibility with JavaScript, try a 32 bit unsigned integer.
  assert int.bitwise_or(1, 2_147_483_648) == 2_147_483_649
}

pub fn bitwise_exclusive_or_test() {
  assert int.bitwise_exclusive_or(9, 3) == 10
}

pub fn bitwise_exclusive_or_32bit_test() {
  // To check compatibility with JavaScript, try a 32 bit unsigned integer.
  assert int.bitwise_exclusive_or(0, 2_147_483_648) == 2_147_483_648
}

pub fn bitwise_shift_left_positive_test() {
  assert int.bitwise_shift_left(1, 2) == 4
}

pub fn bitwise_shift_left_negative_shift_test() {
  assert int.bitwise_shift_left(1, -2) == 0
}

pub fn bitwise_shift_left_negative_value_test() {
  assert int.bitwise_shift_left(-1, 2) == -4
}

pub fn bitwise_shift_left_both_negative_test() {
  assert int.bitwise_shift_left(-1, -2) == -1
}

pub fn bitwise_shift_right_positive_test() {
  assert int.bitwise_shift_right(1, 2) == 0
}

pub fn bitwise_shift_right_negative_shift_test() {
  assert int.bitwise_shift_right(1, -2) == 4
}

pub fn bitwise_shift_right_negative_value_test() {
  assert int.bitwise_shift_right(-1, 2) == -1
}

pub fn bitwise_shift_right_both_negative_test() {
  assert int.bitwise_shift_right(-1, -2) == -4
}

pub fn bitwise_and_zero_test() {
  assert int.bitwise_and(0, 0) == 0
}

pub fn bitwise_and_identity_test() {
  assert int.bitwise_and(0xFF, 0xFF) == 0xFF
}

pub fn bitwise_and_clear_test() {
  assert int.bitwise_and(0xFF, 0) == 0
}

pub fn bitwise_and_large_numbers_test() {
  // Test with numbers larger than 32 bits
  assert int.bitwise_and(0x123456789, 0xFFFF) == 0x6789
}

pub fn bitwise_or_zero_test() {
  assert int.bitwise_or(0, 0) == 0
}

pub fn bitwise_or_identity_test() {
  assert int.bitwise_or(0xFF, 0) == 0xFF
}

pub fn bitwise_or_combine_test() {
  assert int.bitwise_or(0xF0, 0x0F) == 0xFF
}

pub fn bitwise_or_large_numbers_test() {
  // Test with numbers larger than 32 bits
  assert int.bitwise_or(0x100000000, 0xFF) == 0x1000000FF
}

pub fn bitwise_exclusive_or_zero_test() {
  assert int.bitwise_exclusive_or(0, 0) == 0
}

pub fn bitwise_exclusive_or_identity_test() {
  assert int.bitwise_exclusive_or(0xFF, 0) == 0xFF
}

pub fn bitwise_exclusive_or_invert_test() {
  assert int.bitwise_exclusive_or(0xF0, 0x0F) == 0xFF
}

pub fn bitwise_exclusive_or_self_test() {
  assert int.bitwise_exclusive_or(0xAB, 0xAB) == 0
}

pub fn bitwise_not_zero_test() {
  assert int.bitwise_not(0) == -1
}

pub fn bitwise_not_negative_one_test() {
  assert int.bitwise_not(-1) == 0
}

pub fn bitwise_not_large_number_test() {
  // Test with number larger than 32 bits
  assert int.bitwise_not(0x123456789) == -4_886_718_346
}

pub fn bitwise_shift_left_zero_shift_test() {
  assert int.bitwise_shift_left(0xFF, 0) == 0xFF
}

pub fn bitwise_shift_left_large_shift_test() {
  assert int.bitwise_shift_left(1, 32) == 4_294_967_296
}

pub fn bitwise_shift_left_large_number_test() {
  assert int.bitwise_shift_left(0x1000, 4) == 0x10000
}

pub fn bitwise_shift_right_zero_shift_test() {
  assert int.bitwise_shift_right(0xFF, 0) == 0xFF
}

pub fn bitwise_shift_right_large_shift_test() {
  assert int.bitwise_shift_right(0xFFFFFFFF, 16) == 0xFFFF
}

pub fn bitwise_shift_right_preserves_sign_test() {
  assert int.bitwise_shift_right(-1, 16) == -1
}

pub fn bitwise_shift_right_large_number_test() {
  assert int.bitwise_shift_right(0x123456789, 16) == 0x12345
}

pub fn bitwise_operations_with_max_safe_integer_test() {
  // Test with maximum safe integer
  assert int.bitwise_and(9_007_199_254_740_991, 0xFFFF) == 65_535
}

pub fn bitwise_operations_with_boundary_values_test() {
  // Test around 32-bit boundaries
  assert int.bitwise_or(2_147_483_647, 1) == 2_147_483_647
  // MAX_INT32 | 1 = MAX_INT32
  assert int.bitwise_and(2_147_483_648, 4_294_967_295) == 2_147_483_648
  // 2^31 & 0xFFFFFFFF = 2^31
}

@target(erlang)
pub fn bitwise_shift_edge_cases_test() {
  // Test edge cases for shifts
  assert int.bitwise_shift_left(1, 63) == 9_223_372_036_854_775_808
  assert int.bitwise_shift_right(9_223_372_036_854_775_808, 63) == 1
}

@target(javascript)
pub fn bitwise_shift_edge_cases_test() {
  // Test edge cases for shifts
  assert int.bitwise_shift_left(1, 63) == 9_223_372_036_854_775_808
  assert int.bitwise_shift_right(9_223_372_036_854_775_808, 63) == 1
}

pub fn range_ascending_test() {
  assert int.range(from: 0, to: 3, with: "", run: fn(acc, i) {
      acc <> int.to_string(i)
    })
    == "012"
}

pub fn range_descending_test() {
  assert int.range(from: 3, to: 0, with: "", run: fn(acc, i) {
      acc <> int.to_string(i)
    })
    == "321"
}

pub fn range_empty_test() {
  assert int.range(from: 5, to: 5, with: "", run: fn(acc, i) {
      acc <> int.to_string(i)
    })
    == ""
}

pub fn range_with_list_prepend_test() {
  assert int.range(from: 1, to: -2, with: [], run: list.prepend) == [-1, 0, 1]
}

pub fn range_negative_to_positive_test() {
  assert int.range(from: -2, to: 2, with: [], run: fn(acc, i) { [i, ..acc] })
    == [1, 0, -1, -2]
}

pub fn range_single_element_test() {
  assert int.range(from: 0, to: 1, with: [], run: list.prepend) == [0]
}

pub fn range_sum_test() {
  assert int.range(from: 1, to: 5, with: 0, run: int.add) == 10
}
