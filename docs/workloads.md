# 独立应用样本与复现

本地验证使用两个来源。SDF3 给出应用的通道速率、延迟和处理成本，UCI 提供按时间采集的用电量。两者各自验证一个问题。脚本不将外部样本打入发行包。

## 准备与运行

在源码仓库根目录执行。需要 Python 3.11、Node.js 22 或 24 和本项目的 MoonBit 工具链。Windows 可将 moon 替换为 ./tools/windows/moon.ps1，将 curl 替换为 curl.exe。下载受限时可按下列文件名放入相同来源的离线副本。验证脚本先比对固定 SHA-256，内容改变时停止，避免无意中更换基准输入。

    moon build examples/workload --target js --release --deny-warn
    curl -fsSL --max-time 600 https://sstuijk.estue.nl/tools/sdf3/download/files/examples/mp3decoder_block_parallelism.xml -o _build/mp3.xml
    curl -fsSL --max-time 600 https://archive.ics.uci.edu/static/public/374/appliances+energy+prediction.zip -o _build/energy.zip
    python tools/verify_workload.py --repeats 64

Node 负责标准输入、时钟与进程内存统计。MoonBit 负责图编译、调度、恢复和数值处理。Python 读取两份固定样本并独立计算预期，未提供通用 XML 导入器。日常 CI 可离线使用合成用例。手动触发的 Linux 工作流还会下载这两份外部样本。

## 从 MP3 应用图核对调度

取自埃因霍温理工大学 Electronic Systems Group 的 [SDF3 应用模型](https://sstuijk.estue.nl/tools/sdf3/download/examples.html)，选用 MP3 decoder (block level)。引用 S. Stuijk、M. Geilen 和 T. Basten 的 SDF3: SDF For Free，ACSD 2006。仅使用公开的应用输入，未移植其程序。XML 中部分节点有不同处理器的成本，统一选择 arm 项，采用原表时间单位。没有在 ARM 硬件上测量解码速度。

14 个算子、21 条通道，包含三条带初始令牌的自环。每轮 Huffman 执行一次，立体声阶段执行两次，每次向每个分支发出 96 个块，后续各分支按 3 个一组处理。按文件顺序，最小重复向量为 [1,2,2,2,2,2,64,192,192,2,64,192,192,2]。本库先按默认容量编译，随后用此次实际峰值固定容量，再安排两个同构工作槽。

Python 按令牌和空位逐个入队、出队，记录来源事件，检查每次读取、释放、工作槽互斥、前驱完成时间、闭合占用和按开始时间导出的顺序。另算关键路径和总工作量。当前结果为 911 次执行，峰值槽数之和 1,227，总工作量 13,468,234，关键路径 6,597,935。两个工作槽的下界 6,734,117，优先调度工期 6,925,770。两者仍有差距，最优性未证明。该例验证调度与资源分配，不执行音频解码。

## 用实测电量核对运行与断点

数据来自 Luis Candanedo (2017) 的 [Appliances Energy Prediction](https://doi.org/10.24432/C5VC8G)，UCI Machine Learning Repository，[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)。取 date 和 Appliances 两列，校验时间间距后按 Wh 聚合，未重新发布原数据。统计窗口从首条 2016-01-11 17:00 开始，每 6 条组成一小时，每 24 小时组成一组，与自然日区分。

19,735 条记录依次产生 3,289 个小时值和 137 组完整结果。首组 14,990 Wh。末尾已形成的一个小时为 1,080 Wh，另一个十分钟读数为 430 Wh，分别留在小时队列与采样队列。完整窗口加余量合计 1,928,010 Wh。每次在第 177 步保存快照并恢复，宿主另保留读数位置和已输出结果。Python 直接切原始数组，逐个比对两层结果及两条尾队列。未满窗口不补零。

## 性能和内存口径

2026-12-20 在 Windows、moonc v1.0.0-rc1+3c0520448、Node 24.19.0 下独立启动三个进程。每个进程重复 64 次，共 1,482,304 次执行。能耗循环含机器初始化、断点恢复与结果一致性断言，不含构图、下载和 Python 校验。三次耗时为 1,920.22、219.96、200.42 ms，中位数 219.96 ms。三次进程峰值 RSS 分别为 62,292、63,124、62,632 KiB。保留波动较大的首次记录。RSS 包括 Node、应用图和输入输出，无法据此单独推算库的内存。该流水线每台机器的两个 FIFO 合计预留 30 个槽。

这些数字只描述本次机器与样本。另可运行 moon run examples/benchmark --target native --release --deny-warn，对照 500 路汇聚和 16,001 次执行的合成大速率比图。
