// 换算面板位于计算器上层。遮罩和卡片独立命中，仅点击卡片外部时关闭。

///|
let conversion_keys : ReadOnlyArray[ReadOnlyArray[(String, @convert.Key)]] = [
  [
    ("1", Digit('1')),
    ("2", Digit('2')),
    ("3", Digit('3')),
    ("4", Digit('4')),
    ("5", Digit('5')),
    ("6", Digit('6')),
    ("7", Digit('7')),
  ],
  [
    ("8", Digit('8')),
    ("9", Digit('9')),
    ("0", Digit('0')),
    ("A", Digit('A')),
    ("B", Digit('B')),
    ("C", Digit('C')),
    ("D", Digit('D')),
  ],
  [
    ("E", Digit('E')),
    ("F", Digit('F')),
    (".", Dot),
    (":", Colon),
    ("−", Sign),
    ("⌫", Back),
    ("AC", Clear),
  ],
]

///|
fn Frame::sheet_header(self : Frame) -> @ui.Div {
  let c = self.view.converter
  let p = self.palette
  let context = match c.kind {
    BaseInput => "进制 · \{c.base.label()}"
    AngleInput => "角度 · 度分秒 / 弧度"
    UnitInput => "单位 · \{c.category.label()}"
  }
  @ui.div()
  .w_full()
  .flex_row()
  .items_center()
  .justify_between()
  .child(
    @ui.div()
    .flex_col()
    .gap(1)
    .child(
      @ui.div()
      .flex_row()
      .gap(8)
      .items_center()
      .text_size(19 * self.scale)
      .font_weight(700)
      .child(@ui.div().size(8).rounded(4).bg(p.primary))
      .child("换算"),
    )
    .child(@ui.div().text_size(11).text_color(p.muted).child(context)),
  )
  .child(self.button("完成", Close, Outlined, 13, 34 * self.scale, width=60))
}

///|
fn Frame::sheet_tabs(self : Frame) -> @ui.Div {
  let row = self.segments().id("kinds").w_full()
  for kind in @convert.kinds {
    let tone : Tone = if self.view.converter.kind == kind {
      Selected
    } else {
      Ghost
    }
    row.child(
      self.button(
        kind.label(),
        Convert(SelectKind(kind)),
        tone,
        13,
        30 * self.scale,
      ),
    )
    |> ignore
  }
  row
}

///|
fn Frame::base_tabs(self : Frame) -> @ui.Div {
  let row = @ui.div().w_full().flex_row().gap(5)
  for base in @convert.bases {
    let tone : Tone = if self.view.converter.base == base {
      Primary
    } else {
      Outlined
    }
    row.child(
      self.button(
        base.label(),
        Convert(SelectBase(base)),
        tone,
        13,
        32 * self.scale,
      ),
    )
    |> ignore
  }
  row
}

///|
fn Frame::unit_side(self : Frame, side : @convert.Side) -> @ui.Div {
  let c = self.view.converter
  let (caption, unit) = if side is Source {
    ("从", c.from_unit)
  } else {
    ("到", c.to_unit)
  }
  let selected = self.view.picker == Some(side)
  let tone : Tone = if selected { Primary } else { Filled }
  let arrow = if selected { "▴" } else { "▾" }
  @ui.div()
  .id(caption)
  .flex_1()
  .min_w(0)
  .flex_col()
  .gap(4)
  .child(
    @ui.div().pl(4).text_size(11).text_color(self.palette.muted).child(caption),
  )
  .child(
    @ui.div()
    .flex_row()
    .w_full()
    .child(
      self.button(
        "\{unit}   \{arrow}",
        Picker(side),
        tone,
        17 * self.scale,
        46 * self.scale,
        radius=13,
      ),
    ),
  )
}

///|
fn Frame::unit_picker(self : Frame, side : @convert.Side) -> @ui.Div {
  let c = self.view.converter
  let (caption, current) = if side is Source {
    ("起始单位", c.from_unit)
  } else {
    ("目标单位", c.to_unit)
  }
  let p = self.palette
  let grid = @ui.div()
    .id("picker")
    .w_full()
    .flex_col()
    .gap(4)
    .rounded(14)
    .border(1)
    .border_color(p.line)
    .p(7 * self.scale)
    .child(@ui.div().text_size(11).text_color(p.muted).child(caption))
  for chunk in c.category.units().chunks(4) {
    let row = @ui.div().w_full().flex_row().gap(4)
    for unit in chunk {
      let tone : Tone = if unit.label == current { Primary } else { Filled }
      row.child(
        self.button(
          unit.label,
          Convert(SelectUnit(side, unit.label)),
          tone,
          13,
          30 * self.scale,
          radius=9,
        ),
      )
      |> ignore
    }
    for i = chunk.length(); i < 4; i = i + 1 {
      row.child(@ui.div().flex_1()) |> ignore
    }
    grid.child(row) |> ignore
  }
  roll(grid, presence(self.window, "picker.\{self.view.picker_id}", true, 180))
}

///|
fn Frame::unit_controls(self : Frame) -> @ui.Div {
  let c = self.view.converter
  let row = @ui.div().w_full().flex_row().gap(3)
  let font : Float = if self.width < 345 { 11 } else { 12 }
  for category in @convert.categories {
    let tone : Tone = if category == c.category { Primary } else { Filled }
    row.child(
      self.button(
        category.label(),
        Convert(SelectCategory(category)),
        tone,
        font,
        31 * self.scale,
        radius=9,
      ),
    )
    |> ignore
  }
  let block = @ui.div()
    .w_full()
    .flex_col()
    .gap(8 * self.scale)
    .child(row)
    .child(
      @ui.div()
      .w_full()
      .flex_row()
      .items_end()
      .gap(8)
      .child(self.unit_side(Source))
      .child(
        self.button("⇄", Convert(Swap), Ghost, 20, 46 * self.scale, width=40),
      )
      .child(self.unit_side(Target)),
    )
  if self.view.picker is Some(side) {
    block.child(self.unit_picker(side)) |> ignore
  }
  block
}

///|
fn Frame::sheet_column_width(self : Frame) -> Float {
  let total = self.width - 18 - 24 * self.scale
  if self.landscape() {
    (total - 12) / 2
  } else {
    total
  }
}

///|
fn Frame::entry(self : Frame) -> @ui.Div {
  let c = self.view.converter
  let hint = match c.kind {
    AngleInput => "十进制度，或 度:分:秒"
    BaseInput => "按 \{c.base.label()} 输入整数"
    UnitInput => "\{c.from_unit} → \{c.to_unit}"
  }
  let text = if c.buffer.is_empty() { "0" } else { c.buffer }
  let width = self.sheet_column_width()
  let stacked = Float::from_int(text.length()) * 12 > width - 122
  let font = (self.scale * 26)
    .min(
      (width - (if stacked { 2 } else { 120 })) /
      Float::from_int(text.length()) *
      1.48,
    )
    .max(10)
  let number = @ui.div()
    .text_size(font)
    .font_weight(700)
    .text_right()
    .whitespace_nowrap()
    .child(text)
  let t = presence(self.window, "entry.\{self.view.conversion_id}", true, 180)
  let row = @ui.div()
    .w_full()
    .min_h(42 * self.scale)
    .justify_between()
    .items_end()
  if stacked {
    row.flex_col() |> ignore
  } else {
    row.flex_row() |> ignore
  }
  row
  .child(@ui.div().text_color(self.palette.muted).text_size(11).child(hint))
  .child(roll(number, t))
}

///|
fn Frame::result_line(
  self : Frame,
  index : Int32,
  label : String,
  value : String,
) -> @ui.Div {
  let times = self.view.conversion_id
  let t = presence(
    self.window,
    "result.\{times}.\{index}",
    true,
    150,
    delay=26.0 * index.to_double(),
  )
  let prominent = self.view.converter.kind is UnitInput && index == 0
  let max_font : Float = if prominent {
    19
  } else if value.length() > 18 {
    13
  } else {
    15
  }
  let line = @ui.div()
    .flex_col()
    .items_end()
    .text_right()
    .font_weight(600)
    .whitespace_nowrap()
  let split = label == "二进制" && value.length() > 32
  let len = if split { 32 } else { value.length() }
  let size = ((self.sheet_column_width() - 56) / Float::from_int(len) * 1.48).clamp(
    min=8,
    max=max_font * self.scale,
  )
  line.text_size(size) |> ignore
  if split {
    let start = value.length() - 32
    line.child(value[:start].to_owned()).child(value[start:].to_owned())
    |> ignore
  } else {
    line.child(value) |> ignore
  }
  let row = @ui.div()
    .w_full()
    .flex_row()
    .items_center()
    .justify_between()
    .child(@ui.div().text_color(self.palette.muted).text_size(11).child(label))
    .child(line)
  roll(row, t)
}

///|
fn Frame::results(self : Frame) -> @ui.Div {
  let c = self.view.converter
  let height : Float = match c.kind {
    BaseInput => 132
    AngleInput => 103
    UnitInput => 56
  }
  let block = @ui.div()
    .w_full()
    .min_h(height * self.scale)
    .flex_col()
    .items_end()
    .justify_center()
    .gap(5 * self.scale)
  match c.output {
    Empty =>
      block.child(
        @ui.div()
        .text_size(12)
        .text_color(self.palette.muted)
        .child("输入数值"),
      )
    InvalidInput(error) =>
      block.child(
        self.error_hint(error.message(), "invalid.\{self.view.conversion_id}"),
      )
    Rows(rows) => {
      for index, row in rows {
        block.child(self.result_line(index, row.0, row.1)) |> ignore
      }
      block
    }
  }
}

///|
fn Frame::conversion_pad(self : Frame) -> @ui.Div {
  let pad = @ui.div()
    .id("conversion-pad")
    .w_full()
    .flex_col()
    .gap(7 * self.scale)
  for keys in conversion_keys {
    let row = @ui.div()
      .w_full()
      .flex_row()
      .gap(if self.sheet_column_width() < 315 { 4 } else { 6 })
    for spec in keys {
      let (label, key) = spec
      let tone : Tone = match key {
        Clear => Danger
        Back => Outlined
        _ => Filled
      }
      let size : Float = if key is Back {
        18
      } else if key is Clear {
        13
      } else {
        15
      }
      row.child(
        self.button(
          label,
          Convert(Input(key)),
          tone,
          size,
          44 * self.scale,
          disabled=!self.view.converter.enabled(key),
          radius=13,
        ),
      )
      |> ignore
    }
    pad.child(row) |> ignore
  }
  pad
}

///|
fn Frame::overlay(
  self : Frame,
  viewport_h : Float,
  sheet : @kit.Sheet,
) -> @ui.Div {
  let p = self.palette
  let t = self.view.sheet
  let s = self.scale
  let backdrop = @ui.div()
    .backdrop_blur(4 * t)
    .bg(
      @scene.linear_gradient(
        180,
        @scene.linear_color_stop(p.canvas.opacity(0.60), 0),
        @scene.linear_color_stop(p.canvas.opacity(0.90), 1),
      ),
    )
  let content = @ui.div()
    .flex_none()
    .w_full()
    .flex_col()
    .gap(8 * s)
    .p(12 * s)
    .child(
      @ui.div().self_center().w(40).h(4).rounded(2).bg(p.text.opacity(0.2)),
    )
    .child(self.sheet_header())
    .child(self.sheet_tabs())
  let controls = if self.landscape() {
    @ui.div().flex_1().min_w(0).flex_col().gap(8 * s)
  } else {
    content
  }
  match self.view.converter.kind {
    BaseInput => controls.child(self.base_tabs()) |> ignore
    UnitInput => controls.child(self.unit_controls()) |> ignore
    AngleInput => ()
  }
  if self.landscape() {
    let input = @ui.div()
      .flex_1()
      .min_w(0)
      .flex_col()
      .justify_end()
      .gap(8 * s)
      .child(self.entry())
      .child(self.conversion_pad())
    content.child(
      @ui.div()
      .w_full()
      .flex_row()
      .gap(12)
      .child(controls.child(self.results()))
      .child(input),
    )
    |> ignore
  } else {
    content
    .child(self.entry())
    .child(self.results())
    .child(self.conversion_pad())
    |> ignore
  }
  content.child(
    @ui.div()
    .text_size(10)
    .text_color(p.muted)
    .text_center()
    .child("Esc 逐层关闭 · 点击空白处收起"),
  )
  |> ignore
  let card = @ui.div()
    .id("sheet")
    .w(self.width.min(self.window.viewport_size().0) - 16)
    .max_h((viewport_h - 24).max(1))
    .flex_none()
    .flex_col()
    .rounded(26)
    .overflow_hidden()
    .border(1)
    .border_color(p.line)
    .bg(
      @scene.linear_gradient(
        155,
        @scene.linear_color_stop(p.canvas.opacity(0.97), 0),
        @scene.linear_color_stop(p.canvas.opacity(0.91), 1),
      ),
    )
    .shadow(@scene.rgba(0x00000036U), offset_y=10, blur=32, spread=-3)
    .child(
      @ui.div()
      .w_full()
      .flex_col()
      .min_h(0)
      .overflow_scroll(self.view.sheet_scroll)
      .child(content.min_w(262)),
    )
  sheet.render(
    card,
    self.cx.handler((model, _, cx) => if model.open { model.perform(Close, cx) }),
    backdrop~,
    inset=8,
  )
}
