# CSS Headshot Feedback

把 Counter-Strike: Source 的爆头反馈做成可独立安装的模块。音效使用原版 CSS 的头部受击事件，可以和现有枪声包、武器模型一起使用。可选粒子沿用原先本地 BOT 版的做法，在头部命中位置额外喷出短促的血雾和血花。

| 模块 | 行为 | 依赖 |
|---|---|---|
| 爆头音效 | 替换两个头部受击采样和一个头盔受击采样，保留游戏原有的触发和空间定位 | CSS |
| 爆头粒子 | 头部命中且造成生命值伤害时触发，非致死爆头同样有效 | 本地 LAN 房、SourceMod、兼容粒子包 |

音效安装器仅写入三个 sound/player 文件。现有枪声、武器音效脚本、模型和 VPK 保留原样。

## 安装音效

关闭 CSS，使用 Python 3.9+ 运行：

~~~powershell
python install_audio.py 'D:/Steam/steamapps/common/Counter-Strike Source/cstrike' 'D:/Mods/previous-audio.vpk'
~~~

第二个参数也可指向包含 sound/player 的解包目录。安装器读取 headshot1.wav、headshot2.wav 和 bhit_helmet-1.wav，要求为 16 位单声道 PCM WAV。之前的整套 MOD 使用了 CS2 换装包的这三段采样，CS:GO 风格指粒子的短促爆发效果。本仓库提供安装工具和插件源码，素材使用你本地已有且可使用的文件。

启动后可在控制台输入 **play player/headshot1.wav** 试听。卸载时把 **cstrike/custom/0 - Headshot Feedback Audio** 移出 custom 后重启游戏。

## 可选粒子

已有旧版 **0 - local headshot particles.vpk** 的用户可把它放进 **cstrike/custom**。对应粒子名为 **niko_csgo_headshot**，并由粒子清单注册。若另一套 MOD 已提供自己的 particles/particles_manifest.txt，把该粒子条目合入生效的清单。

用 SourceMod 的 spcomp 编译 **src/niko_headshot_fx.sp**，将生成的 SMX 放进 **cstrike/addons/sourcemod/plugins**。用 **-insecure** 启动本地 BOT 房并设 **sv_lan 1**。**sm_niko_fx_test** 在视角前测试粒子，**sm_niko_fx_status** 显示注册状态和命中次数，**sm_niko_headshot_fx 0** 可关闭粒子。声音使用 CSS 自己的受击事件，独立于这些设置。
