# MoonRateFlow

MoonRateFlow 将有固定令牌速率或周期变速的算子图编译成可重复运行的计划，验证每条 FIFO 的容量，并提供通用令牌运行时。它适合已知输入输出速率的传感器、信号、边缘推理和固定块数据管道。

A portable MoonBit compiler and runtime for synchronous and cyclo-static dataflow (SDF/CSDF). It derives exact repetition counts, proves fixed-capacity feasibility, and runs typed FIFO pipelines without a host-specific scheduler.

## 快速开始

在已有 MoonBit 工程中安装 [MoonRateFlow 0.1.0](https://mooncakes.io/docs/yyyt0807/moonrateflow@0.1.0)，然后在消费包的 `moon.pkg` 中导入 `import { "yyyt0807/moonrateflow" @flow, }`。

```sh
moon add yyyt0807/moonrateflow@0.1.0
```

使用 MoonBit 编译器 v1.0.0-rc1 或兼容新版，从本地目录运行：

```sh
moon check --deny-warn
moon test --target all --deny-warn
moon run examples/sensor_fusion
moon run examples/audio_blocks
moon run examples/edge_batches
moon run examples/parallel_plan
```

下面的示例展示了每次生产两个样本、每次消费三个样本时，一个周期如何在四个缓冲槽内完成。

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

## 十二月核心扩展

数据流状态分叉与原子批次执行。sample 产生令牌后，consume 拒绝批次，原机的队列、游标和周期不变；修正回调后重试，一次提交完整周期。fork 用显式复制器隔离可变令牌。

入口为 Machine::fork、Machine::run_atomic。实现边界、复杂度和相关项目差异见 [本期交付说明](docs/december-2026.md)。

[SignalKit](https://mooncakes.io/docs/cn-wn/moonsignalkit) 提供信号算法，core/async 提供异步运行能力。这里的独立契约是 SDF/CSDF 精确平衡、容量证明与固定计划的有界 FIFO 执行。

    moon run examples/transactional_pipeline --target wasm-gc --deny-warn

Windows 可用 ./tools/windows/moon.ps1 替换 moon，首次构建适配器需要 MSVC Build Tools。该工具只归一化官方子工具的 Windows 扩展路径。源码、NOTICE 和 Apache-2.0 许可证在 tools/windows，复用来源为本地 MoonArgue（经 MoonUriTemplate/MoonTUF）。核心与合成测试仍为本项目 MIT 实现。

## 周期计划的部署与恢复

[项目定义与交付合同](docs/delivery-contract.md) 约定完整周期、容量可行性、令牌执行及失败恢复。本期增加 EventDag::schedule_timed、verify_timing 和 TimedPlan：输入事件耗时与有限工作槽，生成安排并独立拒绝前驱未完成、重复/缺失事件、时长错误和工作槽重叠。

    moon run examples/timed_pipeline --deny-warn

proven_optimal 仅表示达到给定 EventDag 的工期下界，模型 deadline 不是真实硬实时保证。时间制品不允许并发使用同一个 Machine。fork/run_atomic 新增显式 max_tokens，复制前检查，分叉直接复制已验证的 phase/队列，避免重放历史前缀。外部 I/O 和回调捕获状态不参与自动回滚。

用 `schedule_priority` 优先安排剩余路径较长的事件。已知截止时间时，`fit_deadline` 逐个试探工作槽数并返回可用计划、下界证明的不可行或未确定。用 `slack` 检查保持槽内顺序时每个事件的启动余量。三个独立任务耗时为 3、2、4，两个槽按编号调度需要 6 个时间单位，优先调度用 5 个达到下界。

部署到固定宽度缓冲时，`buffer_layout` 把每条 FIFO 的峰值换算为带对齐的字节偏移及总量。调整执行顺序时，`checkpoint().resume_on` 在核对模型和每个算子的已执行次数后恢复新计划。示例 `parallel_plan` 在两个源完成后交换它们的顺序，随后只执行合并和输出，最终得到 5。示例 `edge_batches` 演示保存与读取二进制断点。

[源码仓库](https://github.com/yyyt0807/MoonRateFlow)提供两项独立复核。运行 `python tools/verify_package.py` 检查本地 ZIP 和四后端消费工程。按[独立应用验证](docs/workloads.md)准备两份固定样本，可重放 911 次执行的 MP3 模型，逐项核对真实用电读数的 3,289 个小时值、137 个整窗和结尾余量。外部输入和宿主工具不进入模块包。[CI 运行记录](https://github.com/yyyt0807/MoonRateFlow/actions)与[版本归档](https://github.com/yyyt0807/MoonRateFlow/releases/tag/v0.1.0)可按提交核对。

## 主分支新增的截止时间搜索与安全切换

运行 `moon run examples/parallel_plan`。对于耗时 3、3、2、2、2 的独立任务，原有两种快速策略在两个工作槽、期限 6 下均无法下结论。调用 `dag.search_deadline([3,3,2,2,2],6L,2)` 可得到一槽执行 3+3、另一槽执行 2+2+2 的合法安排。接口固定工作槽数，返回 `Feasible`、`Infeasible` 或 `Inconclusive` 及访问状态数。返回的计划经过 `verify_timing` 复核。搜索适用于小图，超过 16 个事件仅检查下界。默认最多访问 10 万个状态，硬上限 100 万。未完成搜索时不能据此增加硬件或拒绝任务。

切换顺序时先调用 `checkpoint.steps_to_resume(target)`，得出还需在旧计划上成功执行几步。返回 0 可立即调用 `resume_on`。示例在解析完成后申请交换两个源的执行顺序，旧计划再执行一次投影就能切换。合并端仍按端口收到 8、3，写入端只收到一次 5。等待期间若处理失败，请在最新检查点重新计算。业务回调及外部写入仍由宿主管理。

以上接口可通过源码或本地归档使用，已发布的 0.1.0 仍保留原有 API。
