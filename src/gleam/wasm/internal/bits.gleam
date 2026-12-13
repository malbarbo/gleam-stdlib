//// The primitives of the compiler over bit arrays, for the WebAssembly target.

/// The byte at `index`, or -1 out of range. The bits after the last whole byte
/// are out of range.
@external(webassembly, "builtins", "bit_array_byte_at")
pub fn byte_at(_bits: BitArray, _index: Int) -> Int {
  panic as "only for WebAssembly"
}
