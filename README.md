# CSS Headshot Feedback

把 Counter-Strike: Source 的爆头反馈做成可独立安装的模块。音效使用原版 CSS 的头部受击事件，可以和现有枪声包、武器模型一起使用。可选粒子沿用原先本地 BOT 版的做法，在头部命中位置额外喷出短促的血雾和血花。

| 模块 | 行为 | 依赖 |
|---|---|---|
| 受击音效 | 替换两个头部受击采样和一个头盔受击采样，保留游戏原有的触发和空间定位 | CSS |
| 射手确认音 | 真人在自建 BOT 房打中敌方 BOT 的头并造成伤害时，给射手单独播放一次确认音。可以在击杀前触发。 | SourceMod、本地自建房 |
| 爆头粒子 | 头部命中且造成生命值伤害时触发，非致死爆头同样有效 | 本地 LAN 房、SourceMod、兼容粒子包 |

音效安装器仅写入三个 sound/player 文件。现有枪声、武器音效脚本、模型和 VPK 保留原样。

## 安装音效

关闭 CSS，使用 Python 3.9+ 运行：

~~~powershell
python install_audio.py 'D:/Steam/steamapps/common/Counter-Strike Source/cstrike' 'D:/Mods/previous-audio.vpk'
~~~

第二个参数也可指向包含 sound/player 的解包目录。安装器读取 headshot1.wav、headshot2.wav 和 bhit_helmet-1.wav，要求为 16 位单声道 PCM WAV。之前的整套 MOD 使用了 CS2 换装包的这三段采样，CS:GO 风格指粒子的短促爆发效果。本仓库提供安装工具和插件源码，素材使用你本地已有且可使用的文件。

启动后可在控制台输入 **play player/headshot1.wav** 试听。卸载时把 **cstrike/custom/0 - Headshot Feedback Audio** 移出 custom 后重启游戏。

## 射手确认音与可选粒子

用 SourceMod 的 spcomp 编译 **src/niko_headshot_fx.sp**，将生成的 SMX 放进 **cstrike/addons/sourcemod/plugins**。使用 **-insecure** 启动，自建 BOT 房即可使用射手确认音。**sm_niko_headshot_audio 0** 可关闭确认音。**sm_niko_fx_status** 中的 **sounds_sent** 是当前地图发给射手的次数。

从 1.2 起，击杀事件标记为爆头时也会补发确认音。这涵盖只在击杀事件里标记爆头的本地伤害插件。若同一次击杀的受伤事件已经播放过音效，就只响一次。

已有旧版 **0 - local headshot particles.vpk** 的用户可把它放进 **cstrike/custom**。对应粒子名为 **niko_csgo_headshot**，并由粒子清单注册。若另一套 MOD 已提供自己的 particles/particles_manifest.txt，把该粒子条目合入生效的清单。

粒子使用 **sv_lan 1**。**sm_niko_fx_test** 在视角前测试粒子，**sm_niko_fx_status** 显示粒子注册状态和命中次数，**sm_niko_headshot_fx 0** 可关闭粒子。受击声仍由 CSS 自身播放，和射手确认音、粒子开关分别控制。
