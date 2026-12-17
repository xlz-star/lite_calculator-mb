///|
fn type_text(converter : @unit_convert.Converter, text : String) -> Unit {
  for c in text {
    let key : @unit_convert.Key = match c {
      '-' => Sign
      '.' => Dot
      ':' => Colon
      _ => Digit(c)
    }
    converter.apply(Input(key)) |> ignore
  }
}

///|
fn find_row(converter : @unit_convert.Converter, name : String) -> String? {
  guard converter.output is Rows(rows) else { return None }
  for row in rows {
    if row.0 == name {
      return Some(row.1)
    }
  }
  None
}

///|
test "radixes stay exact through the UInt64 boundary" {
  let c = @unit_convert.Converter::new()
  type_text(c, "255")
  assert_eq(find_row(c, "十六进制"), Some("FF"))
  assert_eq(find_row(c, "八进制"), Some("377"))
  assert_eq(find_row(c, "二进制"), Some("11111111"))
  assert_eq(find_row(c, "位宽"), Some("8 bit"))
  c.apply(SelectBase(Hex)) |> ignore
  assert_eq(c.buffer, "")
  type_text(c, "ffffffffffffffff")
  assert_eq(find_row(c, "十进制"), Some("18446744073709551615"))
  assert_eq(find_row(c, "二进制"), Some("1".repeat(64)))
  assert_eq(find_row(c, "位宽"), Some("64 bit"))
  type_text(c, "1")
  assert_true(c.output is InvalidInput(Range))
  c.apply(Input(Back)) |> ignore
  assert_eq(find_row(c, "十六进制"), Some("FFFFFFFFFFFFFFFF"))
  c.apply(Input(Clear)) |> ignore
  assert_true(c.output is Empty)
  type_text(c, "0")
  assert_eq(find_row(c, "位宽"), Some("1 bit"))
}

///|
test "invalid digits and unsigned constraints" {
  let c = @unit_convert.Converter::new()
  type_text(c, "-9.f:")
  assert_eq(c.buffer, "9")
  c.apply(SelectBase(Bin)) |> ignore
  type_text(c, "1201931F")
  assert_eq(find_row(c, "十进制"), Some("11"))
  c.apply(SelectBase(Oct)) |> ignore
  type_text(c, "789")
  assert_eq(find_row(c, "十进制"), Some("7"))
  c.apply(SelectBase(Dec)) |> ignore
  type_text(c, "18446744073709551616")
  assert_true(c.output is InvalidInput(Range))
}

///|
test "decimal degrees, negative zero and sexagesimal" {
  let c = @unit_convert.Converter::new()
  c.apply(SelectKind(AngleInput)) |> ignore
  type_text(c, "40.44617")
  assert_eq(find_row(c, "度分秒"), Some("40° 26′ 46.212″"))
  c.apply(Input(Clear)) |> ignore
  type_text(c, "-40:26:46.212")
  assert_eq(find_row(c, "十进制度"), Some("-40.44617"))
  assert_eq(find_row(c, "度分秒"), Some("−40° 26′ 46.212″"))
  c.apply(Input(Clear)) |> ignore
  type_text(c, "45")
  assert_eq(find_row(c, "弧度"), Some("0.785398163397"))
  assert_eq(find_row(c, "百分度"), Some("50"))
  assert_eq(@unit_convert.parse_angle("-0:30:0"), -0.5)
}

///|
test "DMS rounds and carries at both boundaries" {
  assert_eq(
    @unit_convert.dms(@unit_convert.parse_angle("10:59:59.99996")),
    "11° 0′ 0″",
  )
  assert_eq(
    @unit_convert.dms(@unit_convert.parse_angle("-10:1:59.99996")),
    "−10° 2′ 0″",
  )
  assert_eq(
    @unit_convert.dms(@unit_convert.parse_angle("10:59:59.9999")),
    "10° 59′ 59.9999″",
  )
}

///|
test "malformed DMS and invalid minute/second values" {
  let c = @unit_convert.Converter::new()
  c.apply(SelectKind(AngleInput)) |> ignore
  type_text(c, ":4::a")
  assert_eq(c.buffer, "4:")
  assert_true(c.output is InvalidInput(Invalid))
  type_text(c, "60:0")
  assert_true(c.output is InvalidInput(Invalid))
  c.apply(Input(Clear)) |> ignore
  type_text(c, "4:0:60")
  assert_true(c.output is InvalidInput(Invalid))
}

///|
test "linear units retain input on swap and reset on category change" {
  let c = @unit_convert.Converter::new()
  c.apply(SelectKind(UnitInput)) |> ignore
  type_text(c, "100")
  assert_eq(find_row(c, "换算结果"), Some("62.1371192237 mi"))
  assert_eq(find_row(c, "倍率"), Some("1 km = 0.621371192237 mi"))
  c.apply(Swap) |> ignore
  assert_eq(find_row(c, "换算结果"), Some("160.9344 km"))
  assert_eq(find_row(c, "倍率"), Some("1 mi = 1.609344 km"))
  c.apply(SelectCategory(Time)) |> ignore
  assert_eq(c.buffer, "")
  type_text(c, "90")
  assert_eq(find_row(c, "换算结果"), Some("5400 s"))
  assert_false(c.apply(SelectUnit(Source, "ft")))
  assert_eq(c.from_unit, "min")
}

///|
test "temperature applies the offset and omits the ratio" {
  let c = @unit_convert.Converter::new()
  c.apply(SelectKind(UnitInput)) |> ignore
  c.apply(SelectCategory(Temperature)) |> ignore
  type_text(c, "-40")
  assert_eq(find_row(c, "换算结果"), Some("-40 °F"))
  assert_eq(find_row(c, "倍率"), None)
  c.apply(SelectUnit(Target, "K")) |> ignore
  c.apply(SelectUnit(Source, "°F")) |> ignore
  c.apply(Input(Clear)) |> ignore
  type_text(c, "212")
  assert_eq(find_row(c, "换算结果"), Some("373.15 K"))
}

///|
test "each group converts independent reference pairs" {
  let samples : Array[(@unit_convert.Category, String, String, Double)] = [
    (Length, "in", "cm", 2.54),
    (Area, "acre", "ft²", 43560),
    (Volume, "gal", "fl oz", 128),
    (Mass, "lb", "oz", 16),
    (Speed, "kn", "km/h", 1.852),
    (Time, "week", "h", 168),
    (Temperature, "°C", "K", 274.15),
  ]
  for sample in samples {
    let (category, from, to, target) = sample
    assert_true(category.convert(1, from~, to~).is_close(target))
    assert_true(category.convert(target, from=to, to=from).is_close(1))
  }
}

///|
test "24-character boundary includes sign and DMS separators" {
  let c = @unit_convert.Converter::new()
  c.apply(SelectKind(AngleInput)) |> ignore
  type_text(c, "1".repeat(25) + ":-.")
  assert_eq(c.buffer, "1".repeat(24))
  assert_true(c.output is InvalidInput(Range))
  c.apply(Input(Back)) |> ignore
  type_text(c, "-2")
  assert_eq(c.buffer, "-" + "1".repeat(23))
  c.apply(Input(Sign)) |> ignore
  assert_eq(c.buffer, "1".repeat(23))
}
