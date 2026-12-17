///|
fn main {
  let app = @ui.App::new()
  if app.text_system().load_system_fonts() == 0 {
    println("Moonbow: 没有找到系统字体，文字不会显示")
  }
  let options = @host.WindowOptions::new(
    title="计算器",
    width=400.0,
    height=720.0,
    background=@app.background,
  )
  @host.run(app, options, @app.mount)
}
