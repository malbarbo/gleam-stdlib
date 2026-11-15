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
import gleam/int
import gleam/list
import gleam/option.{type Option, None, Some}
import gleam/wasm/reflect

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
  catch_with(
    run,
    Ok,
    fn(kind, file, module, function, line, message, has_message, details) {
      let assert Ok(line) = int.parse(line) as "the line of a failure"
      let message = case has_message {
        True -> Some(message)
        False -> None
      }
      Error(Failure(
        kind: kind_of(kind),
        file:,
        module:,
        function:,
        line:,
        message:,
        details: details_of(details),
      ))
    },
  )
}

/// Like `catch`, and a stack overflow in `run` is a `StackOverflow` failure
/// too. The host catches the trap, through the import `env.wasm_try`, which
/// calls a function of the program and returns 1 when a stack overflow
/// ended it. A program that calls `isolate` runs only in a host that has
/// the import. A trap has no location, so the failure has an empty `file`,
/// `module` and `function`, and a `line` of 0.
///
pub fn isolate(run: fn() -> a) -> Result(a, Failure) {
  try_with(fn() { catch(run) }, fn(result) { result }, fn() {
    Error(Failure(
      kind: StackOverflow,
      file: "",
      module: "",
      function: "",
      line: 0,
      message: None,
      details: NoDetails,
    ))
  })
}

// The compiler gives `Nil` for a failure without details. The tuple of a
// `let assert` has the value first and then positions, and the tuple of an
// `assert` has positions first and then its kind.
fn details_of(details: Dynamic) -> Details {
  case tuple(details) {
    [value, _, _, kind, ..rest] ->
      case reflect.view(kind), rest {
        reflect.Int(_), [_] -> LetAssertValue(value)
        reflect.String("binary_operator"), [operator, left, right] ->
          BinaryOperator(string(operator), asserted(left), asserted(right))
        reflect.String("function_call"), [arguments] ->
          FunctionCall(list.map(tuple(arguments), asserted))
        reflect.String("expression"), [expression] ->
          Expression(asserted(expression))
        _, _ -> NoDetails
      }
    _ -> NoDetails
  }
}

// An expression of an `assert` is the tuple `#(kind, value, start, end)`.
fn asserted(expression: Dynamic) -> Asserted {
  case tuple(expression) {
    [kind, value, _, _] ->
      case string(kind) {
        "unevaluated" -> Unevaluated
        kind -> Evaluated(value:, literal: kind == "literal")
      }
    _ -> Unevaluated
  }
}

fn tuple(value: Dynamic) -> List(Dynamic) {
  case reflect.view(value) {
    reflect.Tuple(items) -> items
    _ -> []
  }
}

fn string(value: Dynamic) -> String {
  case reflect.view(value) {
    reflect.String(string) -> string
    _ -> ""
  }
}

fn kind_of(name: String) -> Kind {
  case name {
    "panic" -> Panic
    "todo" -> Todo
    "let_assert" -> LetAssert
    "int_overflow" -> IntOverflow
    "stack_overflow" -> StackOverflow
    _ -> Assert
  }
}

@external(webassembly, "builtins", "_catch")
fn catch_with(
  _run: fn() -> a,
  _ok: fn(a) -> b,
  _error: fn(String, String, String, String, String, String, Bool, Dynamic) -> b,
) -> b {
  panic as "only on the WebAssembly target"
}

@external(webassembly, "builtins", "_try")
fn try_with(_run: fn() -> a, _ok: fn(a) -> b, _overflow: fn() -> b) -> b {
  panic as "only on the WebAssembly target"
}
