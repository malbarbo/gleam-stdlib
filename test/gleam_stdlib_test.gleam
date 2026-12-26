import gleeunit

pub fn main() -> Nil {
  gleeunit.main()
}

pub type Target {
  Erlang
  JavaScript
  WebAssembly
}

@target(erlang)
pub const current_target = Erlang

@target(javascript)
pub const current_target = JavaScript

@target(webassembly)
pub const current_target = WebAssembly
