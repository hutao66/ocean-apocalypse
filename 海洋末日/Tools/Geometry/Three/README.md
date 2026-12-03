# Three.js 建模入口

用 `npm ci` 安装锁定的 Three.js 版本。对同类模型使用共同材质和尺寸，但以实际工作口、仓门、轴、滚轮、阀和压头表现工序差别。Three.js 使用米和 Y 轴向上。安装设备按格心对齐，通常从 Y=0 起。给实际动作、管线和交互保留命名节点。材质和机械层在导出时合批，活动件保留自己的网格与变换。

| 生成器 | 输出 |
| --- | --- |
| `starter_equipment.mjs` | 起始泵、滤筒、罐体、吊机、网和工作台 |
| `industrial_equipment.mjs --install` | 化工、能源及物流设备 |
| `life_support_equipment.mjs` | 农业、水产、厨房和复育设备 |
| `medical_and_expedition.mjs` | 医疗、远征设备和极地现场模型 |
| `floating_desalination.mjs --install` | 创造台的淡化站组件 |
| `eel_generator.mjs --install` | 电鳗发动机及其动画挂点 |
| `build_triceratops_three.cjs` | 三角龙的几何、顶点配色、骨骼坐标和装备挂点 |
| `build_cetaceans.mjs` | 宽吻海豚和座头鲸的网格、装具与游动骨骼数据 |
| `build_roster.mjs` | 其余 23 种图鉴伙伴的网格、顶点配色和骨骼数据 |
| `resident_portraits.mjs` | 六名盐埠电台联系人的模块化模型 |
| `deck_worker.mjs` | 甲板居民的工作服、工具和可分开运转的四肢 |
| `platform_tiles.mjs --install` | 三种木甲板、钢格栅和独立工位浮台 |
| `crew_canteen.mjs --install` | 船员食堂 |
| `decorations.mjs --install` | 风向旗、甲板长凳和航路灯 |
| `resident_buildings.mjs` | 浮式避难所、公共设施及菌菇棚、育林浮圃 |

伙伴的中间文件由 `rig_companion.py` 导入 Blender，再蒙皮和导出 GLB。运行 `node build_roster.mjs` 会生成位于 `../intermediate/roster` 的中间 JSON。每个物种完成 Blender 导出后，用 `node build_roster.mjs --install-manifest` 从 GLB 更新图鉴所用的面数、骨骼和动画记录。Godot 导入时使用 `res://Assets/Companions/companion_pigment_import.gd` 显示顶点配色。复核所有装置时运行 `Tests/run_three_asset_checks.gd`。

`build_roster.mjs`、`build_cetaceans.mjs` 和 `build_triceratops_three.cjs` 都接受 `--inspection`，将桌面图鉴的中间 JSON 写到 `../intermediate/inspection`。用 `rig_companion.py` 按物种导出同名标准 GLB，传入 `--skip-blend` 可跳过另存中间工程。三角龙的默认输出 `triceratops_three.json` 用于生成工程中 `triceratops.glb` 的常规模型。桌面检视目录的 `manifest.json` 记录引擎读回的三角面数、挂点和动画。

Windows 会在工程目录上一级或打包后的游戏可执行文件旁查找 `桌面伙伴检视`。图鉴只加载当前选中的桌面模型。使用 Forward Mobile、`--touch-ui` 或缺少对应桌面文件时，会加载常规资产。
