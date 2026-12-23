# MoonRateFlow 十二月交付说明

2026-12-04 基础及 2026-12-10 增量。当前完整合同见 [delivery-contract.md](delivery-contract.md)。固定工具链为 compiler/Core 1.0.0-rc1+3c0520448。保留原始十一月历史，明确区分已有基础与本期增量，不改写创建月份。

## 核心增量

数据流状态分叉与原子批次执行。入口为 Machine::fork、Machine::run_atomic。

sample 产生令牌后，consume 拒绝批次，原机的队列、游标和周期不变；修正回调后重试，一次提交完整周期。fork 用显式复制器隔离可变令牌。

    moon run examples/transactional_pipeline --target wasm-gc --deny-warn

## 契约与边界

仅保证机器队列、phase、游标和周期的原子提交。复制器不得修改源状态，对可变 T 应充分深复制。回调应无外部副作用；外部 I/O 和捕获状态不会回滚。暂存第二份机器和令牌的内存不包含在原计划单机峰值中，禁止回调重入源机器。

## 算法和代价

复制成本随当前令牌、FIFO 预留容量和复制器成本增长，之后执行 b 次 firing。额外存储约为第二份机器，成功提交按通道/actor 数更新状态。适合批次校验和失败重试，代价是复制及暂存。

## 生态差异

[SignalKit](https://mooncakes.io/docs/cn-wn/moonsignalkit) 提供信号算法，core/async 提供异步运行能力。这里的独立契约是 SDF/CSDF 精确平衡、容量证明与固定计划的有界 FIFO 执行。

本次为有限检索和固定版本源码对照，不证明整个生态永久没有相近实现。核心新增源文件、回归和可运行场景都在项目目录。

## 发行与复现

从[版本页](https://github.com/yyyt0807/MoonRateFlow/releases/tag/v0.1.0)核对源码与归档。在独立工程中使用 `moon add yyyt0807/moonrateflow@0.1.0` 安装并按 README 引入模块。

执行 moon check/build/test --target all --deny-warn、moon fmt --check、moon info、moon package。Windows 可用 tools/windows/moon.ps1。[CI](https://github.com/yyyt0807/MoonRateFlow/actions) 覆盖 Ubuntu 与 Windows。

## 12 月 20 日复核

新增关键路径优先调度、期限内工作槽搜索、启动余量、固定宽度 FIFO 布局和跨计划断点恢复。四个后端执行六个通用示例。额外的 JS 宿主读取[独立应用输入](workloads.md)，使用 SDF3 公开解码模型和真实用电读数复核。运行 python tools/verify_package.py 可重新生成本地归档并验证消费工程。注册表安装与归档的对照方法见[第十项](delivery-contract.md)。
