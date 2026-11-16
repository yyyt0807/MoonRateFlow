# MoonRateFlow

MoonRateFlow 将有固定令牌速率或周期变速的算子图编译成可重复运行的计划，验证每条 FIFO 的容量，并提供通用令牌运行时。它适合已知输入输出速率的传感器、信号、边缘推理和固定块数据管道。

A portable MoonBit compiler and runtime for synchronous and cyclo-static dataflow (SDF/CSDF). It derives exact repetition counts, proves fixed-capacity feasibility, and runs typed FIFO pipelines without a host-specific scheduler.

## 快速开始

使用 MoonBit 编译器 v0.10.20 或兼容新版，从本地目录运行：

```sh
moon check --deny-warn
moon test --target all --deny-warn
moon run examples/sensor_fusion
moon run examples/audio_blocks
moon run examples/edge_batches
moon run examples/parallel_plan
```

本地消费者可以把本项目和自己的模块加入同一个 [MoonBit workspace](https://docs.moonbitlang.com/en/latest/toolchain/moon/workspace.html)。在消费者的 `moon.mod` 里写 `import { "local/moonrateflow@0.1.0", }`，在 `moon.pkg` 里写 `import { "local/moonrateflow" @flow, }`。发布前使用临时的 `local` 命名空间。

```moonbit
let draft = @flow.Draft::new()
let source = draft.actor("two at a time")
let sink = draft.actor("three at a time")
ignore(draft.sdf(source, sink, 2, 3, capacity=4))
let graph = draft.freeze()
guard graph.compile() is @flow.Scheduled(plan) else {
  abort("the period is blocked")
}
assert_eq(plan.repetition().cycles(), [3, 2])
assert_eq(plan.peaks(), [4])
let runner : @flow.Machine[Int] = @flow.Machine::new(plan, [[]])
let handlers : Array[@flow.Handler[Int]] = [
  (_, _) => Ok([[1, 2]]),
  (_, _) => Ok([]),
]
assert_eq(runner.run_period(handlers[:]), 5)
```

## 可复用能力

| 场景 | 输入与交付 |
| --- | --- |
| 振动与温度采集 | 把不同频率的读数分批封装为令牌，验证每轮采集和融合次数与缓存峰值。 |
| 音频和流式信号 | 用固定周期描述交替帧长，在一个复用的数据流运行时中组合增益、聚合或外部 DSP 模块。 |
| 边缘推理和工业块处理 | 用延迟令牌表示预热数据；证明现有内存预算是否足够，保留可恢复的 FIFO 状态。 |
| 数据管道规划 | 从生产量、消费量与空位推导事件依赖、运行层次及关键路径，并重放校验调整后的计划。 |

- `Draft` / `Graph`：构建模型、计算平衡、分析反馈区域、分离独立组件。算子、通道 ID 按插入顺序；每个处理函数的输入和输出端口也按通道顺序。
- `compile` / `verify`：编译一轮最小正重复向量，或独立验证给出的计划；返回的阻塞前缀可以重放。
- `tighten` / `fit_budget`：按边缩紧，或在显式搜索预算内证明最小总容量。资源上限耗尽时返回未知；并不宣称所有图都能在短时间内优化到全局最小。
- `Plan` / `EventDag`：峰值、流量和占用剖面；由令牌和空位依赖约束的事件重排。若要求重排后保持原计划内存，先调用 `pin_peaks`。
- `Machine[T]`：有界 FIFO、单步与整轮执行、失败时保留此前队列位置、可恢复检查点。回调为每个输出端口返回一个数组，零产出端口返回空数组；算子外部状态和可变对象由应用管理。

图的速率必须可预知，没有运行时分支选择速率、宽松回压或多生产者/消费者队列。运行时单所有者、同步执行；事件层不等于内置线程池。字节格式面向可信来源的结构化交付，检查结构和预算，不校验发布者。开发说明见 [算法与边界](docs/algorithms.md)、[格式](docs/wire.md) 和 [领域词表](CONTEXT.md)。

`moon run examples/benchmark --target native --release` 对宽汇聚和长周期分别输出编译时间与实际就绪检查数。

## 许可与来源

MIT。实现与样例为本项目独立编写，依赖 MoonBit core（[Apache-2.0](https://github.com/moonbitlang/core/blob/main/LICENSE)）。算法背景参见 [Lee 和 Messerschmitt 的 SDF 静态调度](https://ptolemy.berkeley.edu/publications/papers/87/staticscheduling/) 及 [Bilsen 等人的 CSDF 模型](https://doi.org/10.1109/78.485935)。没有移植其源码或夹具。
