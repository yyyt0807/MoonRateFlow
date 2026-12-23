# Changelog

## 0.1.0

### 2026-12-20

- 修正零时长同步事件延迟无关任务的问题，加入关键路径优先调度、按期限试算工作槽和启动余量分析。
- 加入按字节对齐的缓冲布局和周期中途迁移检查点，扩充反馈断点恢复与跨计划运行示例。
- 增加独立 MP3 模型与能耗样本复核、最小帧与空载荷测试、独立消费工程及四后端包验证。

### 2026-12-10

- 新增有限工作槽时间计划、独立时间安排核验、固定 DAG 下界与模型 deadline；为状态分叉加入显式内存预算并消除历史重放。
- 明确项目定义、十项预交付验收单元和公共交付余项，见 docs/delivery-contract.md。

### 2026-12-04

- 适配 compiler/Core 1.0.0-rc1+3c0520448。
- 数据流状态分叉与原子批次执行；详见 docs/december-2026.md。

### Initial compiler and runtime

- Exact SDF/CSDF balance, complete fixed-capacity scheduling and replayable obstructions.
- Coordinate tightening, exact bounded total-capacity proof, delay envelopes and feedback analysis.
- Event precedence, topological rescheduling, firing waves and weighted critical paths.
- Generic FIFO execution with atomic shape validation, runtime checkpoints and portable compiler artifacts.
- Four runnable application examples, a native compile benchmark and independent reference tests.
