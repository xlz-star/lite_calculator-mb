// 动画时长沿用 lite_calculator@af24a2cc。由 Moonbow Presence 处理反向播放、减少动态效果与帧调度。

///|
fn presence(
  window : @ui.Window,
  id : String,
  visible : Bool,
  duration : Double,
  delay~ : Double = 0.0,
) -> Float {
  @ui.Presence::new(id, visible)
  .with_transition(
    @ui.Transition::new(duration)
    .with_easing(Custom(@ui.ease_out_cubic))
    .with_delay(delay),
  )
  .sample(window).progress
}

///|
fn roll(element : @ui.Div, progress : Float) -> @ui.Div {
  element.translate(0.0, 8.0 * (1.0 - progress)).opacity(0.25 + 0.75 * progress)
}

///|
fn shake_offset(progress : Float) -> Float {
  let p = progress.clamp(min=0.0, max=1.0)
  5.0 * (1.0 - p) * @math.sinf(7.85398163 * p)
}

///|
fn Frame::error_hint(self : Frame, message : String, id : String) -> @ui.Div {
  let progress = presence(self.window, id, true, 260)
  @ui.div()
  .text_size((self.scale * 13).max(11))
  .font_weight(600)
  .text_color(self.palette.error_text)
  .translate(shake_offset(progress), 0.0)
  .child(message)
}
