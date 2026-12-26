# Lite Calculator

计算器，带进制、角度和单位换算。

> 本项目用 [Moonbow](https://github.com/xlz-star/moonbow)（mb）框架改写自 [bluebirds37/lite_calculator](https://github.com/bluebirds37/lite_calculator)。原版使用 Rust 和 GPUI，这一版使用 MoonBit。

## 功能

- 标准和科学两种模式，边输入边显示结果，保留计算历史
- 二、八、十、十六进制换算，覆盖无符号 64 位整数
- 角度换算，以及长度、面积、体积、重量、速度、时间、温度的单位换算
- 浅色和深色主题，支持键盘输入

## 运行

先安装 [MoonBit 工具链](https://www.moonbitlang.com/download/)、Node.js 和系统的 C 编译器，然后在仓库根目录执行：

```sh
moon run main
```

项目使用 Moonbow 0.13。装了它的命令行工具 [mb](https://github.com/xlz-star/moonbow/tree/main/cli)（0.14.0 以上）的话，也可以用：

```sh
mb run     # 运行
mb build   # 打包成桌面应用，macOS 上是 _build/macos/release/ 里的 .app
```

目前只在 macOS 上验证过构建、测试和运行。`cmd/` 下有安卓、iOS、鸿蒙的入口代码，但没有配套的原生工程，还不能直接打包。

## 和原版的关系

基于原版的 [af24a2cc](https://github.com/bluebirds37/lite_calculator/tree/af24a2cc3fab29686e1acf3433253ad877cfb11d) 版改写。按键语义、单位和布局沿用原版。表达式引擎、换算逻辑和界面用 MoonBit 重写，并适配了窄窗口和横屏。

这是独立维护的改写版，这一版的问题请提到本仓库，不要打扰原作者。

## 许可证

MIT，与原版相同，原作者的版权声明见 [LICENSE](LICENSE)。依赖的许可证见 [NOTICE](NOTICE)。
