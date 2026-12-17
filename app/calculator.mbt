// 布局与键帽文字来自 bluebirds37/lite_calculator@af24a2cc（MIT）。

///|
let standard : ReadOnlyArray[ReadOnlyArray[(String, @engine.Key)]] = [
  [("AC", Clear), ("⌫", Backspace), ("%", Percent), ("÷", Divide)],
  [("7", Digit('7')), ("8", Digit('8')), ("9", Digit('9')), ("×", Multiply)],
  [("4", Digit('4')), ("5", Digit('5')), ("6", Digit('6')), ("−", Subtract)],
  [("1", Digit('1')), ("2", Digit('2')), ("3", Digit('3')), ("+", Add)],
  [("±", Negate), ("0", Digit('0')), (".", Dot), ("=", Equals)],
]

///|
let scientific : ReadOnlyArray[ReadOnlyArray[(String, @engine.Key)]] = [
  [
    ("sin", Sin),
    ("cos", Cos),
    ("tan", Tan),
    ("sin⁻¹", Asin),
    ("cos⁻¹", Acos),
    ("tan⁻¹", Atan),
  ],
  [
    ("ln", Ln),
    ("log", Log),
    ("log₂", Log2),
    ("eˣ", Exp),
    ("√", Sqrt),
    ("∛", Cbrt),
  ],
  [
    ("x²", Square),
    ("x³", Cube),
    ("xʸ", Power),
    ("1/x", Reciprocal),
    ("n!", Factorial),
    ("mod", Modulo),
  ],
  [
    ("(", LeftParen),
    (")", RightParen),
    ("|x|", Abs),
    ("π", Pi),
    ("e", Euler),
    ("Ans", Answer),
  ],
]

// 始终显示最近编辑的末尾。按字形宽度计算可用空间，避免标点较多时提前截断。

///|
fn Frame::tail(
  self : Frame,
  text : String,
  size : Float,
  width : Float,
) -> String {
  if Float::from_int(text.length()) * size <= width {
    return text
  }
  let style = @text.TextStyle::new(font_size=size, weight=700)
  let system = self.window.text_system()
  let limit = (width / size * 5).to_int()
  if text.length() <= limit && system.layout(text, style).width() <= width {
    return text
  }
  let mut lo = (text.length() - limit).max(1)
  let mut hi = text.length()
  while lo < hi {
    let mid = (lo + hi) / 2
    if system.layout("…\{text[mid:]}", style).width() <= width {
      hi = mid
    } else {
      lo = mid + 1
    }
  }
  "…\{text[lo:]}"
}

///|
fn Frame::display(self : Frame, width : Float) -> @ui.Div {
  let view = self.view
  let calc = view.calc
  let p = self.palette
  let s = self.scale
  let inset = s * 19
  let available = width - 2 * inset - 3
  let history = match calc.last() {
    Some((expression, value)) =>
      self.tail("\{expression} = \{value}", 11, available - 44)
    None => ""
  }
  let history_row = @ui.div()
    .w_full()
    .flex_row()
    .justify_between()
    .items_center()
    .font_weight(600)
    .text_color(p.muted)
    .text_size(11)
    .child(calc.angle.label())
    .child(
      @ui.div()
      .opacity(
        0.25 +
        0.75 * presence(self.window, "history.\{view.history_id}", true, 180),
      )
      .child(history),
    )
  let shown = view.shown()
  let size : Float = match shown.length() {
    n if n <= 1 => 48
    n if n <= 7 => 42
    n if n <= 12 => 34
    n if n <= 19 => 26
    _ => 20
  }
  let max_size = if self.landscape() && self.height < 370 {
    size.min(35)
  } else {
    size
  }
  let font = (max_size * s)
    .min(available / Float::from_int(shown.length()) * 1.6)
    .max(17)
  let line = @ui.div()
    .w_full()
    .text_right()
    .overflow_hidden()
    .text_size(font)
    .font_weight(700)
    .child(self.tail(shown, font, available))
  let hint = if calc.error is Some(err) {
    self.error_hint(err.message(), "error.\{view.error_id}")
  } else if calc.preview is Some(value) {
    @ui.div()
    .flex_row()
    .items_center()
    .gap(6)
    .child(@ui.div().text_size(16 * s).text_color(p.muted).child("="))
    .child(@ui.div().text_size(22 * s).font_weight(600).child(value))
  } else {
    @ui.div().text_size(12).text_color(p.muted).child("输入表达式")
  }
  @ui.div()
  .id("display")
  .w_full()
  .flex_1()
  .min_h(0)
  .flex_col()
  .items_end()
  .justify_end()
  .overflow_hidden()
  .whitespace_nowrap()
  .px(inset)
  .py(12 * s)
  .gap(3 * s)
  .rounded(22)
  .bg(p.surface)
  .border(1)
  .border_color(p.line)
  .child(history_row)
  .child(
    roll(line, presence(self.window, "display.\{view.display_id}", true, 180)),
  )
  .child(hint)
}

///|
fn Frame::header(self : Frame) -> @ui.Div {
  let mode = if self.view.scientific { "科学" } else { "标准" }
  @ui.div()
  .id("title")
  .w_full()
  .flex_none()
  .flex_row()
  .items_center()
  .gap(9)
  .h(40 * self.scale)
  .child(@ui.div().text_size(14).font_weight(600).child("计算器"))
  .child(@ui.div().text_size(11).text_color(self.palette.muted).child(mode))
  .child(@ui.div().flex_1())
  .child(self.button("theme", Theme, Ghost, 19, 32, width=34))
}

///|
fn Frame::modes(self : Frame, width : Float) -> @ui.Div {
  let view = self.view
  let small = width < 330
  let h = self.scale * 30
  let f : Float = if small { 11 } else { 13 }
  let tabs = self
    .segments()
    .w(if small { 101 } else { 122 })
    .child(
      self.button(
        "标准",
        SetScientific(false),
        if view.scientific {
          Ghost
        } else {
          Selected
        },
        f,
        h,
      ),
    )
    .child(
      self.button(
        "科学",
        SetScientific(true),
        if view.scientific {
          Selected
        } else {
          Ghost
        },
        f,
        h,
      ),
    )
  @ui.div()
  .id("mode-bar")
  .w_full()
  .flex_none()
  .flex_row()
  .items_center()
  .gap(if small { 3 } else { 7 })
  .child(tabs)
  .child(@ui.div().flex_1())
  .child(self.button("换算", Open, Ghost, f, h + 2, width=3.6 * f))
  .child(
    self.button(
      view.calc.angle.label(),
      Press(ToggleAngle),
      Outlined,
      f,
      h + 2,
      width=4.4 * f,
    ),
  )
  .child(
    self.button(
      "清空历史",
      Press(ClearHistory),
      Ghost,
      f,
      h + 2,
      disabled=view.calc.last() is None,
      width=5 * f,
    ),
  )
}

///|
fn Frame::function_pad(self : Frame, amount : Float, gap : Float) -> @ui.Div {
  let progress = presence(self.window, "functions", self.view.scientific, 180)
  let panel = @ui.div()
    .id("functions")
    .flex_col()
    .w_full()
    .flex_none()
    .p(gap)
    .gap(gap)
    .rounded(20)
    .bg(self.palette.surface)
    .border(1)
    .border_color(self.palette.line)
    .translate(0, -10 * (1 - progress))
    .opacity(0.25 + 0.75 * progress)
  let scale = self.scale.min((self.width / 400.0).clamp(min=0.8, max=1.15))
  for keys in scientific {
    let row = @ui.div().w_full().flex_row().gap(gap * 0.55)
    for spec in keys {
      let (label, key) = spec
      let size : Float = match key {
        Asin | Acos | Atan => 13
        Sqrt | Cbrt | LeftParen | RightParen | Pi => 18
        Reciprocal | Modulo | Abs | Answer => 14
        _ => 15
      }
      row.child(
        self.button(label, Press(key), Ghost, size * scale, 36 * self.scale),
      )
      |> ignore
    }
    panel.child(row) |> ignore
  }
  // 键盘切换时裁剪完整面板，动画期间保持子控件的命中区域和字号。
  @ui.div()
  .w_full()
  .h((192 * self.scale + 2) * amount)
  .flex_none()
  .overflow_hidden()
  .child(panel)
}

///|
fn Frame::landscape(self : Frame) -> Bool {
  self.height < 520 && self.width >= 540
}

///|
fn Frame::body(self : Frame) -> @ui.Div {
  let s = self.scale
  let gap = s * 8
  let pad : Float = if self.width < 360 { 10 } else { 16 }
  let wide = self.landscape()
  let width = if wide { self.width * 0.51 } else { self.width - pad * 2 }
  let amount : Float = self.window.transition(
    "layout",
    if self.view.scientific {
      1
    } else {
      0
    },
    @ui.Transition::new(220).with_easing(EaseInOut),
  )
  let key_height : Float = if wide {
    (self.height - 20 - 4 * gap) / 5
  } else {
    (58 - 12 * amount) * s
  }
  let grid = @ui.div().id("standard").flex_col().gap(gap)
  for keys in standard {
    let row = @ui.div().w_full().flex_row().gap(gap)
    for spec in keys {
      let (label, key) = spec
      let pair : (Tone, Float) = match key {
        Clear => (Danger, 21)
        Equals => (Primary, 26)
        Backspace => (Outlined, 22)
        Percent => (Outlined, 21)
        Add | Subtract | Multiply | Divide => (Outlined, 24)
        _ => (Filled, 23)
      }
      row.child(
        self.button(
          label,
          Press(key),
          pair.0,
          pair.1 * s,
          key_height,
          radius=16 * s,
        ),
      )
      |> ignore
    }
    grid.child(row) |> ignore
  }
  let panel = @ui.div()
    .w(width)
    .flex_col()
    .flex_none()
    .child(self.header())
    .child(self.display(width))
    .child(self.modes(width).my(12 * s))
  if amount > 0 || self.view.scientific {
    panel.child(self.function_pad(amount, gap)) |> ignore
  }
  let body = @ui.div().w(self.width).h(self.height).flex_none()
  if wide {
    body.flex_row().p(10).gap(10).child(panel.h_full()).child(grid.flex_1())
  } else {
    body
    .flex_col()
    .px(pad)
    .pb(16 * s)
    .child(panel.flex_1().min_h(0))
    .child(grid.w_full().flex_none())
  }
}

///|
impl @ui.Render for CalculatorView with fn render(self, window, cx) {
  let (w, h) = window.viewport_size()
  let wide = w >= 540 && h < 520
  let width = w.clamp(min=280, max=if wide { 880 } else { 600 })
  let height = h.max(if wide { 320 } else { 460 })
  let scale = if wide {
    (height / 450.0).min(1.0)
  } else {
    (height / 720.0).min(1.2)
  }
  let frame : Frame = {
    view: self,
    window,
    cx,
    palette: if self.dark {
      dark
    } else {
      light
    },
    width,
    height,
    scale,
  }
  let sheet = @kit.Sheet::new(window, "conversion-sheet", self.open)
  self.sheet = sheet.progress
  if !sheet.visible {
    self.picker = None
  }
  let root = @ui.div()
    .id("calculator")
    .size_full()
    .overflow_hidden()
    .track_focus(self.focus)
    .on_key_down(
      cx.listener((model, event, window, cx) => {
        if model.keyboard(event.keystroke) is Some(command) {
          window.stop_propagation()
          model.perform(command, cx)
        }
      }),
    )
    .bg(frame.palette.canvas)
    .text_color(frame.palette.text)
    .child(
      @ui.div()
      .size_full()
      .flex_col()
      .overflow_scroll(self.body_scroll)
      .child(frame.body().mx_auto()),
    )
  if sheet.visible {
    root.child(frame.overlay(h, sheet)) |> ignore
  }
  root.into_any()
}
