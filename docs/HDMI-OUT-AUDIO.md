# 两路 HDMI OUT 音频与手动切换方案

本文记录 BH1002 两路 HDMI 输出音频的修复过程与最终定案（截至 2026-12-29 00:35）。
两路 HDMI 输出分别对应两块独立的声卡，音频均已实测出声；默认输出采用手动脚本切换，
不做开机常驻或热插拔自动切换（原因见文末）。

## 硬件与声卡对应关系

| HDMI 输出 | 显示通路 | 声卡 | 音频 DAI 通路 |
| --- | --- | --- | --- |
| HDMI OUT #1 | 原生 HDMI0 TX（`fde80000`，`dw_hdmi_qp`） | `card0` `hdmi0` | I2S5 → dw-hdmi-qp 内嵌 HDMI codec（v13 hdmi 音频） |
| HDMI OUT #2 | DP1（`fde60000`）→ IT6563FN → HDMI | `card2` `RK3588 DP1` | SPDIF5 → dw-dp 内嵌 DP codec（v13 DP 音频） |
| 板载 codec | — | `card1` `ES8388` | I2S0 → ES8388 @ i2c7 |

PipeWire/WirePlumber 中两路 HDMI 对应 sink `alsa_output.platform-hdmi0-sound` 与
`alsa_output.platform-dp1-sound`。

## 1. HDMI OUT #2（DP1 → IT6563FN）音频根因与修复

DP1 音频一度无声，表现为 `aplay -D hw:2,0` 播放 10s 音频超时 EIO、`hw_ptr` 卡住、
`dmac1irq` 无中断。回退到干净基线后按「一次只改一个变量」重修，定位到真正根因。

### 根因：SPDIF5 的 MCLK 时钟源被硬件复位值选错

- RK3588 `CLKSEL_CON(126)` bits[1:0]（`clk_spdif5_dp1` fracmux）硬件复位值为 `1`，
  即选中 `clk_spdif5_dp1_frac`；而该 frac 时钟的门控 `CLKGATE_CON57 bit9` 默认关闭
  → **SPDIF5 实际没有 MCLK**，DP 音频发射器完全不消耗 DMA 数据。
- 内核 `clk_mux` 把缓存父时钟初始化为 index0（src），导致设备树 `assigned-clock-parents`
  的 `clk_set_parent` 认为「已经是 src」而跳过写寄存器；`clk_summary` 因此谎报 24.576MHz。
- 在线验证：播放过程中把 CON126 mux 由 `1 → 0`（带 hiword mask `(0x3<<16)|0`），
  `hw_ptr` 立即从 20 增长到 26432→50448→74464（≈48kHz）、中断开始增长；切回 `1` 立即再次卡住。

### 三处最小改动（均已实测）

1. **`drivers/gpu/drm/bridge/synopsys/dw-dp.c`**：移植 DP 音频支持（v13），
   实现 `.dp_audio_startup / prepare / shutdown / mute_stream`，设置
   `DRM_BRIDGE_OP_DP_AUDIO`、`hdmi_audio_spdif_playback = true`、ELD 与 HPD 通知。
2. **板级 DTS `rk3588-bh1002.dts`**：
   - `&dp1` 增加 `#sound-dai-cells = <1>`；
   - `&spdif_tx5 { status = "okay"; }`；
   - 新增 `dp1-sound` simple-audio-card（`mclk-fs = <512>`，cpu=`&spdif_tx5`，codec=`&dp1 1`）；
   - 同时补齐 HDMI0 音频节点：`&i2s5_8ch`、`&hdmi0_sound` 置 `okay`。
3. **`drivers/clk/rockchip/clk-rk3588.c`**：在 `clk_rk3588_probe()` 末尾（`of_clk_add_provider`
   之后，避免被 re-parenting 覆盖）强制把硬件 mux 写到 src：
   ```c
   writel((0x3 << 16) | 0x0, ctx->reg_base + RK3588_CLKSEL_CON(126));
   pr_info("SPDIF5_DP1: CON126=%08x\n",
           readl(ctx->reg_base + RK3588_CLKSEL_CON(126)));
   ```
   启动日志出现 `SPDIF5_DP1: CON126=00000000`。

### 验证

- `aplay -D hw:2,0 t10.wav` 10.008s 播完，rc=0；
- dw-dp 动态调试：`audio startup → prepare(DAI=1 SPDIF) → unmute`；
- DP 寄存器 `0x500=7`（Audio Stream SDP 使能）、`0x504=2`，SDP slot0 头 `0x481b8400`；
- ELD 显示 `GoBigger / DisplayPort / LPCM 2ch 48k`；
- 用户实测：第二个 HDMI 口播放视频有声音。

> 注：早期曾在 `rockchip_i2s_tdm.c` 尝试 I2S8 9-bit TSD 路径（`rockchip,tx-tsd-9bit`），
> 并在 `dw-dp.c` 尝试 I2S 模式；回退干净基线后确认 DP 音频走 SPDIF 才是硬件正确路径，
> 上述最终三处改动即定案。

## 2. 双 HDMI 默认输出切换：为什么最终选择手动

两路 HDMI 各自都能出声，但热插拔时 PipeWire 默认 sink 不跟随当前连接的口，
出现「插哪个口没声音」。为此先后尝试了两种自动切换，均因**与内核 HPD 路径冲突导致板子卡死**而放弃：

| 方案 | 机制 | 结果 |
| --- | --- | --- |
| 轮询守护 `bh1002-hdmi-autoswitch.service` | 每 1.5s 读两个 `/sys/class/drm/*/status` 并切默认 sink | 高频 `cat status` 触发内核 detect/HPD 回调，拔插时板子失联 → **禁用** |
| udev 事件驱动 `99-bh1002-hdmi-audio.rules` | 被动监听 `SUBSYSTEM=drm ACTION=change` uevent 后切默认 sink | 拔插几次仍卡死；即使延迟 4 秒再切也一样 → **改名 `.disabled`** |

因果链确认：只要内核在 HPD 处理（读 EDID/ELD、更新 connector）期间，用户态调用
`wpctl` / `runuser` 操作 WirePlumber 或读 ALSA，就会形成竞态 → 内核锁死
（ping / SSH / 串口全无）。这不是时机问题，而是用户态音频切换与内核 HPD 路径的深层冲突。
次要问题是冷启动时 WirePlumber 只为当前连接的口建立 sink，热插拔后不补建另一口的 sink。

### 最终定案：手动切换脚本（00:35 收尾）

- 自动切换全部停用：`bh1002-hdmi-autoswitch.service` = inactive；
  `/etc/udev/rules.d/99-bh1002-hdmi-audio.rules` 改名为 `.disabled`。
- 手动方案 `/usr/local/bin/bh1002-audio-switch`（root 执行，**不常驻、不监听热插拔**）：
  检测当前连接的 HDMI/DP 口 → 找到对应 sink（若缺失则延后重启 wireplumber 补建）→
  `wpctl set-default`；用 `env -u DBUS_SESSION_BUS_ADDRESS` 消除 RTKit 警告。
- PipeWire 配置 `/etc/wireplumber/wireplumber.conf.d/60-bh1002-hdmi-audio.conf`
  匹配 `platform-dp1-sound`（优先级 2000）。
- 用法：换 HDMI 口、等画面出来后，在板上手动执行一次 `bh1002-audio-switch` 即可。
  绝不在热插拔瞬间自动触发 → 零竞态、不卡死。
- 验证：DP1 connected 时执行脚本，切到
  `alsa_output.platform-dp1-sound`（sink 36），rc=0；`pw-play` rc=0。

## 结论

两路 HDMI OUT 音频驱动均已完成并实测可用；默认输出通过手动脚本切换，
兼顾稳定性与可用性。相关声卡、sink 与切换方式见 [STATUS.md](STATUS.md)。
