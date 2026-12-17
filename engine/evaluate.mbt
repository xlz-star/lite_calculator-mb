// 移植自 bluebirds37/lite_calculator@af24a2cc（MIT，见 LICENSE）。
// 优先级爬升解析器直接读取显示字符，省去词法单元数组。

///|
#derive(Eq)
pub(all) enum Angle {
  Deg
  Rad
}

///|
pub fn Angle::label(self : Angle) -> String {
  if self is Deg {
    "DEG"
  } else {
    "RAD"
  }
}

///|
#derive(Eq)
pub(all) suberror CalcError {
  Invalid
  ZeroDivisor
  Domain
  Range
}

///|
pub fn CalcError::message(self : CalcError) -> String {
  match self {
    Invalid => "表达式无效"
    ZeroDivisor => "除数为零"
    Domain => "输入超出定义域"
    Range => "数值超出范围"
  }
}

///|
fn finite(value : Double) -> Double raise CalcError {
  if value.is_nan() {
    raise Domain
  }
  if value.is_inf() {
    raise Range
  }
  value
}

///|
fn factorial(n : Double) -> Double raise CalcError {
  if n < 0 || n != n.trunc() {
    raise Domain
  }
  if n > 170 {
    raise Range
  }
  let mut result = 1.0
  for i = 2; i <= n.to_int(); i = i + 1 {
    result *= i.to_double()
  }
  result
}

///|
fn function_value(
  name : StringView,
  x : Double,
  angle : Angle,
) -> Double raise CalcError {
  let radians = if angle is Deg { @math.PI / 180.0 } else { 1.0 }
  let value = match name {
    "sin" => @math.sin(x * radians)
    "cos" => @math.cos(x * radians)
    "tan" => {
      let period = if angle is Deg { 180.0 } else { @math.PI }
      if x.abs() % period == period / 2.0 {
        raise Domain
      }
      @math.tan(x * radians)
    }
    "asin" => @math.asin(x) / radians
    "acos" => @math.acos(x) / radians
    "atan" => @math.atan(x) / radians
    "sinh" => @math.sinh(x)
    "cosh" => @math.cosh(x)
    "tanh" => @math.tanh(x)
    "ln" | "log" | "log2" if x <= 0.0 => raise Domain
    "ln" => @math.ln(x)
    "log" => @math.log10(x)
    "log2" => @math.log2(x)
    "√" | "sqrt" => x.sqrt()
    "∛" | "cbrt" => @math.cbrt(x)
    "abs" => x.abs()
    "exp" => @math.exp(x)
    "round" => if x < 0 { -(-x).round() } else { x.round() }
    "floor" => x.floor()
    "ceil" => x.ceil()
    _ => raise Invalid
  }
  finite(value)
}

///|
priv struct Parser {
  source : String
  angle : Angle
  mut pos : Int32
}

///|
fn Parser::peek(self : Parser) -> Char {
  self.source.get_char(self.pos).unwrap_or('\u0000')
}

///|
fn Parser::skip_spaces(self : Parser) -> Unit {
  while self.peek().is_whitespace() {
    self.pos += 1
  }
}

///|
fn Parser::number(self : Parser) -> Double raise CalcError {
  let start = self.pos
  while self.peek().is_ascii_digit() {
    self.pos += 1
  }
  if self.peek() == '.' {
    self.pos += 1
    while self.peek().is_ascii_digit() {
      self.pos += 1
    }
  }
  // 独立的 e 表示自然常数。仅在后面有数字时才解析为指数。
  if self.peek() is ('e' | 'E') {
    let mark = self.pos
    self.pos += 1
    if self.peek() is ('+' | '-') {
      self.pos += 1
    }
    if self.peek().is_ascii_digit() {
      while self.peek().is_ascii_digit() {
        self.pos += 1
      }
    } else {
      self.pos = mark
    }
  }
  let value = @string.parse_double(self.source[start:self.pos]) catch {
    _ => raise Invalid
  }
  finite(value)
}

///|
fn Parser::atom(self : Parser, depth : Int32) -> Double raise CalcError {
  self.skip_spaces()
  let start = self.pos
  match self.peek() {
    '+' | '-' | '−' as sign => {
      self.pos += 1
      let n = self.expression(3, depth + 1)
      return if sign == '+' { n } else { -n }
    }
    'π' => {
      self.pos += 1
      return @math.PI
    }
    '(' => ()
    '√' | '∛' => self.pos += 1
    c if c.is_ascii_digit() || c == '.' => return self.number()
    c if c.is_ascii_alphabetic() => {
      while self.peek().is_ascii_alphabetic() {
        self.pos += 1
      }
      match self.source[start:self.pos] {
        "pi" => return @math.PI
        "e" => return @math.exp(1.0)
        "log" if self.peek() == '2' => self.pos += 1
        _ => ()
      }
    }
    _ => raise Invalid
  }
  let name = self.source[start:self.pos]
  self.skip_spaces()
  guard self.peek() == '(' else { raise Invalid }
  self.pos += 1
  let x = self.expression(0, depth + 1)
  guard self.peek() == ')' else { raise Invalid }
  self.pos += 1
  if name.is_empty() {
    x
  } else {
    function_value(name, x, self.angle)
  }
}

///|
fn Parser::expression(
  self : Parser,
  minimum : Int32,
  depth : Int32,
) -> Double raise CalcError {
  // 限制连续前缀、幂和嵌套括号的递归深度，防止原生调用栈溢出。
  guard depth < 256 else { raise Range }
  let mut lhs = self.atom(depth)
  while true {
    self.skip_spaces()
    let op = self.peek()
    let (precedence, width) = match op {
      '!' | '%' => (5, 1)
      '^' => (4, 1)
      '*' | '×' | '/' | '÷' => (2, 1)
      'm' if self.source[self.pos:].has_prefix("mod") => (2, 3)
      '+' | '-' | '−' => (1, 1)
      '(' | 'π' | '√' | '∛' => (2, 0)
      c if c.is_ascii_alphabetic() || c.is_ascii_digit() => (2, 0)
      _ => break
    }
    if precedence < minimum {
      break
    }
    self.pos += width
    if op == '!' {
      lhs = factorial(lhs)
      continue
    }
    if op == '%' {
      lhs /= 100.0
      continue
    }
    // 幂运算右结合。相邻原子表达式隐式相乘，与乘、除和取模同优先级，无需消费运算符。
    let rhs = self.expression(
      if op == '^' {
        precedence
      } else {
        precedence + 1
      },
      depth + 1,
    )
    lhs = finite(
      match op {
        '+' => lhs + rhs
        '-' | '−' => lhs - rhs
        '^' => {
          if lhs < 0 && rhs.trunc() != rhs {
            raise Domain
          }
          @math.pow(lhs, rhs)
        }
        '/' | '÷' | 'm' if rhs == 0 => raise ZeroDivisor
        '/' | '÷' => lhs / rhs
        'm' => lhs % rhs
        _ => lhs * rhs
      },
    )
  }
  lhs
}

///|
/// 计算完整表达式，区分语法、定义域、除零及数值范围错误。
pub fn eval(source : String, angle~ : Angle = Deg) -> Double raise CalcError {
  let p = Parser::{ source, angle, pos: 0, }
  let value = p.expression(0, 0)
  guard p.pos == source.length() else { raise Invalid }
  value
}
