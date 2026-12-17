// 按 bluebirds37/lite_calculator@af24a2cc 的按键语义用 MoonBit 实现（MIT，见 LICENSE）。

///|
#derive(Eq)
pub(all) enum Key {
  Digit(Char)
  Dot
  Add
  Subtract
  Multiply
  Divide
  Power
  Modulo
  Percent
  Factorial
  LeftParen
  RightParen
  Sin
  Cos
  Tan
  Asin
  Acos
  Atan
  Ln
  Log
  Log2
  Exp
  Abs
  Sqrt
  Cbrt
  Square
  Cube
  Reciprocal
  Pi
  Euler
  Answer
  Negate
  Backspace
  Clear
  ClearHistory
  Equals
  ToggleAngle
}

///|
fn Key::text(self : Key) -> String {
  match self {
    Digit(c) if c.is_ascii_digit() => c.to_string()
    Dot => "."
    Add => "+"
    Subtract => "-"
    Multiply => "×"
    Divide => "÷"
    Power => "^"
    Modulo => " mod "
    Percent => "%"
    Factorial => "!"
    LeftParen => "("
    RightParen => ")"
    Sin => "sin("
    Cos => "cos("
    Tan => "tan("
    Asin => "asin("
    Acos => "acos("
    Atan => "atan("
    Ln => "ln("
    Log => "log("
    Log2 => "log2("
    Exp => "exp("
    Abs => "abs("
    Sqrt => "√("
    Cbrt => "∛("
    Square => "^2"
    Cube => "^3"
    Reciprocal => "^-1"
    Pi => "π"
    Euler => "e"
    _ => ""
  }
}

///|
fn Key::starts_entry(self : Key) -> Bool {
  match self {
    Add
    | Subtract
    | Multiply
    | Divide
    | Modulo
    | Power
    | Square
    | Cube
    | Reciprocal
    | RightParen
    | Factorial
    | Percent => false
    _ => true
  }
}

///|
pub struct Calculator {
  mut expr : String
  mut angle : Angle
  mut error : CalcError?
  mut preview : String?
  priv mut evaluated : Bool
  priv records : Array[(String, String)]
}

///|
pub fn Calculator::new() -> Calculator {
  {
    expr: "",
    angle: Deg,
    error: None,
    preview: None,
    evaluated: false,
    records: [],
  }
}

///|
pub fn Calculator::history(self : Calculator) -> ArrayView[(String, String)] {
  self.records[:]
}

///|
pub fn Calculator::last(self : Calculator) -> (String, String)? {
  self.records.last()
}

///|
fn close_parens(expr : String) -> String {
  let mut open = 0
  for c in expr {
    if c == '(' {
      open += 1
    }
    if c == ')' && open > 0 {
      open -= 1
    }
  }
  if open > 0 {
    expr + String::make(open, ')')
  } else {
    expr
  }
}

///|
let whole_tokens : ReadOnlyArray[Key] = [
  Asin,
  Acos,
  Atan,
  Sin,
  Cos,
  Tan,
  Ln,
  Log,
  Log2,
  Exp,
  Abs,
  Sqrt,
  Cbrt,
  Modulo,
  Square,
  Cube,
  Reciprocal,
]

///|
fn erase(expr : String) -> String {
  for key in whole_tokens {
    let suffix = key.text()
    if expr.has_suffix(suffix) {
      return expr[:expr.length() - suffix.length()].to_owned()
    }
  }
  expr[:expr.length() - 1].to_owned()
}

///|
fn decimal_start(expr : String, end : Int32) -> Int32 {
  let mut start = end
  while start > 0 {
    guard expr.get_char(start - 1) is Some(c) &&
      (c.is_ascii_digit() || c == '.') else {
      break
    }
    start -= 1
  }
  start
}

///|
fn negate(expr : String) -> String {
  let end = expr.length()
  if end == 0 {
    return expr
  }
  let mut start = decimal_start(expr, end)
  if start == end {
    guard expr.has_suffix("π") || expr.has_suffix("e") else { return expr }
    start -= 1
  } else {
    // 指数与前面的尾数保持在一起，例如 1e-12。
    let mut mark = start
    if mark > 0 && (expr[mark - 1:mark] == "-" || expr[mark - 1:mark] == "+") {
      mark -= 1
    }
    if mark >= 2 && expr[mark - 1:mark] == "e" {
      let mantissa = decimal_start(expr, mark - 1)
      if mantissa < mark - 1 {
        start = mantissa
      }
    }
  }
  if start > 0 && expr[start - 1:start] == "-" {
    let before = expr[:start - 1].trim_end()
    if before.is_empty() ||
      before.has_suffix("mod") ||
      "(+-×÷^".contains(before[before.length() - 1:]) {
      return "\{expr[:start - 1]}\{expr[start:]}"
    }
  }
  "\{expr[:start]}-\{expr[start:]}"
}

///|
fn Calculator::equals(self : Calculator) -> Unit {
  if self.expr.is_empty() {
    return
  }
  let closed = close_parens(self.expr)
  let value = eval(closed, angle=self.angle) catch {
    error => {
      self.error = Some(error)
      self.preview = None
      return
    }
  }
  self.expr = format_value(value)
  if self.records.length() == 99 {
    self.records.remove(0) |> ignore
  }
  self.records.push((closed, self.expr))
  self.evaluated = true
  self.preview = None
}

///|
/// 应用一次输入。编辑或角度模式变更时才重新计算预览，动画中间帧沿用结果。
pub fn Calculator::press(self : Calculator, key : Key) -> Unit {
  self.error = None
  match key {
    Equals => return self.equals()
    ClearHistory => {
      self.records.clear()
      return
    }
    ToggleAngle => self.angle = if self.angle is Deg { Rad } else { Deg }
    Clear => {
      self.expr = ""
      self.evaluated = false
    }
    Backspace => {
      if self.expr.is_empty() {
        return
      }
      self.expr = erase(self.expr)
      self.evaluated = false
    }
    Negate => {
      self.expr = negate(self.expr)
      self.evaluated = false
    }
    _ => {
      let token = if key is Answer {
        guard self.last() is Some((_, answer)) else { return }
        answer
      } else {
        key.text()
      }
      if token.is_empty() {
        return
      }
      if self.evaluated && key.starts_entry() {
        self.expr = ""
      }
      if self.expr.is_empty() && !key.starts_entry() && key != Subtract {
        return
      }
      if key == Dot &&
        self.expr[decimal_start(self.expr, self.expr.length()):].contains(".") {
        return
      }
      self.expr += token
      self.evaluated = false
    }
  }
  self.preview = if self.evaluated || self.expr.is_empty() {
    None
  } else {
    Some(format_value(eval(close_parens(self.expr), angle=self.angle))) catch {
      _ => None
    }
  }
}
