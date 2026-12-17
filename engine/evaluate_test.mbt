///|
test "power precedence, unary signs and postfix expressions" {
  for
    pair in [
      ("2+3*4", 14.0),
      ("(2+3)*4", 20.0),
      ("2^-1", 0.5),
      ("-2^2", -4.0),
      ("2^3^2", 512.0),
      ("2^3!", 64.0),
      ("5!", 120.0),
      ("50%", 0.5),
      ("10 mod 3", 1.0),
      ("-10 mod 3", -1.0),
    ] {
    assert_eq(@calc_engine.eval(pair.0), pair.1)
  }
}

///|
test "display glyphs and implicit multiplication" {
  assert_eq(@calc_engine.eval("6×8÷4"), 12.0)
  assert_eq(@calc_engine.eval("2π", angle=Rad), 2.0 * @math.PI)
  assert_eq(@calc_engine.eval("√(9)+abs(−2)"), 5.0)
  assert_eq(@calc_engine.eval("3(4)"), 12.0)
  assert_eq(@calc_engine.eval("(2)3+∛(-8)"), 4.0)
  assert_eq(@calc_engine.eval("5e-2 × 1E2"), 5.0)
  assert_true(@calc_engine.eval("2e").is_close(2 * @math.exp(1)))
}

///|
test "angle-dependent functions and inverse conversions" {
  assert_true(@calc_engine.eval("2sin(30)").is_close(1))
  assert_true(@calc_engine.eval("sin(π/2)", angle=Rad).is_close(1))
  assert_true(@calc_engine.eval("asin(1)").is_close(90))
  assert_true(@calc_engine.eval("acos(0)", angle=Rad).is_close(@math.PI / 2))
  assert_true(@calc_engine.eval("atan(1)+tan(45)").is_close(46))
  assert_true(@calc_engine.eval("ln(exp(3))+log(1000)+log2(8)").is_close(9))
  assert_eq(@calc_engine.eval("ceil(0.1)+floor(-1.3)+round(-1.5)"), -3.0)
  assert_eq(@calc_engine.eval("sinh(0)+cosh(0)+tanh(0)"), 1.0)
}

///|
fn failure(expr : String) -> @calc_engine.CalcError? {
  try {
    @calc_engine.eval(expr) |> ignore
    None
  } catch {
    e => Some(e)
  }
}

///|
test "errors stay classified for preview and equals" {
  for expr in ["1/0", "10 mod 0"] {
    assert_true(failure(expr) is Some(ZeroDivisor))
  }
  for
    expr in [
      "ln(-1)", "log(0)", "(-1)^0.5", "asin(2)", "√(-2)", "tan(90)", "0.5!",
    ] {
    assert_true(failure(expr) is Some(Domain))
  }
  for expr in ["", "1+", "2 3+", "1.3.2", "abc(5)", "2)", "sin(30"] {
    assert_true(failure(expr) is Some(Invalid))
  }
  for expr in ["171!", "exp(1000)", "1e308*2", "-".repeat(500) + "1"] {
    assert_true(failure(expr) is Some(Range))
  }
  assert_true(@calc_engine.eval("170!").is_finite())
  assert_eq(@calc_engine.eval("0!"), 1.0)
}

///|
test "calculator rounding and scientific notation" {
  for
    pair in [
      (14.0, "14"),
      (-0.0, "0"),
      (0.5, "0.5"),
      (1.0 / 3.0, "0.333333333333"),
      (1.0e15, "1e15"),
      (-1.0e-9, "-1e-9"),
      (1.0e-6, "0.000001"),
      (1.0e12, "1e12"),
      (9.99999999999e15, "1e16"),
    ] {
    assert_eq(@calc_engine.format_value(pair.0), pair.1)
  }
}

///|
fn enter(
  calc : @calc_engine.Calculator,
  keys : Array[@calc_engine.Key],
) -> Unit {
  for key in keys {
    calc.press(key)
  }
}

///|
test "post-equals entry, operator continuation, Ans and bounded history" {
  let calc = @calc_engine.Calculator::new()
  enter(calc, [
    Digit('7'),
    Multiply,
    Digit('8'),
    Equals,
    Add,
    Digit('2'),
    Equals,
  ])
  assert_eq(calc.expr, "58")
  assert_eq(calc.history().length(), 2)
  assert_eq(calc.preview, None)
  enter(calc, [Digit('1'), Add, Answer, Equals])
  assert_eq(calc.last(), Some(("1+58", "59")))
  for i = 0; i < 100; i = i + 1 {
    enter(calc, [Add, Digit('1'), Equals])
  }
  assert_eq(calc.history().length(), 99)
  assert_eq(calc.history()[0], ("60+1", "61"))
  enter(calc, [ClearHistory, Clear, Answer])
  assert_eq(calc.expr, "")
  assert_eq(calc.last(), None)
}

///|
test "preview auto-closes unfinished calls and ignores errors" {
  let calc = @calc_engine.Calculator::new()
  enter(calc, [Sin, Digit('3'), Digit('0')])
  assert_eq(calc.expr, "sin(30")
  assert_eq(calc.preview, Some("0.5"))
  calc.press(ToggleAngle)
  assert_eq(calc.preview, Some("-0.988031624093"))
  enter(calc, [ToggleAngle, Equals])
  assert_eq(calc.last(), Some(("sin(30)", "0.5")))
  enter(calc, [Divide, Digit('0')])
  assert_eq(calc.preview, None)
  assert_true(calc.error is None)
  calc.press(Equals)
  assert_true(calc.error is Some(ZeroDivisor))
  enter(calc, [Backspace, Digit('2')])
  assert_eq(calc.preview, Some("0.25"))
  assert_true(calc.error is None)
}

///|
test "whole-token backspace, decimal point and unary negation" {
  let calc = @calc_engine.Calculator::new()
  let functions : Array[@calc_engine.Key] = [
    Sin,
    Asin,
    Acos,
    Log2,
    Sqrt,
    Cbrt,
    Pi,
  ]
  for key in functions {
    enter(calc, [key, Backspace])
    assert_eq(calc.expr, "")
  }
  enter(calc, [Multiply, Digit('5'), Dot, Dot, Digit('2')])
  let postfix : Array[@calc_engine.Key] = [Modulo, Square, Cube, Reciprocal]
  for key in postfix {
    enter(calc, [key, Backspace])
    assert_eq(calc.expr, "5.2")
  }
  enter(calc, [Subtract, Digit('2'), Negate])
  assert_eq(calc.expr, "5.2--2")
  enter(calc, [Negate, Equals, Negate])
  assert_eq(calc.expr, "-3.2")
  calc.press(Negate)
  assert_eq(calc.expr, "3.2")
  enter(calc, [
    Clear,
    Digit('1'),
    Digit('0'),
    Power,
    Subtract,
    Digit('1'),
    Digit('2'),
    Equals,
    Negate,
  ])
  assert_eq(calc.expr, "-1e-12")
}

///|
test "formatted large and small results remain valid operands" {
  let calc = @calc_engine.Calculator::new()
  enter(calc, [
    Digit('1'),
    Digit('0'),
    Power,
    Digit('1'),
    Digit('5'),
    Equals,
    Reciprocal,
    Equals,
  ])
  assert_eq(calc.last(), Some(("1e15^-1", "1e-15")))
  enter(calc, [
    Multiply,
    Digit('1'),
    Digit('0'),
    Power,
    Digit('1'),
    Digit('5'),
    Equals,
  ])
  assert_eq(calc.expr, "1")
  assert_eq(@calc_engine.eval("(-2)^3"), -8.0)
  assert_eq(@calc_engine.eval("-2^-2"), -0.25)
}
