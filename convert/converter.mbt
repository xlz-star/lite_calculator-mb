// 用 MoonBit 移植 bluebirds37/lite_calculator@af24a2cc 的换算面板（MIT，见 LICENSE）。

///|
#derive(Eq)
pub(all) enum Base {
  Bin
  Oct
  Dec
  Hex
}

///|
pub let bases : ReadOnlyArray[Base] = [Bin, Oct, Dec, Hex]

///|
pub fn Base::label(self : Base) -> String {
  match self {
    Bin => "BIN"
    Oct => "OCT"
    Dec => "DEC"
    Hex => "HEX"
  }
}

///|
fn Base::radix(self : Base) -> Int32 {
  match self {
    Bin => 2
    Oct => 8
    Dec => 10
    Hex => 16
  }
}

///|
pub fn Base::accepts(self : Base, c : Char) -> Bool {
  c.is_ascii_hexdigit() && c.is_digit(self.radix().reinterpret_as_uint())
}

///|
/// 不接受符号、分隔符和前缀。全程使用整数，覆盖无符号 64 位的全部范围。
pub fn Base::parse(
  self : Base,
  input : String,
) -> UInt64 raise @engine.CalcError {
  guard !input.is_empty() && input.all(c => self.accepts(c)) else {
    raise @engine.Invalid
  }
  @string.parse_uint64(input[:], radix=self.radix()) catch {
    _ => raise @engine.Range
  }
}

///|
#derive(Eq)
pub(all) enum Kind {
  BaseInput
  AngleInput
  UnitInput
}

///|
pub let kinds : ReadOnlyArray[Kind] = [BaseInput, AngleInput, UnitInput]

///|
pub fn Kind::label(self : Kind) -> String {
  match self {
    BaseInput => "进制"
    AngleInput => "角度"
    UnitInput => "单位"
  }
}

///|
#derive(Eq)
pub(all) enum Key {
  Digit(Char)
  Dot
  Colon
  Sign
  Back
  Clear
}

///|
#derive(Eq)
pub(all) enum Side {
  Source
  Target
}

///|
#derive(Eq)
pub(all) enum Action {
  SelectKind(Kind)
  SelectBase(Base)
  SelectCategory(Category)
  SelectUnit(Side, String)
  Swap
  Input(Key)
}

///|
pub(all) enum Conversion {
  Empty
  InvalidInput(@engine.CalcError)
  Rows(Array[(String, String)])
}

///|
pub struct Converter {
  mut kind : Kind
  mut base : Base
  mut category : Category
  mut from_unit : String
  mut to_unit : String
  mut buffer : String
  mut output : Conversion
}

///|
pub fn Converter::new() -> Converter {
  let (from_unit, to_unit) = Length.defaults()
  {
    kind: BaseInput,
    base: Dec,
    category: Length,
    from_unit,
    to_unit,
    buffer: "",
    output: Empty,
  }
}

///|
pub fn Converter::enabled(self : Converter, key : Key) -> Bool {
  match key {
    Digit(c) =>
      if self.kind is BaseInput {
        self.base.accepts(c)
      } else {
        c.is_ascii_digit()
      }
    Sign | Dot => self.kind != BaseInput
    Colon => self.kind == AngleInput
    Back | Clear => true
  }
}

///|
fn Converter::edit(self : Converter, key : Key) -> String {
  let text = self.buffer
  if !self.enabled(key) {
    return text
  }
  match key {
    Clear => ""
    Back =>
      if text.is_empty() {
        text
      } else {
        text[:text.length() - 1].to_owned()
      }
    Sign if text.has_prefix("-") => text[1:].to_owned()
    _ if text.length() >= 24 => text
    Sign => "-" + text
    Dot => if text.contains(".") { text } else { text + "." }
    Colon =>
      if text.is_empty() ||
        text == "-" ||
        text.has_suffix(":") ||
        text.find(":") != text.rev_find(":") {
        text
      } else {
        text + ":"
      }
    Digit(c) => text + c.to_ascii_uppercase().to_string()
  }
}

///|
fn Converter::rows(
  self : Converter,
) -> Array[(String, String)] raise @engine.CalcError {
  match self.kind {
    BaseInput => {
      let value = self.base.parse(self.buffer)
      let width = (64 - value.clz()).max(1)
      [
        ("十进制", value.to_string()),
        ("十六进制", value.to_string(radix=16).to_upper()),
        ("八进制", value.to_string(radix=8)),
        ("二进制", value.to_string(radix=2)),
        ("位宽", "\{width} bit"),
      ]
    }
    AngleInput => {
      let deg = parse_angle(self.buffer)
      [
        ("十进制度", @engine.format_value(deg)),
        ("度分秒", dms(deg)),
        ("弧度", @engine.format_value(deg * @math.PI / 180.0)),
        ("百分度", @engine.format_value(deg * 400.0 / 360.0)),
      ]
    }
    UnitInput => {
      let from = self.from_unit
      let to = self.to_unit
      let converted = self.category.convert(decimal(self.buffer[:]), from~, to~)
      let rows = [("换算结果", "\{@engine.format_value(converted)} \{to}")]
      if self.category != Temperature {
        let ratio = @engine.format_value(self.category.convert(1, from~, to~))
        rows.push(("倍率", "1 \{from} = \{ratio} \{to}"))
      }
      rows
    }
  }
}

///|
/// 切换换算上下文或编辑输入。只有可见结果发生变化才返回 true，避免重复播放动画。
pub fn Converter::apply(self : Converter, action : Action) -> Bool {
  match action {
    SelectKind(kind) => {
      if self.kind == kind {
        return false
      }
      self.kind = kind
      self.buffer = ""
    }
    SelectBase(base) => {
      if self.base == base {
        return false
      }
      self.base = base
      self.buffer = ""
    }
    SelectCategory(category) => {
      if self.category == category {
        return false
      }
      self.category = category
      let (source, target) = category.defaults()
      self.from_unit = source
      self.to_unit = target
      self.buffer = ""
    }
    SelectUnit(side, unit) => {
      if self.category.lookup(unit) is None {
        return false
      }
      if side is Source {
        if self.from_unit == unit {
          return false
        }
        self.from_unit = unit
      } else {
        if self.to_unit == unit {
          return false
        }
        self.to_unit = unit
      }
    }
    Swap => {
      if self.from_unit == self.to_unit {
        return false
      }
      let first = self.from_unit
      self.from_unit = self.to_unit
      self.to_unit = first
    }
    Input(key) => {
      let next = self.edit(key)
      if next == self.buffer {
        return false
      }
      self.buffer = next
    }
  }
  self.output = if self.buffer.is_empty() {
    Empty
  } else {
    Rows(self.rows()) catch {
      e => InvalidInput(e)
    }
  }
  true
}
