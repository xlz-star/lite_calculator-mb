///|
priv struct Palette {
  canvas : @scene.Rgba
  surface : @scene.Rgba
  keycap : @scene.Rgba
  outlined : @scene.Rgba
  selected : @scene.Rgba
  line : @scene.Rgba
  text : @scene.Rgba
  muted : @scene.Rgba
  primary : @scene.Rgba
  on_primary : @scene.Rgba
  danger : @scene.Rgba
  on_danger : @scene.Rgba
  error_text : @scene.Rgba
  hover : @scene.Rgba
  pressed : @scene.Rgba
}

///|
pub let background : @scene.Rgba = @scene.rgb(0xFFFFFFU)

///|
let light : Palette = {
  canvas: background,
  surface: @scene.rgb(0xF5F5F5U),
  keycap: @scene.rgb(0xE5E5E5U),
  outlined: background,
  selected: @scene.rgb(0xD4D4D4U),
  line: @scene.rgb(0xE5E5E5U),
  text: @scene.rgb(0x0A0A0AU),
  muted: @scene.rgb(0x696969U),
  primary: @scene.rgb(0x171717U),
  on_primary: @scene.rgb(0xFAFAFAU),
  danger: @scene.rgb(0xFCDADAU),
  on_danger: @scene.rgb(0xEF4444U),
  error_text: @scene.rgb(0xBF2626U),
  hover: @scene.rgb(0xDADADAU),
  pressed: @scene.rgb(0xCACACAU),
}

///|
let dark : Palette = {
  canvas: @scene.rgb(0x0A0A0AU),
  surface: @scene.rgb(0x262626U),
  keycap: @scene.rgb(0x262626U),
  outlined: @scene.rgb(0x151515U),
  selected: @scene.rgb(0x212121U),
  line: @scene.rgb(0x2F2F2FU),
  text: @scene.rgb(0xFAFAFAU),
  muted: @scene.rgb(0xA3A3A3U),
  primary: @scene.rgb(0xFAFAFAU),
  on_primary: @scene.rgb(0x171717U),
  danger: @scene.rgb(0x3A1F1FU),
  on_danger: @scene.rgb(0xF87171U),
  error_text: @scene.rgb(0xF87171U),
  hover: @scene.rgb(0x383838U),
  pressed: @scene.rgb(0x484848U),
}

///|
priv struct Frame {
  view : CalculatorView
  window : @ui.Window
  cx : @ui.Context[CalculatorView]
  palette : Palette
  scale : Float
  width : Float
  height : Float
}

///|
priv enum Tone {
  Filled
  Outlined
  Ghost
  Primary
  Danger
  Selected
}

// 控件用路径绘制，避免字体缺少退格、月亮或交换图标。

///|
let moon_icon : String =
  #|<svg viewBox="0 0 24 24"><path d="M20 15.4A9.1 9.1 0 0 1 8.6 4a9 9 0 1 0 11.4 11.4Z"/></svg>

///|
let sun_icon : String =
  #|<svg viewBox="0 0 24 24" stroke="black" stroke-width="2" stroke-linecap="round" fill="none"><circle cx="12" cy="12" r="4"/><path d="M12 2v2M12 20v2M2 12h2M20 12h2M5 5l1.5 1.5M17.5 17.5L19 19M5 19l1.5-1.5M17.5 6.5L19 5"/></svg>

///|
let erase_icon : String =
  #|<svg viewBox="0 0 24 24" stroke="black" stroke-width="1.9" stroke-linecap="round" fill="none" stroke-linejoin="round"><path d="M2 12l6-8h14v16H8zM11 9l6 6M11 15l6-6"/></svg>

///|
let swap_icon : String =
  #|<svg viewBox="0 0 24 24" stroke="black" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" fill="none"><path d="M3 8h18l-5-5M21 16H3l5 5"/></svg>

///|
fn Frame::hint(
  self : Frame,
  tile : @ui.Div,
  command : Command,
  height : Float,
) -> Unit {
  let text = match command {
    Theme => "切换深色 / 浅色主题"
    Open => "进制 / 角度 / 单位换算"
    Press(ToggleAngle) => "切换角度制 / 弧度制"
    Close => "关闭换算面板 (Esc)"
    Convert(Swap) => "交换单位"
    _ => return
  }
  tile.on_hover(
    self.cx.listener((model, over, _, cx) => {
      if over {
        model.dismiss_hint()
        model.pending_hint = Some(
          (
            command,
            cx.after(500, (model, cx) => {
              model.pending_hint = None
              model.visible_hint = Some(command)
              cx.notify()
            }),
          ),
        )
      } else if model.visible_hint == Some(command) ||
        (model.pending_hint is Some((pending, _)) && pending == command) {
        model.dismiss_hint()
        cx.notify()
      }
    }),
  )
  |> ignore
  if self.view.visible_hint == Some(command) {
    let bubble = @ui.div()
      .absolute()
      .right(0)
      .top(height + 4)
      .rounded(7)
      .px(9)
      .py(5)
      .text_size(11)
      .font_weight(500)
      .whitespace_nowrap()
      .bg(self.palette.text)
      .text_color(self.palette.canvas)
      .shadow_md()
      .child(text)
    tile.child(@ui.deferred(bubble)) |> ignore
  }
}

///|
fn Frame::button(
  self : Frame,
  label : String,
  command : Command,
  tone : Tone,
  size : Float,
  height : Float,
  disabled~ : Bool = false,
  radius~ : Float = 11,
  width? : Float,
) -> @ui.Div {
  let p = self.palette
  let (bg, fg) = match tone {
    Primary => (p.primary, p.on_primary)
    Danger => (p.danger, p.on_danger)
    Filled => (p.keycap, p.primary)
    Selected => (p.selected, p.primary)
    Outlined => (p.outlined, p.text)
    Ghost => (@scene.transparent, p.text)
  }
  let view = self.view
  let tile = @ui.div()
    .id(label)
    .min_w(0)
    .h(height)
    .flex_row()
    .items_center()
    .justify_center()
    .rounded(radius)
    .bg(bg)
    .whitespace_nowrap()
    .text_size(size)
    .font_weight(600)
    .text_color(fg)
  if width is Some(w) {
    tile.flex_none().w(w) |> ignore
  } else {
    tile.flex_1() |> ignore
  }
  if tone is Outlined {
    tile.border(1).border_color(p.line) |> ignore
  }
  let icon = match command {
    Theme => Some(if view.dark { sun_icon } else { moon_icon })
    Press(Backspace) | Convert(Input(Back)) => Some(erase_icon)
    Convert(Swap) => Some(swap_icon)
    _ => None
  }
  if icon is Some(path) {
    tile.child(@ui.svg(path).size(size).text_color(fg)) |> ignore
  } else if command is Press(Exp) {
    tile
    .child("e")
    .child(@ui.div().text_size(size * 0.7).translate(0, -size * 0.3).child("x"))
    |> ignore
  } else {
    tile.child(label) |> ignore
  }
  if disabled {
    return tile.opacity(0.36)
  }
  if view.flashed == Some(command) {
    let t = presence(self.window, "flash.\{view.press_id}", true, 220)
    tile.opacity(0.58 + 0.42 * t) |> ignore
  }
  let strong = tone is (Danger | Primary)
  let hover = if strong { bg.opacity(0.88) } else { p.hover }
  let pressed = if strong { bg.opacity(0.72) } else { p.pressed }
  let panel = command is (Close | Picker(_) | Convert(_))
  if panel == view.open && (panel || view.sheet == 0) {
    self.hint(tile, command, height)
  }
  tile
  .cursor_pointer()
  .hover(style => style.bg(hover))
  .active(style => style.bg(pressed))
  .on_click(
    self.cx.listener((model, _, window, cx) => {
      // 退出动画期间面板仍遮挡计算器，两层都不响应点击。
      if (panel && model.open) || (!panel && !model.open && model.sheet == 0) {
        model.focus.focus(window)
        model.perform(command, cx)
      }
    }),
  )
}

///|
fn Frame::segments(self : Frame) -> @ui.Div {
  @ui.div()
  .flex_row()
  .items_center()
  .gap(4)
  .p(4)
  .rounded(14)
  .bg(self.palette.surface)
  .border(1)
  .border_color(self.palette.line)
}
