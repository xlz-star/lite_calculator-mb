///|
priv struct Clock {
  mut now : Double
}

///|
priv struct Driver {
  window : @ui.Window
  model : CalculatorView
  clock : Clock
  width : Float
  height : Float
}

///|
fn Driver::new(
  width~ : Float = 400,
  height~ : Float = 720,
  motion~ : Bool = false,
) -> Driver {
  let app = @ui.App::new()
  let clock = Clock::{ now: 0.0, }
  app.set_clock(() => clock.now)
  app.set_reduce_motion(!motion)
  app.text_system().load_system_fonts() |> ignore
  let window = @ui.Window::new(app)
  let model = attach(window, app).read(app)
  let driver = Driver::{ window, model, clock, width, height, }
  driver.draw()
  driver
}

///|
fn Driver::draw(self : Driver, elapsed~ : Double = 0.0) -> Unit {
  self.clock.now += elapsed
  self.window.advance_time() |> ignore
  self.window.render_root(self.width, self.height, 1.0) |> ignore
}

///|
fn Driver::tap(self : Driver, x : Float, y : Float) -> Unit {
  let position : @ui.Point = { x, y, }
  let modifiers = @ui.Modifiers::none()
  self.window.dispatch_mouse_event(Down({ button: Left, position, modifiers, }))
  self.window.dispatch_mouse_event(Up({ button: Left, position, modifiers, }))
  self.draw()
}

///|
fn Driver::key(self : Driver, key : String) -> Unit {
  self.window.dispatch_key_down({
    keystroke: @ui.Keystroke::parse(key),
    is_held: false,
  })
  |> ignore
  self.draw()
}

///|
fn Driver::type_text(self : Driver, text : String) -> Unit {
  for c in text {
    self.key(c.to_string())
  }
}
