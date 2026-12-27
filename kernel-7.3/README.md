# BH1002 内核（mainline 7.3.x）设备树

- 源码：`linux-7.3.6/`（kernel.org 7.3.6，解压自 `linux-7.3.6.tar.xz`）
- 板级 DTS：`linux-7.3.6/arch/arm64/boot/dts/rockchip/rk3588-bh1002.dts`
  （已加入同目录 `Makefile`：`rk3588-bh1002.dtb`）
- 构建目录：`build-7.3.6/`

## 编译 dtb

```bash
cd <linux-7.3.6 源码树>
export ARCH=arm64 CROSS_COMPILE=aarch64-linux-gnu-
make O=$PWD/../build-7.3.6 defconfig
make O=$PWD/../build-7.3.6 -j8 rockchip/rk3588-bh1002.dtb
# 产物: build-7.3.6/arch/arm64/boot/dts/rockchip/rk3588-bh1002.dtb
```

## 当前覆盖范围（v1，2026-12-27）

依据 `../android-dtb/runtime-android.dts` + 参考仓库 Junklords/rk3588_livedeck_really、rk3588_livedeck_chmayco 的 7.3 分支。
v1 已写入：
- 串口：uart2 m0（GPIO0_B5/B6），1500000 8N1
- PMIC：RK806 @ SPI2（21 路全量，含 DVS null）+ RK8602@i2c0 0x42 / RK8603@i2c0 0x43（CPU big0/big1）
- CPU 供电映射、GPU/VPU 电源域、eMMC（HS400）、SATA0（combphy0_ps，M.2）
- USB：dwc3#0/#1/#2 + 2x USB2 host + usbdp_phy0/1 + combphy1/2 + 固定供电 GPIO + hub 复位 hog
- WiFi：pcie2x1l0（combphy1_ps，reset GPIO1_B4，power enable GPIO0_C4，PCI 14e4:449d）
- 蓝牙：uart9（BCM43438-bt 节点，wake/reset GPIO0_A0/C5/C6）
- RTC hym8563 @ i2c6（GPIO0_B0 中断）、ES8388 @ i2c7 + i2s0_8ch 声卡、加速度计 mxc6655xa @ i2c1
- ADC 按键（saradc ch1）、LED（GPIO3_B7）、多处固定供电 regulator
- 布局参考 evb1，但电源轨按 BH1002 runtime dts 独立重写

## 暂未做（后续）
- 显示（已验证 2026-12-27）：原生 HDMI0 TX（fde80000，rockchip,rk3588-dw-hdmi-qp）已启用并出图：
  hdptxphy0 + hdmi0 + hdmi0-con + frl-enable-gpios(GPIO4_PB1 active low = TX on) + pinctrl hdmim0_tx0_* + vp0→hdmi0；
  实测 1920x1080@60、EDID 256B、fb0 1920x1080。
- HDMI OUT #2（已验证 2026-12-27）：DP1（fde60000）→ IT6563FN（内嵌 MCU/Flash 的 DP1.2→HDMI2.0 桥）。
  mainline dw-dp 自带 DP bridge/connector（DETECT/EDID/HPD），IT6563 自身固件完成 DP→HDMI 转换，无需额外桥驱动；
  只需启用 dp1（pinctrl dp1m2_pins、vp1→dp1，usbdp_phy1 dp-lane-mux <2 3>）+ dp2hdmi 供电/复位（GPIO3_PD5 / GPIO0_PD5）。
  实测 card0-DP-1 connected/enabled、EDID 256B、1920x1080、fb0 1920x1080。两路 HDMI OUT 均已出图。
- HDMI IN：hdmirx-controller fdee0000（rockchip,rk3588-hdmirx-ctrler），mainline 7.3.6 无驱动，未启用。
- HUSB311 Type-C PD（i2c6 0x4e）：mainline 7.3.6 无 `hynetek,husb311` 驱动，
  参考 really 仓库的 Armbian 补丁做法
- 摄像头 OV50C40/AW8601：本机无
- 触摸：本机无

- 有线网：GMAC1（fe1c0000，RGMII-RXID，RTL8211F PHY@1，tx_delay=0x39，reset GPIO0_C5），Armbian 接口名 `end0`，实测 1Gbps + DHCP
