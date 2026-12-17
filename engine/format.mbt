// 用缩放后的整数生成舍入小数，避免显示浮点误差或对常见小数使用指数形式。

///|
fn fixed_positive(x : Double, places : Int32) -> String {
  let scaled = (x * @math.pow(10.0, places.to_double())).round().to_int64()
  let digits = scaled.to_string()
  if places == 0 {
    return digits
  }
  let padded = digits.pad_start(places + 1, '0')
  let split = padded.length() - places
  let tail = padded[split:].trim_end(chars="0")
  if tail.is_empty() {
    padded[:split].to_owned()
  } else {
    "\{padded[:split]}.\{tail}"
  }
}

///|
/// 普通形式最多十二位有效数字，科学计数法最多十位。
pub fn format_value(value : Double) -> String {
  if value == 0 {
    return "0"
  }
  if !value.is_finite() {
    return Range.message()
  }
  let x = value.abs()
  let sign = if value < 0 { "-" } else { "" }
  if x >= 1.0e-6 && x < 1.0e12 {
    if x == x.trunc() {
      return value.to_int64().to_string()
    }
    let places = (11 - @math.log10(x).floor().to_int()).clamp(min=0, max=12)
    return sign + fixed_positive(x, places)
  }
  // 计算十的幂之前先将次正规数归一化。
  let (scaled, shift) = if x < 1.0e-300 { (x * 1.0e300, -300) } else { (x, 0) }
  let exp = @math.log10(scaled).floor()
  let mantissa = fixed_positive(scaled / @math.pow(10, exp), 9)
  let power = exp.to_int() + shift
  if mantissa == "10" {
    "\{sign}1e\{power + 1}"
  } else {
    "\{sign}\{mantissa}e\{power}"
  }
}
