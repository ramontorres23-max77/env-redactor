<div align="center">

<img src="icon.png" width="128" alt="Env Redactor 图标">

# Env Redactor

**一款私密、离线的 macOS 应用，用来管理你的 `.env` 文件。**
分享前遮盖密钥、用真实值填充命令、筛选日志、修复连接 URL——所有数据都加密保存在你的 Mac 上。

[English](README.md) · [Português (Brasil)](README.pt-BR.md) · [Español](README.es.md) · **简体中文**

[下载 macOS 版](https://github.com/ramontorres23-max77/env-redactor/releases/latest) · macOS 13 Ventura 及以上 · Apple Silicon 与 Intel

</div>

![环境变量标签页](docs/screenshots/env.png)

## 为什么需要它

把 `.env` 粘贴到聊天、工单或 AI 助手里，会泄露其中所有的密钥。Env Redactor 按项目保存你的 env，并且**一个快捷键就能复制遮盖后的版本**：API 密钥、密码、令牌以及 URL 中的凭据都会变成 `*******`，而无害的值（`PORT`、`NODE_ENV`、公开 URL）保持可读，帮你排查问题的人依然能看懂配置。

无需账号、没有云端、不访问网络。你的数据永远不会离开你的 Mac。

## ⭐ 我最常用的功能

> **遮盖 env，安全地发给 AI 代理和大语言模型检查。**
>
> 这正是我开发 Env Redactor 的初衷。部署前，我会复制遮盖后的 env（`⇧⌘C`），粘贴到 Claude、ChatGPT 或编程代理中，然后问：*“结构对吗？有没有缺少或多余的变量？”*
>
> 助手能看到所有 KEY、注释和无害的值（`PORT`、`NODE_ENV`、URL），因此可以发现缺失的变量、重复项、键名拼写错误或旧配置的残留——**却始终看不到任何真实密钥**。URL 中的凭据同样会被遮盖，所以 `DATABASE_URL` 仍保留原有格式（`postgres://user:*******@host:5432/db`），依然可以检查。
>
> 🔒 **既能获得真正的配置检查，又不会在对话中暴露任何数据。** 敏感信息不会留在聊天记录、服务商日志或代理的上下文中。
>
> 如果助手重新整理了文件，**应用模板** 会把你的真实值放回去。

## 功能

### 🗂 项目
- 每个项目一份 env（例如 *生产*、*预发布*、*本地开发*），显示在侧边栏。
- 新建（`⌘N`）、重命名和删除项目。所有修改自动保存。

### 🔑 环境变量 — 遮盖并复制
- 原生编辑器，支持搜索（`⌘F`，用 `⌘G` / `⇧⌘G` 在匹配项之间跳转）。
- **复制（已遮盖）**（`⇧⌘C`）：复制 env，并把每个密钥替换为 `*******`。计数器会显示将被遮盖的数量。
- **复制原文**：复制真实值，用于粘贴到你自己的托管面板。
- **严格模式**：同时遮盖公开 ID、用户名、邮箱、电话号码和较长的数字账号 ID。
- **重复项**：高亮显示 KEY 出现多次的每一行。
- 智能识别：
  - 含有 `SECRET`、`PASSWORD`、`PASS`、`TOKEN`、`CREDENTIAL`、`AUTH`、`HASH` 或 `DSN` 的键；
  - 包含 `API_KEY`、`PRIVATE_KEY`、`ACCESS_KEY`、`CLIENT_SECRET`、`DATABASE_URL` 等内容的键；
  - URL 中的凭据：`postgres://user:pass@host` → `postgres://user:*******@host`。

### 🧩 应用模板 — 安全地让 AI 整理你的 env
1. 复制遮盖后的 env，让 AI 助手按类别分组（应用提供现成的提示词）。
2. 把回答粘贴到 **应用模板** 中。
3. 应用会保留助手添加的注释和标题，并把每个 `*******` 换回真实值。助手遗漏的键可以追加到 **其他** 分组，不会丢失任何内容。

![应用模板](docs/screenshots/merge.png)

### 💻 命令 — 用真实值填充占位符
粘贴一条命令，应用会用项目 env 中的值自动填充：

| 占位符 | 示例 |
|---|---|
| `${KEY}` | `curl -H "Authorization: Bearer ${API_TOKEN}"` |
| `{{KEY}}` | `{{DATABASE_URL}}` |
| `$KEY` | `psql $DATABASE_URL` |
| `<KEY>` | `<STRIPE_SECRET_KEY>` |
| 自由文本 | `<your session token>` → 模糊匹配到最接近的 env 键 |

- 精确匹配会自动填充；其余情况应用会推荐最接近的键。
- 你可以选择其他键，或手动输入一个值，该值会按项目保存（适合短期有效的 JWT）。
- **填充键值** 会替换从别处复制来的命令中、env 键名旁边的值。

![命令](docs/screenshots/commands.png)

### 📜 日志 — 找到关键的那几行
- 粘贴日志，并按一个或多个关键词筛选。
- **任一**（或）或 **全部**（且）匹配，可选区分大小写。
- 匹配内容会高亮，并保留原始行号。可以只复制筛选结果。

![日志](docs/screenshots/logs.png)

### 🔗 编码 — 修复连接 URL
- 包含 `@`、`$`、`#`、`?`、`/`、`[`、`]` 或 `%` 的密码会破坏 `REDIS_URL`、`DATABASE_URL` 等连接字符串。
- 应用只对密码部分进行百分号编码，并列出每个被修改的字符（`@ → %40`）。
- 当前项目中的每个 URL 都有一键快捷按钮，另外还提供可编码任意字符串的独立编码器。

![编码](docs/screenshots/encoder.png)

### 🪙 令牌 — 一眼看清你的密钥
- 以列表展示项目中的每个 `KEY=value`，默认隐藏。
- 可显示、复制或删除单个令牌，也可以新增令牌。

![令牌](docs/screenshots/tokens.png)

## 安全

| 层级 | 作用 |
|---|---|
| **静态加密** | 所有项目都保存在 `vault.enc` 中，使用 **AES-256-GCM**（Apple CryptoKit）加密。不会写入任何明文。 |
| **密钥存放在钥匙串** | 首次启动时生成一个随机的 256 位密钥，存放在 macOS 登录钥匙串中，绝不与数据放在一起。 |
| **Touch ID 锁** | 应用打开时要求 Touch ID（或 Mac 密码），切到后台后会再次锁定。 |
| **离线** | 没有网络代码、没有统计分析、不会偷偷检查更新。 |
| **故障保护** | 如果保险库无法解密，应用会显示错误并拒绝保存，你的文件永远不会被覆盖。 |

从旧版本升级：明文的 `projects.json` 会在首次启动时自动加密。应用会重新读取并校验加密文件，确认无误后才删除明文文件。

**无法防护的情况：** 已登录你 macOS 账户的人可以解锁你的钥匙串，因此加密强度取决于你的 Mac 密码。它能保护备份、同步文件夹、被复制的文件中的数据，并防止同一台 Mac 上的其他用户读取。

## 安装

1. 从 [最新版本](https://github.com/ramontorres23-max77/env-redactor/releases/latest) 下载 `EnvRedactor-1.0.0-macOS.zip` 并解压。
2. 将 **EnvRedactor.app** 移动到 **应用程序** 文件夹。
3. 本应用是开源的，使用 ad-hoc 签名（未经 Apple 公证），所以首次打开时 macOS 会拦截：
   - 先打开一次，然后前往 **系统设置 → 隐私与安全性**，点击 **仍要打开**；或
   - 在终端运行：
     ```bash
     xattr -dr com.apple.quarantine /Applications/EnvRedactor.app
     ```
4. 首次启动时 macOS 可能询问是否允许应用使用钥匙串：点击 **始终允许**。

## 从源码构建

只需要 Xcode 命令行工具（`xcode-select --install`）：

```bash
git clone https://github.com/ramontorres23-max77/env-redactor.git
cd env-redactor
./build.sh
open EnvRedactor.app
```

`build.sh` 会编译通用二进制（Apple Silicon + Intel）、打包翻译文件并进行 ad-hoc 签名。可用 `BUNDLE_ID=com.you.envredactor ./build.sh` 设置你自己的 bundle identifier。

## 用演示数据试用

```bash
open -n EnvRedactor.app --args --demo
```

演示模式使用独立的文件夹（`EnvRedactor-Demo`）和独立的钥匙串密钥，并跳过锁屏。它无法读取你的真实数据。

## 自定义遮盖规则

创建 `~/Library/Application Support/EnvRedactor/keys.json`，加入你自己的键名：

```json
{
  "neverRedact": ["MY_PUBLIC_BASE_URL", "FEATURE_FLAG_X"],
  "strictOnly": ["MY_ACCOUNT_ID"]
}
```

- `neverRedact`：始终原样显示。
- `strictOnly`：仅在开启严格模式时遮盖。

## 你的数据

| 内容 | 位置 |
|---|---|
| 加密的项目 | `~/Library/Application Support/EnvRedactor/vault.enc` |
| 加密密钥 | 钥匙串访问 → 项目 **EnvRedactor**（账户 `vault-key`） |
| 自定义键列表 | `~/Library/Application Support/EnvRedactor/keys.json` |

更换 Mac 时请使用“迁移助理”（它会一并迁移钥匙串）。只复制 `vault.enc` 而没有密钥是无法打开的。

卸载时，删除应用、上述文件夹以及钥匙串项目：

```bash
rm -rf ~/Library/Application\ Support/EnvRedactor
security delete-generic-password -s EnvRedactor -a vault-key
```

## 语言

应用和本 README 提供 English、Português (Brasil)、Español 和 简体中文 版本。应用会跟随你的 macOS 系统语言。

## 许可证

[MIT](LICENSE)
