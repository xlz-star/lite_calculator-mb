// 单位、默认组合和系数沿用 bluebirds37/lite_calculator@af24a2cc（MIT，见 LICENSE）。使用美制液量加仑和液量盎司。

///|
#derive(Eq)
pub(all) enum Category {
  Length
  Area
  Volume
  Mass
  Speed
  Time
  Temperature
}

///|
pub let categories : ReadOnlyArray[Category] = [
  Length,
  Area,
  Volume,
  Mass,
  Speed,
  Time,
  Temperature,
]

///|
pub fn Category::label(self : Category) -> String {
  match self {
    Length => "长度"
    Area => "面积"
    Volume => "体积"
    Mass => "重量"
    Speed => "速度"
    Time => "时间"
    Temperature => "温度"
  }
}

///|
fn Category::defaults(self : Category) -> (String, String) {
  match self {
    Length => ("km", "mi")
    Area => ("m²", "ft²")
    Volume => ("L", "gal")
    Mass => ("kg", "lb")
    Speed => ("km/h", "mph")
    Time => ("min", "s")
    Temperature => ("°C", "°F")
  }
}

///|
/// 系数相对于该类别的基准单位。温度换算时只表示刻度大小，不含零点偏移。
pub struct Measure {
  label : String
  factor : Double
  priv zero : Double
}

///|
fn unit(label : String, factor : Double, zero~ : Double = 0.0) -> Measure {
  { label, factor, zero, }
}

///|
let lengths : ReadOnlyArray[Measure] = [
  unit("mm", 0.001),
  unit("cm", 0.01),
  unit("m", 1),
  unit("km", 1000),
  unit("in", 0.0254),
  unit("ft", 0.3048),
  unit("yd", 0.9144),
  unit("mi", 1609.344),
]

///|
let areas : ReadOnlyArray[Measure] = [
  unit("cm²", 0.0001),
  unit("m²", 1),
  unit("km²", 1000000),
  unit("ha", 10000),
  unit("acre", 4046.8564224),
  unit("in²", 0.00064516),
  unit("ft²", 0.09290304),
]

///|
let volumes : ReadOnlyArray[Measure] = [
  unit("ml", 0.001),
  unit("L", 1),
  unit("m³", 1000),
  unit("gal", 3.785411784),
  unit("fl oz", 0.0295735295625),
  unit("ft³", 28.316846592),
]

///|
let masses : ReadOnlyArray[Measure] = [
  unit("g", 0.001),
  unit("kg", 1),
  unit("t", 1000),
  unit("lb", 0.45359237),
  unit("oz", 0.028349523125),
]

///|
let speeds : ReadOnlyArray[Measure] = [
  unit("m/s", 1),
  unit("km/h", 1.0 / 3.6),
  unit("mph", 0.44704),
  unit("kn", 1852.0 / 3600.0),
  unit("ft/s", 0.3048),
]

///|
let times : ReadOnlyArray[Measure] = [
  unit("ms", 0.001),
  unit("s", 1),
  unit("min", 60),
  unit("h", 3600),
  unit("day", 86400),
  unit("week", 604800),
]

///|
let temperatures : ReadOnlyArray[Measure] = [
  unit("°C", 1),
  unit("°F", 5.0 / 9.0, zero=32),
  unit("K", 1, zero=273.15),
]

///|
pub fn Category::units(self : Category) -> ReadOnlyArray[Measure] {
  match self {
    Length => lengths
    Area => areas
    Volume => volumes
    Mass => masses
    Speed => speeds
    Time => times
    Temperature => temperatures
  }
}

///|
fn Category::lookup(self : Category, label : String) -> Measure? {
  self.units().iter().find_first(unit => unit.label == label)
}

///|
/// 在同一量纲的两个指定单位之间转换。
pub fn Category::convert(
  self : Category,
  value : Double,
  from~ : String,
  to~ : String,
) -> Double raise @engine.CalcError {
  guard self.lookup(from) is Some(source) && self.lookup(to) is Some(target) else {
    raise @engine.Invalid
  }
  let converted = if from == to {
    value
  } else {
    (value - source.zero) * (source.factor / target.factor) + target.zero
  }
  guard converted.is_finite() else { raise @engine.Range }
  converted
}
