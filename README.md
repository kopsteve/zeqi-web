# ZeQi Web（个人自托管版）

把现有 Windows 桌面版择栖**原样复用**为一个可在浏览器里访问的单用户 Web 实例：
后端仍是上游 [banbanzhige/zeqi](https://github.com/banbanzhige/zeqi) 仓库的 Spring Boot 服务，前端仍是其 `front/` 的 Next.js 静态导出产物，二者同源托管在同一个端口。
本项目只包含部署层脚本与配置，首次构建会自动把上游源码克隆到 `.zeqi-src/`。

> 定位：**个人临时使用**。不做 SaaS、多租户、账号体系；一个实例只服务一名用户。
> 默认只监听 `127.0.0.1`，数据全部落在本目录 `data/` 下。

## 和桌面版的差异

| 能力 | 桌面版 | 本 Web 版 |
| :--- | :--- | :--- |
| 界面 | Tauri 窗口 / 托盘 | 浏览器访问 `http://127.0.0.1:9527` |
| 运行模式 | `desktop` | `server`（无窗口、常驻） |
| 数据位置 | 应用数据目录 | `projects/zeqi_web/data/` |
| 自动更新 | Ed25519 热更新 | 关闭（`zeqi.update.enabled=false`） |
| 托盘 / 关窗策略 | 有 | 无（浏览器直接刷新/关闭） |
| 平台登录与采集 | 本机 Patchright 浏览器 | **不变**：仍由本机 Patchright 拉起受控浏览器完成 |
| 评分 / AI / 简历 / Offer | 完整 | 完整（同一套后端） |

因为服务就跑在你自己的电脑上，桌面版内置的浏览器采集器天然就是"伴生采集器"，无需再单独部署采集代理。

## 已做过的架构取舍

- **不复制 292 个后端类和全部前端页面**：Web 版是现有应用的部署形态，避免两套代码分叉。
- **源码按需获取**：`scripts/build.sh` 会把上游仓库浅克隆到 `.zeqi-src/`；也可用 `ZEQI_SRC_DIR` 指向已有本地仓库。
- **同源托管**：前端静态产物打进 Spring Boot jar，`api.ts` 会自动用同源地址，无需配置 CORS。
- **配置外置**：Web 专属覆盖放在 `config/application-web.yaml`，通过 `spring.config.additional-location` 注入，不改动上游根目录 `application.yaml`。
- **数据收敛**：`ZEQI_DATA_DIR` 指向本目录 `data/`，数据库、日志、简历、浏览器 Profile 与源码隔离。
- **数据库自举**：首次启动从 `template/zeqi.db`（官方 Release 的 100% 脱敏模板库）复制出空库，之后所有改动只写 `data/`。

## 前置条件

- **JDK 21**：`build.sh` 检测不到时会自动把便携 JDK 下载到 `runtime/jdk`，无需改动系统；也可手动 `brew install openjdk@21`。
- **Node.js 20.9+**，并可通过 `corepack` 使用 pnpm。
- **本机浏览器**：Google Chrome、Microsoft Edge 或 Chromium（采集登录时由 Patchright 拉起）。
- 平台登录需要**可见的浏览器窗口**；因此适合在带桌面的电脑上运行，不适合纯无头服务器。

## 首次运行

```bash
cd zeqi-web

# 1) 下载脱敏模板库（约几十 MB；若更新包不含则自动回退完整包）
scripts/fetch-template-db.sh

# 2) 自动克隆上游源码，并构建前端静态页 + Patchright driver + 后端 jar（首次较慢）
scripts/build.sh

# 3) 启动
scripts/run.sh
```

浏览器打开 <http://127.0.0.1:9527> 即可。

停止：在运行终端按 `Ctrl+C`（会优雅关闭浏览器与 SQLite WAL）。

> 国内网络默认已走镜像：JDK 用清华 TUNA，npm 用 npmmirror，Release 下载用 `ghfast.top`。
> 可通过 `ZEQI_JDK_MIRROR`、`ZEQI_GH_PROXY` 覆盖；Gradle wrapper 与 Maven 依赖仍从官方源拉取。

## 配置

复制 `.env.example` 为 `.env` 后按需修改；`scripts/*.sh` 自动加载。

常用项：

| 变量 | 默认 | 说明 |
| :--- | :--- | :--- |
| `SERVER_ADDRESS` | `127.0.0.1` | 改 `0.0.0.0` 才能被同局域网其他设备访问 |
| `SERVER_PORT` | `9527` | Web 端口 |
| `ZEQI_DATA_DIR` | `data/` | 所有个人数据根目录 |
| `ZEQI_DB_TEMPLATE` | `template/zeqi.db` | 首次启动的建库模板 |
| `ZEQI_SRC_REPO` | `https://github.com/banbanzhige/zeqi.git` | 上游源码仓库 |
| `ZEQI_SRC_DIR` | `.zeqi-src/` | 上游源码本地目录 |
| `ZEQI_SRC_REF` | 默认分支 | 可选：指定的上游 tag/分支 |
| `ZEQI_BROWSER_EXECUTABLE` | 自动发现 | 指定受控浏览器路径 |

## 局域网访问与安全（务必阅读）

本 Web 版**没有内置登录鉴权**（原桌面版依赖"只能本机访问"来保证安全）。因此：

- 默认只绑定 `127.0.0.1`，最安全。
- 若要临时让手机/平板访问，把 `SERVER_ADDRESS=0.0.0.0`，并**只在可信内网**使用。
- 该实例包含简历、AI Key、平台 Cookie 等敏感数据，且部分管理接口（浏览器设置、诊断导出）仍强制要求**回环地址**访问。
  远程访问时这些设置页会拒绝，属预期行为，请在本机打开配置页。
- 推荐做法：前面挂一层带 Basic Auth 的反向代理（Caddy / Nginx / Tailscale 等），不要把端口直接暴露到公网。

## 目录结构

```text
zeqi-web/
├── README.md
├── .env.example           # 配置样例
├── config/
│   └── application-web.yaml   # Web profile 覆盖
├── scripts/
│   ├── lib.sh             # 环境解析（JDK/Node/路径/上游源码）
│   ├── fetch-jdk.sh       # 下载便携 JDK 21
│   ├── fetch-template-db.sh
│   ├── build.sh
│   ├── run.sh
│   ├── launch.sh          # 启动并自动打开浏览器
│   └── install-desktop-shortcut.sh
├── .zeqi-src/             # 自动克隆的上游源码（gitignored）
├── runtime/               # 便携 JDK（gitignored）
├── template/              # 脱敏模板库（gitignored）
└── data/                  # 运行时个人数据（gitignored）
```

## 常见问题

**启动报"未找到 JDK 21"**
装 JDK 21 后重试，或 `export JAVA_HOME=$(/usr/libexec/java_home -v 21)`。

**页面 404 / 空白**
先跑 `scripts/build.sh`，确认 `.zeqi-src/build/libs/zeqi-*.jar` 已生成；前端静态产物会被打进 jar。

**采集时没有弹出浏览器**
确认本机装有 Chrome/Edge；登录需要可见窗口，检查 `ZEQI_BROWSER_EXECUTABLE` 或设置页的浏览器路径（需本机访问）。

**想重置个人数据**
停止服务后删除 `data/`，下次启动会从模板库重新建空库。

## 后续可演进（非本期范围）

- 加一层登录鉴权 / 反向代理，或改造成多用户 SaaS（需要全表 `user_id` 与 PostgreSQL）。
- 容器化部署（采集需可见浏览器，通常要 Xvfb + VNC）。
- 把桌面壳的托盘/更新能力替换为服务端进程守护。
