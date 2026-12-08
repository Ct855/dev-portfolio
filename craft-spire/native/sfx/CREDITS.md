# 音频来源与许可

下表中的音效素材采用 [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/)。保留作者和源文件记录，便于复查与重新生成。

| 作者 | 用途 | 源素材目录 | 授权页 |
| --- | --- | --- | --- |
| Pablo Bergel | 铁砧、淬炼、打磨及铁锤碰撞的金属层 | `bigsoundbank/3589.wav`、`bigsoundbank/3590.wav` | [Anvil #1](https://bigsoundbank.com/anvil-1-s3589.html)、[Anvil #2](https://bigsoundbank.com/anvil-2-s3590.html) |
| Joseph Sardin | 普攻、连击、重击和受击的拳击拟音，木锤、盾击的木质响声 | `bigsoundbank` | [Fight / Impact](https://bigsoundbank.com/search?CatID=FGHTImpt)、[Gavel, 1 blow](https://bigsoundbank.com/gavel-1-blow-s1588.html)、[Gavel, 2 blows](https://bigsoundbank.com/gavel-2-blows-s1589.html) |
| Kenney | 石料、铁甲、木板碰撞和宝物提示 | `impact-sounds/Audio` | [Impact Sounds](https://kenney.nl/assets/impact-sounds) |
| Kenney | 抽牌、出牌、弃牌与洗牌 | `casino-audio/Audio` | [Casino Audio](https://kenney.nl/assets/casino-audio) |
| Kenney | 金币、穿戴、门和机关 | `rpg-audio/Audio` | [RPG Audio](https://kenney.nl/assets/rpg-audio) |
| Kenney | 菜单点击和选牌 | `interface-sounds/Audio` | [Interface Sounds](https://kenney.nl/assets/interface-sounds) |
| StarNinjas | 完美格挡 | `clash` | [20 Sword Sound Effects](https://opengameart.org/content/20-sword-sound-effects-attacks-and-clashes) |
| artisticdude | 弓弦与掠过声 | `oga-battle/battle_sound_effects` | [Battle Sound Effects](https://opengameart.org/content/battle-sound-effects) |
| rubberduck | 火系法术、锁链、怪物和宝石 | `oga-rpg` | [80 CC0 RPG SFX](https://opengameart.org/content/80-cc0-rpg-sfx) |
| rubberduck | 毒液、油和史莱姆 | `oga-water` | [40 CC0 water / splash / slime SFX](https://opengameart.org/content/40-cc0-water-splash-slime-sfx) |
| rubberduck | 爆炸、点燃与首领重响 | `oga-bang` | [25 CC0 bang / firework SFX](https://opengameart.org/content/25-cc0-bang-firework-sfx) |
| faxcorp | 感电、雷击与蓄压 | `oga-electric` | [Electricity Game Sound Pack](https://opengameart.org/content/electricity-game-sound-pack) |
| Brian MacIntosh（BMacZero） | 连锁电弧和雷矛的实录放电声 | `oga-tesla` | [Electricity Sound Effects](https://opengameart.org/content/electricity-sound-effects-0) |
| AntumDeluge | 点燃、喷火和灼烧结算中的火焰噼啪声 | `oga-flame` | [Fire Crackling](https://opengameart.org/content/fire-crackling) |
| PagDev | 篝火与灼烧碎响 | `oga-campfire` | [Fireplace Sound loop](https://opengameart.org/content/fireplace-sound-loop) |
| Fupi | 胜利提示素材 | `oga-jingle` | [Win Jingle](https://opengameart.org/content/win-jingle) |

## 奶蛙

取自 LIN4RUN 奶蛙桌宠 v2.5.1 的完整便携包。待机和眨眼取自 `素材.nwp`，大笑保留该包 `laugh/0006.png` 到 `laugh/0079.png` 的 74 帧。起势与愤怒取自 `seq.nwp` 的前两帧，受击取自 `hold.nwp`。声波使用 `原版笑声.wav` 的开头 2.06 秒。项目说明中的 MIT 协议适用于桌宠源码，形象素材的来源说明见原仓库。[官方发布包](https://github.com/LIN4RUN/naiwa-desktop-pet/releases/tag/v2.5.1) · [原仓库说明](https://github.com/LIN4RUN/naiwa-desktop-pet/tree/v2.5.1#素材说明)

## 背景音乐

MintoDog 的《Great Labyrinth》用于游戏背景循环，采用 CC0 1.0。游戏内保留原始 Ogg 音轨，并通过播放音量调整背景音乐与音效的平衡。[Great Labyrinth](https://opengameart.org/content/great-labyrinthorchestral-dungeon-music)

## 重新生成

按上表解压原包或保存单个源文件，保留包内文件名。用 `--source-dir` 或环境变量 `SFX_SRC` 指向这些目录的共同父目录。项目中的 [`tools/install_sfx.py`](../../tools/install_sfx.py) 记录每个音效使用的原文件、裁切和混音设置。

BigSoundBank 的 WAV 以网站的素材编号保存。铁砧用 `3589` 和 `3590`，木槌用 `1588` 和 `1589`，拳击用 `2459`、`2460`、`2461`、`2463`、`2464`、`2466`、`2467` 和 `2468`。

```console
python -m pip install numpy miniaudio
python tools/install_sfx.py --source-dir "D:/Game/_sfx_dl"
```

脚本生成单声道 22,050 Hz、16-bit PCM WAV。抽牌、弃牌和操作反馈的电平较低，重击、爆炸和熔铸的电平较高。带尾音的持续声经过剪辑和淡出，便于在多段攻击中听清每个接触点。
