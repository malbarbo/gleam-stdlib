@target(webassembly)
import gleam/int
@target(webassembly)
import gleam/wasm/memory

@target(webassembly)
pub fn store_i64_test() {
  use <- memory.scope
  let assert Ok(address) = memory.alloc(8)
  assert memory.store_i64(address, -5) == Ok(Nil)
  assert memory.load_i64(address) == Ok(-5)
  // The limits of 64 bits, or 0 when `Int` has fewer.
  let half = int.bitwise_shift_left(1, 62)
  let max = half - 1 + half
  assert memory.store_i64(address, max) == Ok(Nil)
  assert memory.load_i64(address) == Ok(max)
  let min = -half - half
  assert memory.store_i64(address, min) == Ok(Nil)
  assert memory.load_i64(address) == Ok(min)
  case max + 1 > max {
    // An `Int` of any size.
    True if max > 0 -> {
      assert memory.store_i64(address, max + 1) == Error(Nil)
      assert memory.store_i64(address, min - 1) == Error(Nil)
      assert memory.load_i64(address) == Ok(min)
    }
    _ -> Nil
  }
}
