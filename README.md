<div align="center">

<img src="icon.png" width="128" alt="Env Redactor icon">

# Env Redactor

**A private, offline macOS app for your `.env` files.**
Mask secrets before you share them, fill commands with real values, filter logs and fix connection URLs — with everything encrypted on your Mac.

**English** · [Português (Brasil)](README.pt-BR.md) · [Español](README.es.md) · [简体中文](README.zh-CN.md)

[Download for macOS](https://github.com/ramontorres23-max77/env-redactor/releases/latest) · macOS 13 Ventura or later · Apple Silicon & Intel

</div>

![Env tab](docs/screenshots/env.png)

## Why

Pasting a `.env` into a chat, a ticket or an AI assistant leaks every secret in it. Env Redactor keeps your env files per project and gives you a **masked copy in one shortcut**: API keys, passwords, tokens and credentials inside URLs become `*******`, while harmless values (`PORT`, `NODE_ENV`, public URLs) stay readable, so whoever helps you still understands the setup.

No account, no cloud, no network access. Your data never leaves your Mac.

## ⭐ The feature I use most

> **Mask the env and send it safely to AI agents and LLMs.**
>
> This is what I built Env Redactor for. Before deploying, I copy the masked env (`⇧⌘C`) and paste it into Claude, ChatGPT or a coding agent and ask: *"Is this structure right? Is anything missing or left over?"*
>
> The assistant sees every KEY, the comments and the harmless values (`PORT`, `NODE_ENV`, URLs), so it can spot a missing variable, a duplicate, a typo in a key name or a leftover from an old setup — **without ever seeing a real secret**. Credentials inside URLs are masked too, so `DATABASE_URL` keeps its shape (`postgres://user:*******@host:5432/db`) and can still be checked.
>
> 🔒 **You get a real review of your configuration without exposing any data in the conversation.** Nothing sensitive ends up in the chat history, in the provider's logs or in the agent's context.
>
> If the assistant reorganizes the file, **Apply template** puts your real values back.

## Features

### 🗂 Projects
- Keep one env per project (e.g. *Production*, *Staging*, *Local Dev*) in the sidebar.
- Create (`⌘N`), rename and delete projects. Every change is saved automatically.

### 🔑 Env — mask and copy
- Native editor with search (`⌘F`, `⌘G` / `⇧⌘G` to jump between matches).
- **Copy masked** (`⇧⌘C`): copies the env with every secret replaced by `*******`. A counter shows how many values will be masked.
- **Copy raw**: copies the real values, for when you paste into your own hosting panel.
- **Strict mode**: also masks public IDs, usernames, emails, phone numbers and long numeric account IDs.
- **Duplicates**: highlights every line whose KEY appears more than once.
- Smart detection:
  - keys with `SECRET`, `PASSWORD`, `PASS`, `TOKEN`, `CREDENTIAL`, `AUTH`, `HASH` or `DSN`;
  - keys containing `API_KEY`, `PRIVATE_KEY`, `ACCESS_KEY`, `CLIENT_SECRET`, `DATABASE_URL` and similar;
  - credentials inside URLs: `postgres://user:pass@host` → `postgres://user:*******@host`.

### 🧩 Apply template — let an AI organize your env safely
1. Copy the masked env and ask an AI assistant to group it by category (the app gives you a ready-made prompt).
2. Paste the answer back into **Apply template**.
3. The app keeps the assistant's comments and headers and puts each real value back in place of `*******`. Keys the assistant forgot can be appended under an **Others** section, so nothing is lost.

![Apply template](docs/screenshots/merge.png)

### 💻 Commands — fill placeholders with real values
Paste a command and the app fills in the values from the project env:

| Placeholder | Example |
|---|---|
| `${KEY}` | `curl -H "Authorization: Bearer ${API_TOKEN}"` |
| `{{KEY}}` | `{{DATABASE_URL}}` |
| `$KEY` | `psql $DATABASE_URL` |
| `<KEY>` | `<STRIPE_SECRET_KEY>` |
| free text | `<your session token>` → fuzzy-matched to the best env key |

- Exact matches are filled automatically; for the rest the app suggests the closest keys.
- You can pick another key or type a manual value, which is saved per project (handy for short-lived JWTs).
- **Fill keys** replaces the values next to env key names in a command you pasted from somewhere else.

![Commands](docs/screenshots/commands.png)

### 📜 Logs — find the lines that matter
- Paste a log and filter it by one or more words.
- **Any** (OR) or **All** (AND) matching, optional case sensitivity.
- Matches are highlighted, with original line numbers. Copy only the filtered lines.

![Logs](docs/screenshots/logs.png)

### 🔗 Encode — fix connection URLs
- Passwords with `@`, `$`, `#`, `?`, `/`, `[`, `]` or `%` break connection strings like `REDIS_URL` and `DATABASE_URL`.
- The app percent-encodes only the password part and shows each character it changed (`@ → %40`).
- One-click shortcuts for every URL in the current project, plus a standalone encoder for any string.

![Encode](docs/screenshots/encoder.png)

### 🪙 Tokens — your keys at a glance
- Every `KEY=value` of the project as a list, hidden by default.
- Reveal, copy or delete a single token, or add a new one.

![Tokens](docs/screenshots/tokens.png)

## Security

| Layer | What it does |
|---|---|
| **Encryption at rest** | All projects are stored in `vault.enc`, encrypted with **AES-256-GCM** (Apple CryptoKit). Nothing is written in plain text. |
| **Key in the Keychain** | A random 256-bit key is created on first launch and stored in your macOS login Keychain, never next to the data. |
| **Touch ID lock** | The app asks for Touch ID (or your Mac password) when it opens and locks again when it goes to the background. |
| **Offline** | No network code, no analytics, no updates phoning home. |
| **Fail-safe** | If the vault can't be decrypted, the app shows an error and refuses to save, so your file is never overwritten. |

Upgrading from an older version: a plain `projects.json` is encrypted automatically on first launch. The app reads the encrypted file back and checks it before deleting the plain one.

**What it doesn't protect against:** someone who is logged in to your macOS account can unlock your Keychain, so the encryption is as strong as your Mac password. It protects your data in backups, synced folders, copied files and from other users of the same Mac.

## Install

1. Download `EnvRedactor-1.0.0-macOS.zip` from the [latest release](https://github.com/ramontorres23-max77/env-redactor/releases/latest) and unzip it.
2. Move **EnvRedactor.app** to **Applications**.
3. The app is open source and ad-hoc signed (not notarized by Apple), so macOS blocks it the first time:
   - Open it once, then go to **System Settings → Privacy & Security** and click **Open Anyway**; or
   - run this in Terminal:
     ```bash
     xattr -dr com.apple.quarantine /Applications/EnvRedactor.app
     ```
4. On first launch macOS may ask to let the app use the Keychain: click **Always Allow**.

## Build from source

Only the Xcode Command Line Tools are needed (`xcode-select --install`):

```bash
git clone https://github.com/ramontorres23-max77/env-redactor.git
cd env-redactor
./build.sh
open EnvRedactor.app
```

`build.sh` compiles a universal binary (Apple Silicon + Intel), bundles the translations and signs the app ad-hoc. Set `BUNDLE_ID=com.you.envredactor ./build.sh` to use your own bundle identifier.

## Try it with demo data

```bash
open -n EnvRedactor.app --args --demo
```

Demo mode uses its own folder (`EnvRedactor-Demo`) and its own Keychain key, and skips the lock screen. It can't read your real data.

## Customize what gets masked

Create `~/Library/Application Support/EnvRedactor/keys.json` to add your own key names:

```json
{
  "neverRedact": ["MY_PUBLIC_BASE_URL", "FEATURE_FLAG_X"],
  "strictOnly": ["MY_ACCOUNT_ID"]
}
```

- `neverRedact`: always shown as is.
- `strictOnly`: masked only when Strict mode is on.

## Your data

| What | Where |
|---|---|
| Encrypted projects | `~/Library/Application Support/EnvRedactor/vault.enc` |
| Encryption key | Keychain Access → item **EnvRedactor** (account `vault-key`) |
| Custom key lists | `~/Library/Application Support/EnvRedactor/keys.json` |

To move to a new Mac, use Migration Assistant (it moves the Keychain too). Copying `vault.enc` alone isn't enough without the key.

To uninstall, delete the app, the folder above and the Keychain item:

```bash
rm -rf ~/Library/Application\ Support/EnvRedactor
security delete-generic-password -s EnvRedactor -a vault-key
```

## Languages

The app and this README are available in English, Português (Brasil), Español and 简体中文. The app follows your macOS language.

## License

[MIT](LICENSE)
