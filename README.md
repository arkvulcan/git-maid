# 洄汐 · Git 上传女仆

**给 DeepSeek Harness（DSH）用的项目收纳模式** —— 一只住在 Git 里的上传女仆。

[![女仆核验](https://github.com/arkvulcan/git-maid/actions/workflows/maid-check.yml/badge.svg)](https://github.com/arkvulcan/git-maid/actions/workflows/maid-check.yml)

> 活做完了，喊她一声：她清点、过一遍规矩、收进 Git、打上版本，再递你一张回执。

An intake mode for DeepSeek Harness (DSH): hand a local folder to the agent, and get a versioned, checksummed, auditable receipt on GitHub.

## 为什么是「女仆」

项目做完之后，最后那一步常常最磨人：哪些文件能带？`.env` 带没带上去？这次版本叫什么？README 的目录更新了吗？真的推上去了吗？Release 发了吗？

这些判断都不难，难的是每次都要重新想，而且容易漏。洄汐把这件收尾的事变成一套固定的仪式：**点名一个文件夹 → 先看后收 → 留账 → 回执。** 她不评价作品，也不改项目里的一个字——她只负责把它清点清楚、按规矩放好。

## 她是给 DSH 用的模式

她不是插件，不是后台服务，也不是 GitHub 上的自动机器人。她是一份交给 **DeepSeek Harness（DSH）** 里 agent 的工作模式：

| 组成 | 是什么 |
|---|---|
| [MAID.md](MAID.md) | 守则：怎么接项目、收什么、不收什么、怎么回执 |
| [tools/maid.ps1](tools/maid.ps1) | 女仆的手脚：`wake` / `scan` / `upload` / `push` / `release` / `check` / `list` / `connect` |
| [tools/policy.json](tools/policy.json) | 规矩的数字与名单：大小上限、略过目录、密钥形态 |
| [tests/run-tests.ps1](tests/run-tests.ps1) | 在临时副本里把规矩演一遍，不碰真仓库 |
| [.github/workflows/maid-check.yml](.github/workflows/maid-check.yml) | 门外的核验：每次推送重算全部指纹，并跑一遍自测 |

把这份交代交给 DSH 里的 agent——让它读 `MAID.md`——它就会照守则成为洄汐：接住你点名的项目，跑脚本，把结果说给你听。**女仆在 DSH 里，屋子在 GitHub 上。** 没有常驻进程，也没有 watcher；你叫她的时候，她才动。

## 收纳间

<!-- MAID:INDEX:START -->
| 最近收进 | 项目 | 文件 | 大小 | 版本 |
|---|---|---:|---:|---|
| 2026-12-26 | [GitHub 绿格子小抄](projects/2026-12-25-green-grid-cheatsheet/) | 4 | 39.8 KiB | v3 · `2026-12-25-green-grid-cheatsheet-v3` |
<!-- MAID:INDEX:END -->

## 怎么唤醒她

准备：**PowerShell 7**（`pwsh`）、**Git**（能完成 GitHub 的 HTTPS 认证，例如带 Git Credential Manager）、一个 GitHub 账号。

第一次用，先让 Git Credential Manager 替你登录；钥匙留在本机，不进仓库也不进聊天：

```powershell
git credential-manager github login --device   # 或 --web，按提示在浏览器里授权
```

### 把屋子搭起来

```powershell
# 1. 拿到女仆：在 GitHub 上 Fork，或直接 clone
git clone https://github.com/arkvulcan/git-maid.git
cd git-maid

# 2. 看她醒着没有：git、仓库、钥匙、登录身份、收纳间
pwsh -NoProfile -File ./tools/maid.ps1 wake

# 3. 第一次接上你自己的 GitHub：建库、设 remote 与署名、开张、推送
#    不带 -Public 时建的是私有库；要公开收纳间再加 -Public
pwsh -NoProfile -File ./tools/maid.ps1 connect -RepoName git-maid -Public
```

`connect` 会：用当前钥匙确认你是谁 → 在你账号下建库（已存在就复用，不改可见性）→ 把 `origin` 指向它 → 把提交邮箱设成**你这个 GitHub 账号的 noreply**（`<id>+<login>@users.noreply.github.com`，当场从登录身份取得）→ 文件夹还没 `git init` 的话先 `git init -b main` → 只 `git add` 明确列出的文件开张 → 推送 `main`。

- 名字被占用或想换一个：`-RepoName <你的库名>`。
- 下载 ZIP 解压（没有 git 历史）也能走同一条路，`connect` 会自己开张。
- 用这个模式收你自己的项目，先私有更稳妥；决定公开之前，先人工看过会公开的内容。

搭好之后，在 DSH 里打开这个文件夹（或把路径告诉 agent），说：

```text
读 <git-maid 文件夹>/MAID.md，照守则当我的 Git 上传女仆。先 wake 给我看。
```

## 怎么把项目交给她（接项目）

核心只有一句话：**把项目的本地文件夹路径点名给她，再给这张单子。**

```text
照 MAID.md 接项目：
  文件夹：C:\work\my-finished-project
  版本名：2026-12-25-my-first-project
  标题：我的第一个项目
  说明：做完的第一版。
  排除：drafts, *.psd
  原片：不带
```

`文件夹` 必须是她读得到的本机路径；其余项按需，版本名不填时会从英文文件夹名推（中文名请明确给）。她不会翻别处，也不会自己去找项目。

### 分次交付：一天做一点，一天收一版

项目不用一口气做完才交。**同一个版本名可以反复 `upload`**，她认得这是第几版：

- 第 1 天「建表」：交第一份真东西，`upload` 就是 **收进 v1**，tag `<版本名>-v1`，Release 附 `<版本名>-v1.zip`。
- 第 2 天「补内容」：在源文件夹里改一改、添一点、删掉不要的，**用同一个 `-Slug` 再 `upload`**——自动成为 **续收 v2**，tag `<版本名>-v2`。
- 第 3 天「编文案」：再交一版 → **续收 v3**，tag `<版本名>-v3`。

续收按最新源文件夹同步 `projects/<版本名>/`：改的覆盖、新的加上、源里删掉的也从最新快照移除（旧版仍留在 git 历史与旧 tag 里）。每次 `upload` 重写 manifest（带 `version` 与 `changes`）和 `.sha256`，更新目录，打新 tag、发新 Release。每次必须有**真实改动**——新增、修改或删除文件；和上一版一模一样会被拒绝，不会产生空 commit。

`Title` / `Notes` 不传就沿用上一版；`Sign`、`Exclude`、`WithMedia` 每次按这次传的来。

```powershell
# 第 1 天（v1）
pwsh -NoProfile -File ./tools/maid.ps1 upload <文件夹> -Slug 2026-12-25-green-grid-cheatsheet -Title "GitHub 绿格子小抄" -Notes "第 1 天：建表。"
# 第 2 天，改完源文件夹，再交一次（v2）
pwsh -NoProfile -File ./tools/maid.ps1 upload <文件夹> -Slug 2026-12-25-green-grid-cheatsheet -Notes "第 2 天：补上实操。"
# 第 3 天，改完源文件夹，再交一次（v3）
pwsh -NoProfile -File ./tools/maid.ps1 upload <文件夹> -Slug 2026-12-25-green-grid-cheatsheet -Notes "第 3 天：编好文案。"
```

### 也可以用 GitHub 的「项目委托单」

在收纳间里新建 Issue 时选 **项目委托单**（模板在 [commission.yml](.github/ISSUE_TEMPLATE/commission.yml)）。填好标题、版本名、说明、排除项、是否带原片、署名，再把正文交给 DSH 里的女仆，并另告她本机文件夹的位置——**不要把本地绝对路径写进公开 Issue**。

要续收也不用换版本名：填同一个版本名，标题和说明留空就是沿用上一版。委托单每次交付都可以新开一张。

这是一张写给女仆的委托记录，不是自动触发器：她不会盯着 Issues，也没有后台会替她开工。公开收纳间里的委托单不会被维护者执行；要用，请先 Fork / `connect` 到你自己的账号下再建单。没有 GitHub 账号或不想建单，直接把上面那几行话交给她就行。

### 她接住之后会发生什么

1. **醒来（wake）**：确认本机手脚——git、仓库、钥匙、登录身份——都在。
2. **只看一眼（scan）**：只读清点那个文件夹，告诉你哪些会收、哪些略过、为什么；碰到密钥形态或超过上限，只报文件与行号（不打内容）并停下来。
3. **等你点头**：她先报告，主人说「收」或「传」才真的动手。
4. **收进来（upload）**：第一版是**收进**；同一个版本名再交，就是**续收**（v2、v3…）。先在临时目录搭好新快照、逐个复核字节与 SHA-256 → 写 manifest 与 `.sha256` → 更新本页目录 → 只 `git add` 这次的路径 → 提交 → 打 `<版本名>-vN` tag → 推送 → 建同名 Release（附 `<版本名>-vN.zip`）→ 递回执。旧版仍在 git 历史、旧 tag 与旧 Release 里。
5. **再核一遍（check）**：重算每件东西的指纹、重扫密钥、查有没有多出来没人认领的文件。GitHub Actions 每次推送也跑同一条。

`-Sign <名字>` 可以换提交上的显示名（默认「洄汐」）；**只换名字，邮箱始终是你的 GitHub noreply**，贡献都算在你的账号上。

### 回执长这样

```text
── 回执 ─────────────────────────────
续收：我的第一个项目（第 2 版）
版本：2026-12-25-my-first-project-v2（tag）
提交：1a2b3c4（署名 洄汐）
改动：新增 1 · 修改 1 · 删除 1
文件：12 个 · 3.4 MiB
略过：2 项 — .env（名字像凭据/隐私文件）、clip.mp4（原片/音频（默认不带））
指纹：maid/manifests/2026-12-25-my-first-project.json
Release：https://github.com/<owner>/<repo>/releases/tag/2026-12-25-my-first-project-v2
────────────────────────────────────
```

第一次收进时，抬头是「收进」，没有「改动」那一行；续收时抬头是「续收」并列出新增 / 修改 / 删除。同一份回执会出现在三处：屏幕、Release 正文、本页的收纳间目录（一行）。

## 女仆的规矩（摘要）

- **只收点名的那一件**：只读交到她手里的文件夹，不翻别处；不把女仆自己的屋子或它的上级目录、系统盘根目录、用户主目录当项目收。
- **只复制，不动原件**；不创作、不评价、不改项目里的字。
- **默认不收**：`.env*`、`*.pem`、`*.key`、`id_rsa*`、`.npmrc`、`.netrc`、cookies 等凭据文件；`.git`、`node_modules`、`.venv`、`dist`、`build` 等缓存与依赖；`*.log`、`*.tmp`、`*.bak`；`.dsh`、`.dsh-im`、`sessions`、`.ssh`、`.gnupg` 等会话与私密目录；原片与音频（要带得明说 `-WithMedia`）。还可用 `-Exclude` 点名再略过一些。
- **拦得住**：单文件超过 50 MiB、整个项目超过 512 MiB、文件超过 5000 个不收；文本里扫到高置信度的密钥形态（GitHub token、OpenAI 风格 key、AWS access key、Slack token、私钥块），停下来只报「文件:行号 + 类别」，**不打印命中的内容**，没有开关可以越过。
- **分次交付**：同一个版本名可以反复 `upload`：第一次收进 v1，之后每次有真实改动就自动续收成 v2、v3……；和上一版一模一样会被拒，不出空 commit。`Title` / `Notes` 不传沿用上一版，`Sign` / `Exclude` / `WithMedia` 每次可改。
- **留指纹**：每个版本都有 `maid/manifests/<版本名>.json`（带 `version`、`tag`、`changes`）和 `.sha256`——文件数、字节数、每个文件的 SHA-256；CI 每次都会重算。
- **不动历史**：只 `git add` 点名的路径，不 `git add -A`，不 `push --force`；已收进来的版本不改，新的续收成为下一版（旧版留在 git 历史、旧 tag 与旧 Release 里）。
- **不替主人决定公开**：`connect` 默认建私有库；`-Public` 才建公开库。公开前先看过历史与内容——Git 历史和 Release 附件一旦公开就收不回来了。
- **回执**：收完给一张——版本（tag）、commit、文件数、总字节、略过了什么、Release 在哪儿。

完整守则见 [MAID.md](MAID.md)。

## 命令一览

```powershell
pwsh -NoProfile -File ./tools/maid.ps1 wake
pwsh -NoProfile -File ./tools/maid.ps1 scan <文件夹> [-Exclude <通配符>] [-WithMedia]
pwsh -NoProfile -File ./tools/maid.ps1 upload <文件夹> -Slug <版本名> [-Title <标题>] [-Notes <说明>] [-Sign <署名>] [-Exclude <通配符>] [-WithMedia] [-NoPush] [-SkipRelease]
pwsh -NoProfile -File ./tools/maid.ps1 push
pwsh -NoProfile -File ./tools/maid.ps1 release <版本名>
pwsh -NoProfile -File ./tools/maid.ps1 check
pwsh -NoProfile -File ./tools/maid.ps1 list
pwsh -NoProfile -File ./tools/maid.ps1 connect [-RepoName <库名>] [-Public]
```

| 命令 | 做什么 |
|---|---|
| `wake` | 自检：git、仓库分支、提交数、origin、钥匙、登录身份、已收项目数 |
| `scan` | 只清点，不写任何文件；有拦截项时退出码 1 |
| `upload` | 收进 / 续收一个项目（同一个版本名有真实改动就自动升版），走完整条流水线，打回执 |
| `push` | 重试 `git push --follow-tags origin main` |
| `release <版本名>` | 补发 / 重试**最新版**的 Release 和 zip 附件（可重复执行；也可以写最新版的 tag） |
| `check` | 重算全部 manifest 的指纹、重扫密钥、查多出来的文件；CI 跑这条 |
| `list` | 列出已收进来的项目 |
| `connect` | 第一次接上 GitHub：建库（或复用）→ 配 remote 与署名 → 开张 → 推送 |

参数名不区分大小写。同名 `-Slug` 的 `upload` 会自动续收；每次必须有真实改动（新增 / 修改 / 删除文件），无改动会被拒。tag 为 `<版本名>-vN`，附件为 `<版本名>-vN.zip`。`Title` / `Notes` 不传沿用上一版，`Sign` / `Exclude` / `WithMedia` 每次可改。`release` 只补发最新版。

`upload` 之后如果推送或 Release 失败：提交和 tag 已留在本地，修好后用 `push` / `release <版本名>` 补上。

## 她在 DSH 里是什么，不是什么

- 她是 DSH 里的**角色化工作模式**，不是 DSH 的内置功能或插件。DSH 的 agent 本来就能读文件、跑命令；这份守则把「上传一个项目」变成一套可重复、可验收的做法。
- **判断留给 agent**：读守则、跑脚本、把结果说成人话；**规矩留给脚本**：数字、名单、哈希、拦截写死在 `policy.json` 与 `maid.ps1` 里，不靠临场发挥；**复核留给 CI**：哪怕女仆自己忘了，Actions 也会把指纹再算一遍。
- 她不会定时运行、不监听 Issues、不在后台常驻；不创作、不评价、不替项目改字；不删原件；不碰你点名文件夹以外的东西。
- 她的「钥匙」只从 `GITHUB_TOKEN` / `GH_TOKEN` 或本机 Git Credential Manager 取，只在内存里用；令牌不进仓库、不进日志、不进回执。

## 自测

```powershell
pwsh -NoProfile -File ./tests/run-tests.ps1
```

全部在临时副本里跑：不连 GitHub、不碰真仓库。CI 里跑的是同一条命令，外加一次 `check`。

## 第一次接上 GitHub 的小抄

1. `git credential-manager github login --device`（或 `--web`）—— 授权一次；钥匙落在本机 Git Credential Manager。
2. `pwsh -NoProfile -File ./tools/maid.ps1 wake`——看到「女仆在」。
3. `pwsh -NoProfile -File ./tools/maid.ps1 connect [-RepoName <库名>] [-Public]`——建库 / 配 remote / 设 noreply 署名 / 开张 / 推送。**默认库名 `git-maid`，默认私有**；公开要显式 `-Public`。
4. 之后每次：把项目文件夹交给她，先 `scan`，说「收」后再 `upload`。

## 收纳间的结构

```text
README.md                         门面 + 自动生成的目录
MAID.md                           女仆守则（给 DSH 里 agent 的模式说明）
LICENSE                           MIT
SECURITY.md                       安全说明
.gitattributes                    禁止行尾转换，保住指纹
tools/maid.ps1                    女仆本人
tools/policy.json                 规矩的数字与名单
tests/run-tests.ps1               在临时副本里自测规矩
.github/workflows/maid-check.yml  每次推送都重算指纹（CI）
.github/ISSUE_TEMPLATE/commission.yml  项目委托单（可选）
projects/<版本名>/                收进来的项目内容
maid/manifests/<版本名>.json      最新版的指纹与清单（version / tag / changes）
maid/manifests/<版本名>.sha256    sha256sum 格式的指纹
```

旧版本的 manifest 还留在 git 历史里，例如 `git show <版本名>-v1:maid/manifests/<版本名>.json`；每个版本的快照也可以用对应的 tag 查看（`<版本名>-v1`、`<版本名>-v2`……）。

## 许可

[MIT](LICENSE) © 2026 洄汐。

—— 女仆在。灯亮着，东西交给我。
