///|
test "interrupt opening, block clicks during exit, then unmount the scrim" {
  let d = Driver::new(motion=true)
  d.draw(elapsed=300)
  d.tap(203, 350)
  d.draw(elapsed=120)
  let intermediate = d.model.sheet
  assert_true(intermediate > 0 && intermediate < 1)
  d.tap(44, 555)
  assert_eq(d.model.converter.buffer, "1")
  d.key("escape")
  assert_false(d.model.open)
  assert_eq(d.model.sheet, intermediate)
  assert_false(d.window.scene().backdrops().is_empty())
  // 面板是弹簧动画，打断后先顺着惯性走一小段再收回。
  d.draw(elapsed=160)
  assert_true(d.model.sheet > 0 && d.model.sheet < intermediate)
  d.tap(354, 566)
  assert_eq(d.model.converter.buffer, "1")
  assert_eq(d.model.calc.expr, "")
  d.draw(elapsed=480)
  assert_eq(d.model.sheet, 0.0)
  assert_true(d.window.scene().backdrops().is_empty())
  d.tap(58, 475)
  assert_eq(d.model.calc.expr, "7")
}

///|
test "reduced motion goes directly to final states and schedules no animation" {
  let d = Driver::new()
  d.tap(203, 350)
  assert_eq(d.model.sheet, 1.0)
  d.type_text("255")
  assert_true(d.window.next_frame_at() is None)
  d.key("escape")
  assert_eq(d.model.sheet, 0.0)
  assert_true(d.window.scene().backdrops().is_empty())
  assert_true(d.window.next_frame_at() is None)
}

///|
fn clear_button(d : Driver) -> @scene.Quad raise {
  guard d.window
    .scene()
    .quads()
    .iter()
    .find_first(q => q.background == Solid(light.danger))
    is Some(button) else {
    fail("missing clear button")
  }
  button
}

///|
test "mode transition smoothly resizes the numeric keypad and can reverse" {
  let d = Driver::new(motion=true)
  d.draw(elapsed=300)
  let full = clear_button(d).bounds.height
  d.tap(103, 350)
  d.draw(elapsed=110)
  let mid = clear_button(d).bounds.height
  d.draw(elapsed=150)
  let small = clear_button(d).bounds.height
  assert_true(full > mid && mid > small)
  d.tap(44, 214)
  d.draw(elapsed=300)
  assert_eq(clear_button(d).bounds.height, full)
}

///|
test "keyboard and mouse flash the specific key and settle" {
  let d = Driver::new(motion=true)
  d.draw(elapsed=300)
  d.key("7")
  assert_true(d.model.flashed is Some(Press(Digit('7'))))
  let faint = light.keycap.opacity(0.58)
  guard d.window
    .scene()
    .quads()
    .iter()
    .find_first(q => q.background == Solid(faint))
    is Some(seven) else {
    fail("digit not dimmed")
  }
  assert_true(seven.bounds.contains(60, 475))
  d.draw(elapsed=300)
  assert_true(d.window.next_frame_at() is None)
  d.tap(152, 475)
  assert_true(d.model.flashed is Some(Press(Digit('8'))))
  guard d.window
    .scene()
    .quads()
    .iter()
    .find_first(q => q.background == Solid(light.hover.opacity(0.58)))
    is Some(eight) else {
    fail("mouse button not dimmed")
  }
  assert_true(eight.bounds.contains(152, 475))
}

///|
test "the displayed value rolls only on change" {
  let d = Driver::new(motion=true)
  d.draw(elapsed=300)
  let initial = d.model.display_id
  d.type_text("99")
  assert_eq(d.model.display_id, initial + 2)
  d.key("escape")
  d.key("escape")
  assert_eq(d.model.display_id, initial + 3)
  d.type_text("1/0=")
  let error = d.model.error_id
  d.key("enter")
  assert_eq(d.model.error_id, error)
  d.draw(elapsed=300)
  assert_true(d.window.next_frame_at() is None)
}

///|
test "shake crosses the origin, decays and ends at rest" {
  assert_eq(shake_offset(0), 0.0)
  assert_true(shake_offset(0.2) > 3)
  assert_true(shake_offset(0.6) < -1)
  assert_true(shake_offset(0.95).abs() <= 0.25)
  assert_eq(shake_offset(1), 0.0)
  assert_eq(shake_offset(2), 0.0)
}

///|
test "an interrupted opening at time zero leaves no invisible input blocker" {
  let d = Driver::new(motion=true)
  d.tap(60, 475)
  d.tap(204, 350)
  assert_true(d.model.open)
  d.key("escape")
  d.tap(151, 475)
  assert_eq(d.model.calc.expr, "78")
  d.draw(elapsed=300)
  assert_true(d.window.next_frame_at() is None)
}

///|
test "conversion results cascade and a rejected key does not restart them" {
  let d = Driver::new(motion=true)
  d.draw(elapsed=300)
  d.tap(205, 350)
  d.draw(elapsed=300)
  d.type_text("255")
  let initial = d.model.conversion_id
  d.draw(elapsed=75)
  let sprites = d.window.scene().sprites()
  let first = sprites
    .iter()
    .find_first(s => s.bounds.x > 320 && s.bounds.y > 394 && s.bounds.y < 417)
  let last = sprites
    .iter()
    .find_first(s => s.bounds.x > 320 && s.bounds.y > 490 && s.bounds.y < 522)
  guard first is Some(a) && last is Some(b) else {
    fail("missing converted numbers")
  }
  assert_true(a.color.a > b.color.a)
  d.key("f")
  assert_eq(d.model.conversion_id, initial)
  d.draw(elapsed=300)
  assert_true(d.window.next_frame_at() is None)
}
