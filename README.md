# mpv Island · 浮岛控制条

给 [mpv](https://mpv.io/) 的深色悬浮控制栏。鼠标靠近画面底部时显示，移开后自动隐藏，暂停时也一样。控制栏始终保持上排进度条、下排按钮。窗口宽度小于 576 或高度小于 320（逻辑像素）时，控制栏自动切换为紧凑模式。窗口变窄时，字幕、倍速、播放列表和上下项会收进「…」，更窄时快退和快进也会收起。

![宽屏下的浮岛控制条](preview/island.png)

| 窄窗口 | 倍速菜单 |
| :---: | :---: |
| ![紧凑模式下的控制栏](preview/compact.png) | ![播放速度选项](preview/speed.png) |

预览使用皮肤脚本的绘图数据与示例山景合成。

## 安装

1. 下载 [island.lua](https://raw.githubusercontent.com/hexwarrior6/mpv-island/main/island.lua)，保存到 `%APPDATA%\mpv\scripts\`。没有 `scripts` 文件夹就新建一个。
2. 在 `%APPDATA%\mpv\mpv.conf` 的全局区域（第一个 `[配置段]` 之前）设置 `osc=no`，关闭内置控制栏。如果正在用 ModernZ 或 uosc，先将对应脚本或目录移出 `scripts`。
3. 重新打开 mpv，播放视频。需要进度条缩略图时，可将 [thumbfast.lua](https://raw.githubusercontent.com/hexwarrior6/mpv-island/main/optional/thumbfast.lua) 放入同一 `scripts` 目录。此版本基于 [Thumbfast](https://github.com/po5/thumbfast)（MPL-2.0），修正了自动色调映射下 HLG 视频的预览过曝问题。已安装的用户替换原脚本即可，只保留一份。

使用便携版时，把上述路径中的 `%APPDATA%\mpv` 换成 `mpv.exe` 旁的 `portable_config`。

## 操作

- **进度与音量**　拖动进度条，松开后跳转。拖动左侧音量条或在控制栏上滚动鼠标滚轮调节音量。
- **播放**　中间依次是上一项、后退 10 秒、播放或暂停、前进 10 秒、下一项。上下项按 mpv 当前播放列表切换。
- **菜单**　右侧可选字幕、倍速、播放列表和全屏。用滚轮浏览列表，或按 `↑` `↓` 选择、`Enter` 确认。按 `Esc` 关闭菜单。

已在 Windows 版 mpv 0.42.0 上试用。调整窗口大小或切换全屏时，控制栏会暂时隐藏。

**恢复原界面**　移出 `island.lua`，还原原来的 `osc` 设置和控制栏脚本，再重启 mpv。
