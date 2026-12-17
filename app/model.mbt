// 移植自 https://github.com/bluebirds37/lite_calculator 的 af24a2cc 版。
// Copyright (c) 2026 bluebirds37. MIT，见 ../LICENSE。

///|
#derive(Eq)
priv enum Command {
  Press(@engine.Key)
  SetScientific(Bool)
  Theme
  Open
  Close
  Picker(@convert.Side)
  Convert(@convert.Action)
}

///|
priv struct CalculatorView {
  calc : @engine.Calculator
  converter : @convert.Converter
  focus : @ui.FocusHandle
  body_scroll : @ui.ScrollHandle
  sheet_scroll : @ui.ScrollHandle
  mut dark : Bool
  mut scientific : Bool
  mut open : Bool
  mut sheet : Float
  mut picker : @convert.Side?
  mut flashed : Command?
  mut press_id : Int32
  mut display_id : Int32
  mut history_id : Int32
  mut error_id : Int32
  mut conversion_id : Int32
  mut picker_id : Int32
  mut pending_hint : (Command, @ui.Timer)?
  mut visible_hint : Command?
}

///|
fn CalculatorView::new(
  cx : @ui.Context[CalculatorView],
  dark : Bool,
) -> CalculatorView {
  {
    calc: @engine.Calculator::new(),
    converter: @convert.Converter::new(),
    focus: cx.focus_handle(),
    body_scroll: @ui.ScrollHandle::new(),
    sheet_scroll: @ui.ScrollHandle::new(),
    dark,
    scientific: false,
    open: false,
    sheet: 0.0,
    picker: None,
    flashed: None,
    press_id: 0,
    display_id: 0,
    history_id: 0,
    error_id: 0,
    conversion_id: 0,
    picker_id: 0,
    pending_hint: None,
    visible_hint: None,
  }
}

///|
fn attach(window : @ui.Window, app : @ui.App) -> @ui.Entity[CalculatorView] {
  let root = app.new_entity(cx => {
    CalculatorView::new(cx, window.appearance() is Dark)
  })
  window.set_root(root)
  root.read(app).focus.focus(window)
  root
}

///|
pub fn mount(window : @ui.Window, app : @ui.App) -> Unit {
  attach(window, app) |> ignore
}

///|
fn CalculatorView::shown(self : CalculatorView) -> String {
  if self.calc.expr.is_empty() {
    "0"
  } else {
    self.calc.expr
  }
}

///|
fn CalculatorView::dismiss_hint(self : CalculatorView) -> Unit {
  if self.pending_hint is Some((_, timer)) {
    timer.cancel()
  }
  self.pending_hint = None
  self.visible_hint = None
}

///|
fn CalculatorView::perform(
  self : CalculatorView,
  command : Command,
  cx : @ui.Context[CalculatorView],
) -> Unit {
  self.dismiss_hint()
  match command {
    Press(key) => {
      let display = self.shown()
      let history = self.calc.last()
      let error = self.calc.error
      self.calc.press(key)
      if display != self.shown() {
        self.display_id += 1
      }
      if history != self.calc.last() {
        self.history_id += 1
      }
      if error != self.calc.error {
        self.error_id += 1
      }
    }
    SetScientific(on) => self.scientific = on
    Theme => self.dark = !self.dark
    Open => {
      self.open = true
      self.picker = None
      self.sheet_scroll.scroll_to(0)
    }
    // 面板完全退出前保持单位网格展开。
    Close => self.open = false
    Picker(side) => {
      self.picker = if self.picker == Some(side) { None } else { Some(side) }
      self.picker_id += 1
    }
    Convert(action) => {
      if action is (SelectKind(_) | SelectCategory(_)) {
        self.picker = None
      }
      if self.converter.apply(action) {
        self.conversion_id += 1
      }
    }
  }
  self.flashed = Some(command)
  self.press_id += 1
  cx.notify()
}

///|
fn calculator_key(text : String, scientific : Bool) -> @engine.Key? {
  if text.length() == 1 && text.get_char(0) is Some(c) && c.is_ascii_digit() {
    return Some(Digit(c))
  }
  Some(
    match text {
      "enter" | "return" | "=" => Equals
      "backspace" => Backspace
      "escape" | "delete" => Clear
      "." => Dot
      "+" => Add
      "-" | "−" => Subtract
      "*" | "×" => Multiply
      "/" | "÷" => Divide
      "^" => Power
      "%" => Percent
      "!" => Factorial
      "(" => LeftParen
      ")" => RightParen
      "π" => Pi
      "s" if scientific => Sin
      "c" if scientific => Cos
      "t" if scientific => Tan
      "l" if scientific => Ln
      "g" if scientific => Log
      "r" if scientific => Sqrt
      "q" if scientific => Square
      "p" if scientific => Pi
      _ => return None
    },
  )
}

///|
fn conversion_key(text : String) -> @convert.Key? {
  Some(
    match text {
      "backspace" => Back
      "delete" => Clear
      "." => Dot
      ":" => Colon
      "-" | "−" => Sign
      _ => {
        guard text.length() == 1 &&
          text.get_char(0) is Some(c) &&
          c.is_ascii_hexdigit() else {
          return None
        }
        Digit(c.to_ascii_uppercase())
      }
    },
  )
}

///|
fn CalculatorView::keyboard(
  self : CalculatorView,
  stroke : @ui.Keystroke,
) -> Command? {
  let mods = stroke.modifiers
  // macOS 下 Option-G 会输入可打印的 π 字符。
  if mods.control ||
    mods.platform ||
    (mods.alt && stroke.key_char != Some("π")) {
    return None
  }
  let text = match stroke.key {
    "escape" | "delete" | "backspace" | "enter" | "return" => stroke.key
    _ => stroke.key_char.unwrap_or(stroke.key)
  }
  if self.open {
    if text == "escape" {
      return if self.picker is Some(side) {
        Some(Picker(side))
      } else {
        Some(Close)
      }
    }
    guard conversion_key(text) is Some(key) && self.converter.enabled(key) else {
      return None
    }
    return Some(Convert(Input(key)))
  }
  calculator_key(text, self.scientific).map(key => Press(key))
}
