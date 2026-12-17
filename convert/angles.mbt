///|
fn decimal(text : StringView) -> Double raise @engine.CalcError {
  let value = @string.parse_double(text) catch { _ => raise @engine.Invalid }
  guard value.is_finite() else { raise @engine.Invalid }
  value
}

///|
/// 接受十进制度数或度分秒。开头的负号作用于整个角度，包括 -0:30:0。
pub fn parse_angle(input : String) -> Double raise @engine.CalcError {
  guard input.split_once(":") is Some((degrees, rest)) else {
    return decimal(input[:])
  }
  guard rest.split_once(":") is Some((minutes, seconds)) else {
    raise @engine.Invalid
  }
  let d = decimal(degrees)
  let m = decimal(minutes)
  let s = decimal(seconds)
  guard m >= 0 && m < 60 && s >= 0 && s < 60 else { raise @engine.Invalid }
  let value = d.abs() + m / 60.0 + s / 3600.0
  if degrees.has_prefix("-") {
    -value
  } else {
    value
  }
}

///|
/// 将小数部分一次舍入到万分之一角秒，再用整数除法处理秒、分进位。
pub fn dms(degrees : Double) -> String raise @engine.CalcError {
  guard degrees.is_finite() && degrees.abs() < 9.223372036854776e18 else {
    raise @engine.Range
  }
  let sign = if degrees < 0 { "−" } else { "" }
  let whole = degrees.abs().floor()
  let ticks = ((degrees.abs() - whole) * 36000000.0).round().to_int()
  let d = whole.to_int64() + (ticks / 36000000).to_int64()
  let m = ticks / 600000 % 60
  let s = @engine.format_value((ticks % 600000).to_double() / 10000)
  "\{sign}\{d}° \{m}′ \{s}″"
}
