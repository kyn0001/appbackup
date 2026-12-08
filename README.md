# App Backup · 多账号登录快照管理器

一个为越狱 iPhone 设计的自用工具：**对同一个 App 的多个账号，一个账号存一份快照，随时切回去。**

典型场景：某个 App 里登录了十几个账号，每次切换都要重新登录很麻烦。
用本工具在「账号 A 已登录」时存一份快照，换「账号 B」存一份……之后点哪份快照，
就会把对应账号的数据整体写回 App，等于瞬间切号。

- 产物：`Toolbox.ipa`（用 **TrollStore** 安装）
- 语言：Objective-C + UIKit（纯代码界面，无 Storyboard）
- 最低系统：iOS 14.0
- 编译：Theos（WSL 本地 / GitHub Actions 云端）

---

## 一、它是怎么工作的

iOS 上每个 App 的数据都放在自己的 **数据容器** 里：

```
/var/mobile/Containers/Data/Application/<UUID>/
├── Documents/                 ← 用户数据
├── Library/Preferences/       ← 偏好设置 plist（常见登录标记）
├── Library/Application Support/
├── Library/WebKit/            ← WKWebView 的 cookie / localStorage
├── Library/Cookies/
└── tmp/                       ← 临时文件（默认不快照）
```

本工具做的事：

1. **创建快照**：把目标 App 数据容器的内容完整复制到
   `本App/Documents/Snapshots/<bundleID>/<快照UUID>/files/`
   （只读取，不影响目标 App 当前状态）。
2. **恢复快照**：先结束目标 App 进程，再把快照里的文件**逐个合并覆盖**回数据容器
   （只覆盖同名文件，不删除快照之外的数据）。
3. **导出**：把某份快照打成标准 zip，可用「文件」App 或系统分享导出到电脑。

### 重要边界（请务必了解）

- 只处理**数据容器里的文件**（Documents / Library）。
- **不读取、不解密 Keychain**。很多 App 会把登录 token 存在系统钥匙串里，
  这部分数据不属于数据容器，本工具无法复制，也不会尝试绕过。
  - 因此：**能否完整切号取决于目标 App 自己把登录态存在哪里**。
  - 如果恢复后仍需要重新登录，说明该 App 的登录态在 Keychain 中，属于预期行为。
- 恢复是**文件级合并覆盖**：只覆盖快照中包含的文件，目标里其它文件保持不动。
  但同名文件会被替换，切换前仍建议先给当前账号存一份快照。

---

## 二、编译

### 方式 A：GitHub Actions（推荐，零环境）

本仓库已经跑通：<https://github.com/kyn0001/appbackup>

1. 打开 **Actions → Build IPA**，点 **Run workflow**（push 到 `main` 也会自动触发）。
2. 等约 1.5 分钟，进入该次运行的页面，在底部 **Artifacts** 下载 `AppBackup-ipa`。
3. 解压得到 `Toolbox.ipa`。

工作流见 [`.github/workflows/build.yml`](.github/workflows/build.yml)，要点：

- `actions/checkout@v5` + `setup-node@v4 (node-version: 24)`，避免 Node 20 弃用告警
- `Randomblock1/theos-action@v1` 自动装好 Theos 的 Linux 工具链（clang / ld64 / ldid）与 SDK
  （Theos 根目录里的 `toolchain` 子目录不在 `.gitmodules` 中，手动拼很难，直接用该 action 最省事）
- 编译失败时会把 `build-log.txt` 推到 `ci-logs` 分支，方便定位报错

### 方式 B：Windows + WSL 本地编译

```bash
# 1. 安装 WSL（以管理员身份打开 PowerShell）
wsl --install -d Ubuntu

# 2. 进入 Ubuntu 后，把项目复制到 Linux 文件系统（避开中文路径）
cp -r "/mnt/c/tmp/新建文件夹" ~/appbackup
cd ~/appbackup

# 3. 准备 Theos
bash ./scripts/setup-theos.sh

# 4. 按脚本提示把 THEOS / PATH 写入 ~/.bashrc，重开终端后编译
make package FINALPACKAGE=1
bash ./scripts/make-ipa.sh
```

产物：`packages/Toolbox.ipa`。

> Windows 侧的目录名含中文或空格时，Theos 容易出错；请按上面第 2 步复制到 `~` 下再编译。

### 生成 rootless 的 deb（可选，用 Sileo 安装时）

```bash
make THEOS_PACKAGE_SCHEME=rootless package FINALPACKAGE=1
```

---

## 三、安装

1. 把 `Toolbox.ipa` 传到手机（AirDrop / 文件 App / 网盘均可）。
2. 用 **TrollStore** 打开这个 ipa → Install。
3. 桌面出现「应用备份」图标即可。

> 为什么能读别的 App 的数据：工程里的
> [`entitlements.plist`](ToolboxApp/entitlements.plist) 声明了
> `platform-application` / `com.apple.private.security.no-container` 等权限，
> TrollStore 安装时会保留这些 entitlement，从而解除沙盒限制。
> 普通侧载（AltStore/Sideloadly）**不具备**该能力，扫描结果会是空的。

---

## 四、使用（多账号切换流程）

1. 打开「应用备份」→ **应用** Tab → 选中你要管理的那个 App。
2. 到 **设置 → 快照 → 备份范围**，确认是「仅登录数据」（默认，体积小到几百 KB）。
3. 在目标 App 里登录 **账号 A**，回到本工具 → **账号** Tab → 右上角 **+** → 输入「账号 A」→ 保存。
4. 在目标 App 里退出登录，换 **账号 B** 登录 → 回到本工具 → **+** → 输入「账号 B」。
5. 想切回账号 A：**账号** Tab → 点「账号 A」→「恢复到此账号」
   → 工具会自动结束目标 App 并写回数据 → 手动打开目标 App 即可。

其他操作：

| 操作 | 位置 |
| --- | --- |
| 重命名快照 | 账号列表 → 点快照 → 重命名 |
| 导出为 zip | 账号列表 → 点快照 → 导出 zip（随后弹出系统分享） |
| 删除单份快照 | 左滑删除，或点开后的「删除」 |
| 清空全部快照 | 设置 → 快照 → 清空全部快照 |
| 备份范围 | 设置 → 快照 → 备份范围（默认「仅登录数据」） |
| 设备标识扫描 | 账号页左上角「设备标识」→ 只读列出容器内疑似设备标识（UUID / device_id / udid / idfv）的文件，点行可「纳入备份」 |

**在电脑上取文件**：iOS「文件」App → 我的 iPhone → 应用备份 → `Snapshots/` 或 `Exports/`。

---

## 五、目录结构

```
Makefile                      Theos 聚合工程
control                       deb 元信息
.github/workflows/build.yml   云端编译并产出 ipa
scripts/setup-theos.sh        WSL 环境准备
scripts/make-ipa.sh           deb → ipa

ToolboxApp/
├── Makefile                  应用子工程（链接 zlib、挂 entitlements）
├── entitlements.plist        越狱权限声明
├── Info.plist                应用信息（含文件共享导出，经 RESOURCE_FILES 装入 bundle）
├── main.m                    入口
├── AppDelegate.m             三 Tab：账号 / 应用 / 设置
├── TBStore.m                 偏好设置（外观、备份范围、目标 App）
├── TBAppScanner.m            扫描已安装 App 与数据容器映射
├── TBSnapshotManager.m       快照创建 / 恢复 / 导出 / 删除
├── TBZipWriter.m             极简 zip 写入（store 模式 + CRC32）
├── TBProfilesViewController.m 账号快照主页
├── TBAppsViewController.m    应用选择页
├── TBSettingsViewController.m 设置页
└── TBProgressHUD.m           进度提示
```

---

## 六、常见问题

**扫描不到 App / 列表是空的**
确认是用 TrollStore 安装的 ipa；普通侧载拿不到 `platform-application`。

**提示「未找到数据容器，请先打开一次该 App」**
容器目录是 App 首次运行后才创建的，先启动一次目标 App 再回来。

**恢复后账号没变 / 还是要登录**
该 App 的登录态大概率在 Keychain 里（如 token、账号凭据），这部分不在数据容器内，
本工具无法、也不会去导出。这类 App 只能靠数据里保存的会话文件，效果因 App 而异。

**恢复时提示「有 N 个目录写回失败」**
目标 App 没被完全结束，或没有容器写权限。确认 App 已退出后重试；
若权限正常仍失败，检查目标 App 是否使用了数据保护（Data Protection）导致文件不可读。

**快照太大 / 占用空间多**
默认范围是「仅登录数据」，只采集登录相关目录：

- `Library/Preferences`（NSUserDefaults，最常见的登录标记）
- `Library/Cookies`、`Library/WebKit`（WebView 的 cookie / localStorage）
- `Library/SyncedPreferences`
- `Library/Application Support`
- 容器根、`Documents/`、`Library/` 下的 `plist / json / db / sqlite / cfg`

并带体积护栏：**单文件 > 8 MB 跳过，合计 > 64 MB 停止**，所以一份快照通常只有几百 KB。
需要整份数据时，到「设置 → 备份范围」切成「全部数据」；两种范围都会排除
`tmp/`、`Library/Caches`、`Library/Logs`、`Library/SplashBoard`。

**「仅登录数据」恢复后没切过去**
说明该 App 把登录信息放在了白名单之外（例如某个自定义目录的大数据库），
或登录态本身在 Keychain 里。可以把范围改为「全部数据」重存一份再试。

---

## 七、关于「设备指纹」

- **系统的 IDFV / IDFA 不在 App 数据容器里**，由系统按 Bundle ID + 厂商生成，
  同一设备上恒定不变，本工具不读取也不修改它们。
- **Keychain 内容不在备份范围**，App 若把设备标识或会话存在钥匙串里，本工具无法导出。
- 本工具提供的是「容器内设备标识扫描」：只读列出疑似设备标识文件，并可把它们纳入快照，
  属于数据备份范畴。
- **本工具不提供伪造/重置设备指纹的功能**（如 hook `identifierForVendor`、清空 Keychain
  设备标识、修改序列号或 MAC），这类操作属于规避平台风控，不予实现。

---

## 八、风险提示

- 快照里是**明文的 App 数据**，可能包含聊天记录、登录会话等信息。导出的 zip 请妥善保管。
- 恢复操作是覆盖式的，误用可能造成目标 App 数据丢失。**切换前先存快照**。
- 本工具仅用于备份**你自己设备上、你自己账号**的数据，请勿用于他人设备或未经授权的数据获取。
