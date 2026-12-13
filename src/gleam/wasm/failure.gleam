//// The failures of a program on the WebAssembly target: a `panic`, a
//// `todo`, a `let assert` that does not match, a false `assert`, and, with
//// `int_overflow = "fail"` and `stack_overflow = "fail"`, an `Int`
//// operation whose result does not fit and a call past `stack_limit`.
////
//// A stack overflow without `stack_overflow = "fail"` is a trap of the
//// engine, which only the host can catch. `isolate` asks the host for it.
////
//// A failure only raises an exception that `catch` catches when the root
//// package has `failure = "exception"` in the `[webassembly]` section of
//// its `gleam.toml`. Without it, the program does not compile when it
//// calls `catch`. A failure that nothing catches is printed, and the
//// program exits with 1.
////
//// Only the WebAssembly target has these functions.
////
//// ## Examples
////
//// ```gleam
//// let assert Error(failure) = failure.catch(fn() { panic as "boom" })
//// assert failure.message == Some("boom")
//// ```

import gleam/dynamic.{type Dynamic}
import gleam/list
import gleam/option.{type Option, None}

/// A failure, at the expression that raised it. `file` is the path of the
/// module from the root of its package, like `src/app.gleam`. `function` is
/// the function at the top level of the module that has the expression,
/// also when the expression is in an anonymous function. `line` is the line
/// where the expression starts, and `message` is the message after `as`, or
/// `None` when the program gave none. `details` has the values that explain
/// the failure.
pub type Failure {
  Failure(
    kind: Kind,
    file: String,
    module: String,
    function: String,
    line: Int,
    message: Option(String),
    details: Details,
  )
}

/// The expression that raised a failure.
pub type Kind {
  Panic
  Todo
  LetAssert
  Assert
  IntOverflow
  StackOverflow
}

/// The values that explain a failure, the ones that the JavaScript target
/// puts in its error.
pub type Details {
  /// A `panic`, a `todo` and an overflow have no values.
  NoDetails
  /// The value that the pattern of a `let assert` did not match.
  LetAssertValue(value: Dynamic)
  /// A false `assert` of a binary operator, like `assert a == b`.
  BinaryOperator(operator: String, left: Asserted, right: Asserted)
  /// A false `assert` of a function call, with its arguments.
  FunctionCall(arguments: List(Asserted))
  /// Any other false `assert`, like `assert ok`.
  Expression(expression: Asserted)
}

/// An expression in a false `assert`.
pub type Asserted {
  /// An expression and its value. `literal` is `True` when the expression
  /// is a literal, like `1` or `"a"`.
  Evaluated(value: Dynamic, literal: Bool)
  /// The right side of a `&&` whose left side is `False`, or of a `||`
  /// whose left side is `True`.
  Unevaluated
}

/// The message of the JavaScript target for a failure without one, and the
/// message of the WebAssembly target for an overflow.
///
/// ## Examples
///
/// ```gleam
/// assert failure.default_message(failure.Assert) == "Assertion failed."
/// ```
///
pub fn default_message(kind: Kind) -> String {
  case kind {
    Panic -> "`panic` expression evaluated."
    Todo ->
      "`todo` expression evaluated. This code has not yet been implemented."
    LetAssert -> "Pattern match failed, no pattern matched the value."
    Assert -> "Assertion failed."
    IntOverflow -> "Int overflow."
    StackOverflow -> "Stack overflow."
  }
}

/// Calls `run`, and returns its result, or the failure that it raised. The
/// memory that `gleam/wasm/memory` took while `run` ran goes back to where
/// it was when `catch` started, when `run` fails.
///
/// A failure inside a `catch` that is inside another goes to the innermost
/// one.
///
pub fn catch(run: fn() -> a) -> Result(a, Failure) {
  case do_catch(run) {
    Ok(value) -> Ok(value)
    Error(raised) -> Error(failure_of(raised))
  }
}

/// Like `catch`, and a stack overflow in `run` is a `StackOverflow` failure
/// too. The host catches the trap, through the import `env.wasm_try`, which
/// calls a function of the program and returns 1 when a stack overflow
/// ended it. A program that calls `isolate` runs only in a host that has
/// the import. A trap has no location, so the failure has an empty `file`,
/// `module` and `function`, and a `line` of 0.
///
pub fn isolate(run: fn() -> a) -> Result(a, Failure) {
  case stack_overflow_try(fn() { catch(run) }) {
    Ok(result) -> result
    Error(Nil) ->
      Error(Failure(
        kind: StackOverflow,
        file: "",
        module: "",
        function: "",
        line: 0,
        message: None,
        details: NoDetails,
      ))
  }
}

fn failure_of(raised: Raised) -> Failure {
  failure_view(
    raised,
    panicked: #(Panic, NoDetails),
    todo_: #(Todo, NoDetails),
    let_assert: fn(value) { #(LetAssert, LetAssertValue(value)) },
    binary_operator: fn(operator, left, right) {
      #(Assert, BinaryOperator(operator, asserted_of(left), asserted_of(right)))
    },
    function_call: fn(arguments) {
      #(Assert, FunctionCall(list.map(arguments, asserted_of)))
    },
    expression: fn(expression) {
      #(Assert, Expression(asserted_of(expression)))
    },
    int_overflow: #(IntOverflow, NoDetails),
    stack_overflow: #(StackOverflow, NoDetails),
    with: fn(cause, file, module, function, line, message) {
      let #(kind, details) = cause
      let message = option.from_result(message)
      Failure(kind:, file:, module:, function:, line:, message:, details:)
    },
  )
}

fn asserted_of(operand: Operand) -> Asserted {
  asserted_view(operand, evaluated: Evaluated, unevaluated: Unevaluated)
}

/// A `Failure`, as the compiler makes it.
@external(webassembly, "builtins", "Failure")
type Raised

/// An `Asserted`, as the compiler makes it.
@external(webassembly, "builtins", "Asserted")
type Operand

@external(webassembly, "builtins", "failure_catch")
fn do_catch(_run: fn() -> a) -> Result(a, Raised) {
  panic as "only on the WebAssembly target"
}

@external(webassembly, "builtins", "stack_overflow_try")
fn stack_overflow_try(_run: fn() -> a) -> Result(a, Nil) {
  panic as "only on the WebAssembly target"
}

@external(webassembly, "builtins", "failure_view")
fn failure_view(
  _raised: Raised,
  panicked _panicked: c,
  todo_ _todo: c,
  let_assert _let_assert: fn(Dynamic) -> c,
  binary_operator _binary_operator: fn(String, Operand, Operand) -> c,
  function_call _function_call: fn(List(Operand)) -> c,
  expression _expression: fn(Operand) -> c,
  int_overflow _int_overflow: c,
  stack_overflow _stack_overflow: c,
  with _with: fn(c, String, String, String, Int, Result(String, Nil)) -> v,
) -> v {
  panic as "only on the WebAssembly target"
}

@external(webassembly, "builtins", "asserted_view")
fn asserted_view(
  _operand: Operand,
  evaluated _evaluated: fn(Dynamic, Bool) -> v,
  unevaluated _unevaluated: v,
) -> v {
  panic as "only on the WebAssembly target"
}
