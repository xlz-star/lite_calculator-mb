// 使用 Moonbow 的布局、命中和焦点系统，手动推进时钟。坐标对应初始 400 × 720 窗口的控件中心。

///|
test "mouse keypad, history and clear-history" {
  let d = Driver::new()
  d.tap(60, 475)
  d.tap(340, 475)
  d.tap(153, 475)
  assert_eq(d.model.calc.preview, Some("56"))
  d.tap(340, 675)
  assert_eq(d.model.calc.last(), Some(("7×8", "56")))
  d.tap(351, 350)
  assert_eq(d.model.calc.last(), None)
  assert_eq(d.model.calc.expr, "56")
}

///|
test "scientific panel exposes trig and Ans and folds away" {
  let d = Driver::new()
  d.type_text("4+5=")
  d.tap(103, 347)
  assert_true(d.model.scientific)
  d.tap(348, 408)
  d.key("+")
  d.tap(52, 267)
  d.type_text("30")
  assert_eq(d.model.calc.expr, "9+sin(30")
  assert_eq(d.model.calc.preview, Some("9.5"))
  d.tap(45, 215)
  assert_false(d.model.scientific)
  d.key("enter")
  assert_eq(d.model.calc.last(), Some(("9+sin(30)", "9.5")))
}

///|
test "keyboard dispatch and modifier isolation" {
  let d = Driver::new()
  d.key("s")
  d.key("cmd-1")
  d.key("ctrl-3")
  d.key("alt-4")
  assert_eq(d.model.calc.expr, "")
  d.type_text("(2+3)*4")
  d.key("backspace")
  d.key("5")
  d.key("return")
  assert_eq(d.model.calc.expr, "25")
  d.key("delete")
  d.type_text("1/0=")
  assert_true(d.model.calc.error is Some(ZeroDivisor))
  d.key("escape")
  assert_true(d.model.calc.error is None)
  d.tap(105, 350)
  d.type_text("p/2")
  assert_eq(d.model.calc.expr, "π÷2")
}

///|
test "angle button immediately changes the live preview" {
  let d = Driver::new()
  d.tap(101, 350)
  d.type_text("s30")
  assert_eq(d.model.calc.preview, Some("0.5"))
  d.tap(278, 214)
  assert_eq(d.model.calc.preview, Some("-0.988031624093"))
  d.tap(278, 214)
  d.key("enter")
  assert_eq(d.model.calc.expr, "0.5")
}

///|
test "hex keys and conversion-only backspace, clear, disabled digit" {
  let d = Driver::new()
  d.type_text("17")
  d.tap(203, 350)
  d.tap(332, 310)
  d.tap(97, 655)
  d.key("f")
  guard d.model.converter.output is Rows(rows) else {
    fail("conversion did not yield radix rows")
  }
  assert_eq(rows, [
    ("十进制", "255"),
    ("十六进制", "FF"),
    ("八进制", "377"),
    ("二进制", "11111111"),
    ("位宽", "8 bit"),
  ])
  d.key("backspace")
  assert_eq(d.model.converter.buffer, "F")
  d.key("delete")
  assert_eq(d.model.converter.buffer, "")
  d.tap(70, 310)
  d.tap(96, 550)
  d.type_text("190")
  assert_eq(d.model.converter.buffer, "10")
  d.tap(347, 216)
  assert_false(d.model.open)
  assert_eq(d.model.calc.expr, "17")
}

///|
test "angle panel owns keys until escape and preserves the calculator" {
  let d = Driver::new()
  d.type_text("5+")
  d.tap(204, 350)
  d.tap(197, 267)
  d.type_text("40:26:46")
  guard d.model.converter.output is Rows(rows) else {
    fail("angle input failed")
  }
  assert_eq(rows[0], ("十进制度", "40.4461111111"))
  assert_eq(rows[1], ("度分秒", "40° 26′ 46″"))
  d.key("escape")
  d.type_text("3=")
  assert_eq(d.model.calc.expr, "8")
}

///|
test "persistent unit picker, swapped direction and layered Escape" {
  let d = Driver::new()
  d.tap(203, 350)
  d.tap(311, 271)
  d.tap(46, 551)
  d.tap(150, 605)
  d.tap(150, 605)
  d.tap(98, 387)
  assert_true(d.model.picker is Some(Source))
  d.tap(70, 359)
  guard d.model.converter.output is Rows(rows) else {
    fail("length conversion failed")
  }
  assert_eq(rows[0], ("换算结果", "0.000062137119 mi"))
  assert_true(d.model.picker is Some(Source))
  d.tap(198, 281)
  guard d.model.converter.output is Rows(reverse) else {
    fail("unit swap failed")
  }
  assert_eq(reverse[0], ("换算结果", "160934400 mm"))
  d.tap(301, 283)
  assert_true(d.model.picker is Some(Target))
  d.tap(244, 359)
  assert_eq(d.model.converter.to_unit, "m")
  assert_eq(d.model.converter.buffer, "100")
  d.key("escape")
  assert_true(d.model.open && d.model.picker is None)
  d.key("escape")
  assert_false(d.model.open)
}

///|
test "unit category switches reset both the buffer and picker" {
  let d = Driver::new()
  d.tap(203, 350)
  d.tap(311, 271)
  d.type_text("100")
  d.tap(98, 387)
  d.tap(355, 212)
  assert_true(d.model.picker is None)
  assert_eq(d.model.converter.buffer, "")
  d.type_text("-40")
  guard d.model.converter.output is Rows(rows) else {
    fail("temperature input failed")
  }
  assert_eq(rows, [("换算结果", "-40 °F")])
}

///|
test "card absorbs clicks, only the scrim closes, theme remains isolated" {
  let d = Driver::new()
  d.tap(365, 20)
  assert_true(d.model.dark)
  d.tap(204, 350)
  d.type_text("255")
  d.tap(58, 475)
  assert_true(d.model.open)
  assert_eq(d.model.calc.expr, "")
  assert_eq(d.model.converter.buffer, "255")
  d.tap(365, 20)
  assert_false(d.model.open)
  assert_true(d.model.dark)
  d.tap(365, 20)
  assert_false(d.model.dark)
}

///|
test "compact numeric and scientific keys remain reachable" {
  let d = Driver::new(width=320, height=568)
  d.tap(85, 275)
  d.tap(37, 210)
  d.type_text("30")
  d.tap(277, 535)
  assert_eq(d.model.calc.expr, "0.5")
  d.tap(178, 168)
  d.tap(42, 432)
  assert_eq(d.model.converter.buffer, "1")
  assert_eq(d.model.calc.expr, "0.5")
}

///|
test "short windows put the keypad beside the display" {
  let d = Driver::new(width=540, height=400)
  d.tap(321, 125)
  d.tap(502, 124)
  d.tap(381, 125)
  d.tap(501, 357)
  assert_eq(d.model.calc.expr, "56")
  d.tap(87, 360)
  assert_true(d.model.scientific)
  d.type_text("s30")
  assert_eq(d.model.calc.preview, Some("0.5"))
}

///|
test "physical shifted characters and Option-G use the printable key" {
  let d = Driver::new()
  let shift = @ui.Modifiers::{ ..@ui.Modifiers::none(), shift: true, }
  let option = @ui.Modifiers::{ ..@ui.Modifiers::none(), alt: true, }
  d.key("2")
  for
    stroke in [
      ("8", "*", shift),
      ("g", "π", option),
      ("=", "+", shift),
      ("3", "3", option),
    ] {
    d.window.dispatch_key_down({
      keystroke: {
        key: stroke.0,
        key_char: Some(stroke.1),
        modifiers: stroke.2,
        code: None,
      },
      is_held: false,
    })
    |> ignore
  }
  d.type_text("1=")
  assert_eq(d.model.calc.last(), Some(("2×π+1", "7.28318530718")))
}
