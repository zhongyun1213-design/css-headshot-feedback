# CSS Headshot Feedback

把 Counter-Strike: Source 的爆头反馈做成可独立安装的模块。音效使用原版 CSS 的头部受击事件，可以和现有枪声包、武器模型一起使用。可选粒子沿用原先本地 BOT 版的做法，在头部命中位置额外喷出短促的血雾和血花。

| 模块 | 行为 | 依赖 |
|---|---|---|
| 受击音效 | 替换两个头部受击采样和一个头盔受击采样，保留游戏原有的触发和空间定位 | CSS |
| 射手确认音 | 真人在自建 BOT 房打中敌方 BOT 的头并造成伤害时，给射手播放从自己的 CS2 游戏文件提取的命中反馈。根据头盔和击杀状态选择采样。 | SourceMod、本地自建房 |
| 爆头粒子 | 头部命中且造成生命值伤害时触发，非致死爆头同样有效 | 本地自建房、SourceMod、兼容粒子包 |

射手确认音使用独立的 `sound/donk_cs2_hit` 路径。只安装射手确认音时，可以继续使用当前的枪声和受击音效。

## 可选受击音效安装

需要替换自己被爆头时的受击声时，关闭 CSS 并运行以下命令。需要 Python 3.9+。

~~~powershell
python install_audio.py 'D:/Steam/steamapps/common/Counter-Strike Source/cstrike' 'D:/Mods/previous-audio.vpk'
~~~

第二个参数也可指向包含 sound/player 的解包目录。安装器读取 headshot1.wav、headshot2.wav 和 bhit_helmet-1.wav，要求为 16 位单声道 PCM WAV。之前的整套 MOD 使用了 CS2 换装包的这三段采样，CS:GO 风格指粒子的短促爆发效果。本仓库提供安装工具和插件源码，素材使用你本地已有且可使用的文件。

启动后可在控制台输入 **play player/headshot1.wav** 试听。卸载时把 **cstrike/custom/0 - Headshot Feedback Audio** 移出 custom 后重启游戏。

## 射手确认音与可选粒子

用 SourceMod 的 spcomp 编译 **src/niko_headshot_fx.sp**，将生成的 SMX 放进 **cstrike/addons/sourcemod/plugins**。使用 **-insecure** 启动，自建 BOT 房后即可使用已安装的射手采样。**sm_niko_headshot_audio 0** 可关闭确认音。**sm_niko_fx_status** 中的 **sounds_sent** 是当前地图发给射手的次数。

1.5 的射手端需要七个原版采样，来源为 CS2 depot 2347770 的 game/csgo/pak01_dir.vpk。将五个 headshot_noarmor_01 到 05 和 headshot_armor_e1、headshot_armor_flesh 导出为 44.1 kHz 16 位单声道 PCM WAV，放到独立 custom 目录下的 sound/donk_cs2_hit。保留文件名。播放音量以 CS2 对应事件为基准，可用 **sm_niko_headshot_volume** 缩放。CSS 的混音和空间效果与 Source 2 不同。

### 有头盔和无头盔时的反馈

| 对手状态 | 爆头但未击杀 | 爆头击杀 |
|---|---|---|
| 无头盔 | 随机播放 `headshot_noarmor_01.wav` 至 `headshot_noarmor_05.wav` 之一，基准音量 0.5 | 从同一组采样中随机播放一个，基准音量 0.4 |
| 有头盔 | 播放金属撞击声 `headshot_armor_e1.wav`，基准音量 0.5 | 同时播放金属撞击声（0.6）和 `headshot_armor_flesh.wav`（0.3），两层合为一次反馈 |

非致死命中读取 `player_hurt` 的头部命中和护甲伤害。击杀读取 `player_death` 的爆头标记，并结合目标的头盔状态和同一游戏刻的护甲伤害选择采样。插件只给本地自建房里击中敌方 BOT 的真人射手发送确认音。同一次击杀的两个事件只产生一次反馈。[CS2 射手端音效事件配置](https://github.com/SteamTracking/GameTracking-CS2/blob/master/game/csgo/pak01_dir/soundevents/game_sounds_player.vsndevts)

已有旧版 **0 - local headshot particles.vpk** 的用户可把它放进 **cstrike/custom**。对应粒子名为 **niko_csgo_headshot**，并由粒子清单注册。若另一套 MOD 已提供自己的 particles/particles_manifest.txt，把该粒子条目合入生效的清单。

从 1.3 起，本地自建房可以直接使用粒子。只有击杀事件标记为爆头时也会补发粒子。受伤事件已触发的情况下，同一击杀只显示一次。**sm_niko_fx_test** 在视角前测试粒子，**sm_niko_fx_status** 显示粒子注册状态和命中次数，**sm_niko_headshot_fx 0** 可关闭粒子。受击声仍由 CSS 自身播放，和射手确认音、粒子开关分别控制。
