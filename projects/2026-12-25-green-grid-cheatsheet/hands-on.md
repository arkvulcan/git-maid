# 真的点亮一次 · 上手实操

> 《GitHub 绿格子小抄》 · 第 2 天：上手实操 · 第 2 版 · 2026-12-25
>
> 依据：GitHub 官方文档（英文版，2026-12-25 查阅）。规则会变，以文末官方链接的原文为准。

规则表在 [什么算贡献？](what-counts.md)。这一篇只做一件事：**在自己的 GitHub 账号下，真的做一次会被计入的提交，并一步步核对。**

先说清楚：**做了不等于马上亮。** 官方口径是符合要求的贡献可能要等**最多 24 小时**才出现在图上（第 6 节）。这篇不承诺「秒亮」，只把该做对的地方做对、该查的地方查到。

文里 `<你的用户名>`、`<你的邮箱>`、`<仓库名>` 这类尖括号都是占位符，换成你自己的；示例邮箱都是假值，别照抄。

## 0. 先看终点：一条 commit 要过四道门

官方列的条件，必须**全部**满足（[Contribution criteria for commits](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#contribution-criteria-for-commits)）：

1. **邮箱对**：做这次提交用的邮箱已关联到你的 GitHub 账号，或是 GitHub 提供给你的 `noreply` 邮箱。
2. **仓库对**：提交在**独立仓库**（standalone repository，**不是 fork**）里。
3. **分支对**：提交落在仓库的**默认分支**，或 `gh-pages` 分支（用于 project sites 的仓库）。
4. **关系对**：至少满足一条——你是该仓库的 collaborator，或是拥有该仓库的组织成员；你 fork 过该仓库；你在该仓库开过 pull request 或 issue。

最直接的路是：**用自己的账号新建一个独立仓库，在它的默认分支上提交。** 下面的步骤就沿这条路走；容易悄悄踩坑的是邮箱、分支，还有私有仓库的可见性开关。

## 1. 先查自己的 commit 邮箱

### 1.1 本机现在用的是哪个邮箱

```text
git config user.email
```

- **有输出**：这就是当前仓库生效的提交邮箱。它可能来自本仓库的单独设置，也可能继承自全局或系统配置。
- **什么都没输出**：本机没设提交邮箱。先设好再做提交，别让 Git 用猜的或直接报错。
- 想看这个值是从哪份配置来的：`git config --show-origin user.email`。
- 只看全局设置：`git config --global user.email`。

记住：这条命令查的是「**以后**提交会用哪个邮箱」，不是「上一条提交实际用了哪个」。提交完还要按第 4 节核对提交里真正记下的地址。

### 1.2 在 GitHub 上确认：这个邮箱有没有关联到你的账号

GitHub 靠提交里记的邮箱把贡献认到你头上（[Email addresses](https://docs.github.com/en/account-and-profile/concepts/email-addresses)）。拿 1.1 的输出到网页上对一遍：

1. 右上角头像 → **Settings**。
2. 左侧「Access」栏 → **Emails**。
3. 看邮箱列表：`git config user.email` 的输出应当**在列表里**，且是**已验证（Verified）**的地址，或者是 GitHub 提供的 `noreply` 地址。

三种结果：

- **在列表里** → 过关，去第 2 节。
- **不在列表里，但确实是你自己的邮箱** → 在「Add email address」里加上它，并按邮件提示完成验证（[Adding an email address](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/adding-an-email-address-to-your-github-account)、[Verifying your email address](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/verifying-your-email-address)）。官方的 Troubleshooting 说：把提交用的邮箱加到账号后，贡献图会自动重建（也要给点时间，见第 6 节）。
- **不是你的、加不进去** → 别硬用。换成已关联到账号的邮箱或你的 `noreply` 地址，按 1.4 改，再做提交。

两个官方细节：

- `you@laptop.local` 这类通用邮箱地址**加不进** GitHub 账号，用它做过的提交不会关联到你的贡献图（[Troubleshooting](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#your-local-git-commit-email-isnt-connected-to-your-account)）。
- 从账号里**移除**某个邮箱、或把它移给别的账号，用它做过的历史贡献就不再显示；把那个邮箱原样加回账号可以恢复归属（不需要还能登进那个邮箱），刷新同样可能要等最多 24 小时。

### 1.3 `noreply` 地址怎么写

不想在公开提交里露私人邮箱，就用 GitHub 发给你的 `noreply` 地址。它也算「关联到你的账号」。格式看账号注册时间（[Email addresses reference](https://docs.github.com/en/account-and-profile/reference/email-addresses-reference#your-noreply-email-address)）：

| 你的账号 | `noreply` 地址长什么样 |
|---|---|
| 2017 年 7 月 18 日**之后**创建 | `ID+USERNAME@users.noreply.github.com`，即**数字 ID + `+` + 你的用户名**。格式示例（假值）：`12345678+your-username@users.noreply.github.com` |
| 2017 年 7 月 18 日**之前**创建，且当时已启用「Keep my email address private」 | `USERNAME@users.noreply.github.com` |

怎么拿到自己那个：

- **别自己编数字 ID。** 到 Settings → Emails，勾选（或取消再重新勾选）**Keep my email addresses private**，页面会显示属于你的 `noreply` 地址，照抄。官方也说了，想看带 ID 的版本，就在邮箱设置里勾上或取消再重新勾上这个选项（[原文](https://docs.github.com/en/account-and-profile/reference/email-addresses-reference#your-noreply-email-address)）。
- 用的是旧式 `USERNAME@users.noreply.github.com` 的话：之后**改了 GitHub 用户名**，用旧地址做过的提交就不再关联账号；带数字 ID 的版本不受改名影响。

开了「Keep my email addresses private」之后，网页端做的提交默认也走 `noreply`，而且不能再改作者邮箱（[Setting your commit email address](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/setting-your-commit-email-address)）。想再加一道保险，可以勾上 **Block command line pushes that expose my email**：之后每次 push，GitHub 会检查最近一次提交，若作者邮箱是你账号的私有邮箱，就拦下这次 push 并提醒你（[官方](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/blocking-command-line-pushes-that-expose-your-personal-email-address)）。

### 1.4 怎么改

**全机所有仓库都用这个地址（全局设置）：**

```text
git config --global user.email "<你的邮箱>"
```

**只改当前这一个仓库（仓库内设置，会覆盖全局）：**

```text
cd <仓库文件夹>
git config user.email "<你的邮箱>"
```

改完确认一下：

```text
git config user.email
```

回显应当就是刚设的地址（[官方：Setting your commit email address in Git](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/setting-your-commit-email-address#setting-your-commit-email-address-in-git)）。

官方提醒：**新设置只对之后的新提交生效**；之前做过的提交仍然记着旧邮箱。所以最省事的顺序是——先把邮箱定对，再做第一次提交。

顺带一句：`user.email` 管归属；提交上显示的名字由 `user.name` 决定，例如 `git config --global user.name "<你的显示名>"`。显示名只是给人看的，贡献算不算看的是邮箱。

## 2. 建一个独立、非 fork 的仓库

关键两条：

- **独立仓库 = 你自己新建的仓库，不是点 Fork 抄来的。** 官方原话：commits made in a fork will not count toward your contributions——fork 里的提交不算贡献；官方给的出路是开 pull request 把改动合进上游仓库（[Troubleshooting](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-made-in-a-fork)）。
- **提交要落在默认分支**（新建仓库一般叫 `main`，以你仓库页面显示的为准），或者是用作 project sites 的仓库的 `gh-pages` 分支。随手开的功能分支不在其列，见第 7 节。

网页上新建（[Quickstart for repositories](https://docs.github.com/en/repositories/creating-and-managing-repositories/quickstart-for-repositories)）：

1. 右上角 `+` → **New repository**。
2. 填一个简短好记的仓库名，例如 `my-first-contribution`。
3. 选可见性：**Public** 或 **Private**。两个都行，只是规则不同——公开仓库的贡献人人可见；私有仓库默认不展示，要按第 5 节去开开关。
4. 把 **Add README** 拨到 **On**。
5. 点 **Create repository**。

建好后，记住仓库页面显示的默认分支名（比如 `main`）；页面上也不会写「forked from …」，是一个独立仓库。

**已经有一个不是 fork 的自有仓库**？直接用它做，下面的步骤一样。是某个仓库的 fork？别在里面做这次练习：按上面新建一个，或者走官方的 PR 合入路线。

## 3. 从 commit 到 push：最小步骤

### 路线 A：刚新建的仓库（带 README，推荐）

1. 克隆到本机（地址换成你自己的）：

```text
git clone https://github.com/<你的用户名>/<仓库名>.git
cd <仓库名>
```

2. 确认这个仓库的提交邮箱对不对：

```text
git config user.email
# 不对的话补一条：git config user.email "<你的邮箱>"
```

3. 做一个**真实的改动**：打开 `README.md` 加一行自己的介绍，或新建一个小文件（比如 `notes.md`）。
4. 把改动记进提交，再推上去：

```text
git status
git add README.md
git commit -m "Add my first note"
git push
```

- `git status` 先看一眼改了哪些文件；`git add` 只加你要提交的那个（换了文件名就换成你的文件名）。
- `git commit` 在本地生成提交；`git push` 把它送到 GitHub。
- 克隆出来的分支已经跟踪远程同名分支，直接 `git push` 即可（官方 Quickstart 用的写法是 `git push --set-upstream origin HEAD`，作用相同）。

### 路线 B：从已有的本地文件夹起一个新库

手上已经有一个本地项目文件夹，想直接把它推成新仓库：

1. 在 GitHub 上新建仓库，**不要**勾 Add README、.gitignore 或 license（建成空仓库，免得和本地冲突）。
2. 在本地（[Adding a local repository to GitHub using Git](https://docs.github.com/en/migrations/importing-source-code/using-the-command-line-to-import-source-code/adding-locally-hosted-code-to-github#adding-a-local-repository-to-github-using-git)）：

```text
cd <你的项目文件夹>
git init -b main
git config user.email
# 不对的话补一条：git config user.email "<你的邮箱>"
git add README.md
git commit -m "Add my first note"
git remote add origin https://github.com/<你的用户名>/<仓库名>.git
git remote -v
git push -u origin main
```

- `git init -b main` 需要 Git 2.28 或更新版本；本地默认分支若叫别的名字，最后一条里的 `main` 换成你的默认分支名。
- `git add README.md` 换成你要收进第一次提交的真实文件；仓库里还没有 README 就先写一个。
- `git remote -v` 核对 `origin` 指向的是你刚建的仓库；`git push -u origin main` 推上去并记住跟踪关系。

### 两条路线都注意

- push 需要本机能通过 GitHub 的命令行认证（HTTPS 凭据管理器、SSH 密钥等，哪种顺手用哪种）。认证只决定推不推得上去，不决定贡献算不算。
- 不要用别人的名字或邮箱提交（例如 `git commit --author` 填别人）；归属看的就是提交里记录的作者邮箱。
- 要的是一条**真实**的提交：改点真东西，不需要空提交，也不需要改日期。

## 4. push 后核对：这条 commit 的 author 邮箱到底是什么

`git config user.email` 只是「配置说以后用什么」；**实际写进提交里的**要这样查。

### 看最近一条提交的作者

```text
git log -1 --format='%an <%ae>'
```

输出形如：

```text
Example Name <12345678+your-username@users.noreply.github.com>
```

尖括号里的就是这条提交的 author 邮箱。它必须是你账号上已关联的邮箱，或你的 `noreply` 地址。对不上就看本节的「对不上怎么办」。

> 用 PowerShell、cmd 还是 Git Bash 都可以：单引号在 PowerShell 和 Git Bash 里原样传给 Git；cmd 不认单引号，就把整段换成双引号 `"%an <%ae>"`。

### 或者把最近一条提交打成 patch，看 `From:` 行

```text
git format-patch -1 --stdout
```

开头几行长这样：

```text
From 3f2a1b0c9d8e7f6a5b4c3d2e1f0a9b8c7d6e5f4a Mon Sep 17 00:00:00 2001
From: Example Name <12345678+your-username@users.noreply.github.com>
Date: Fri, 25 Dec 2026 10:00:00 +0800
Subject: [PATCH] Add my first note
```

第一行是提交的名字和固定日期；**`From:` 那一行**（`From: 名字 <邮箱>`）里的地址就是作者邮箱。

### 在 GitHub 网页上看（官方 Troubleshooting 的办法）

打开那条提交的页面，在地址末尾加上 `.patch`，例如 `https://github.com/<owner>/<repo>/commit/<sha>.patch`。打开后 `From:` 字段里的地址，就是本地 Git 配置写进这条提交的作者邮箱。

### 对不上怎么办

- **改配置只对之后的新提交生效**，已经做错的那条不会因为改了配置就变。
- 那个邮箱其实是你的、只是没加到账号：按 1.2 加进账号并验证；官方说贡献图会自动重建。
- 那个邮箱不是你的、加不进去：把配置改对，再做一个**新的**真实提交并 push；别指望旧的那条算给你。改写已经推上去的旧提交（amend、rebase 等）属于改写历史，要强制推送；独立练习仓库、只你一个人用时可以这么做，但新手第一步不建议碰。

## 5. 私有仓库：去打开 Private contributions

公开仓库的贡献默认人人可见。**私有仓库的贡献默认不显示在贡献图和成就里**——要让别人看到，得自己去开开关（[Contributions on your profile](https://docs.github.com/en/account-and-profile/concepts/contributions-on-your-profile#public-and-private-repository-activity)、[Manage visibility settings](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/manage-visibility-settings-for-private-contributions-and-achievements#changing-the-visibility-of-your-private-contributions)）：

1. 登录 GitHub，右上角头像 → **Your profile**。
2. 在贡献日历**上方**，点 **Contribution settings**。
3. 点 **Private contributions**，打开。

打开之后官方口径：

- 没有这些私有仓库权限的人，**只看到你每天贡献的数量**，看不到具体是哪个仓库、哪条提交。
- 公开仓库的贡献本来就对所有人可见。

这一步只管「给不给别人看」，不改变一条提交算不算贡献——邮箱、独立仓库、默认分支／`gh-pages` 的条件一条都没少。用公开仓库做练习可以跳过这节；用私有仓库可别忘开。

## 6. 官方口径：可能要等最多 24 小时

- 官方的 Troubleshooting 原文：做出一条满足要求的提交后，**may need to wait for up to 24 hours** 才会看到贡献出现在贡献图上（[Commit was made less than 24 hours ago](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-made-less-than-24-hours-ago)）。是「最多可能等 24 小时」，不是「保证 24 小时内一定出现」。
- 官方 Reference 也说明：贡献只有符合条件才计入，而且有些情况下 GitHub 需要**重建**你的贡献图，贡献才会出现（[What counts as a contribution](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#what-counts-as-a-contribution)）。
- 所以 push 成功、作者邮箱也对，图上没马上变绿，**先别折腾历史**，等一等。反过来，也别把「push 上去了」当成「马上亮了」。
- 时间怎么算：官方说贡献时间按**协调世界时（UTC）**标记；贡献图看的是 Git 的 **author date**（第一次 `git commit` 时记下的时间），不是 committer date；commit 的时间戳用它自带的时区（[How GitHub uses the Git author date and commit date](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#how-github-uses-the-git-author-date-and-commit-date)）。这就是为什么同一天做的提交，图上可能落在你以为的另一格。
- 超过 24 小时还没出现：按第 7 节逐条对照硬条件；仍找不到原因，官方的下一步是联系 GitHub Support，能不能重建贡献数据取决于你账号可用的支持选项。

## 7. 常见「没亮」原因清单

逐条排，别靠猜。依据：官方 Troubleshooting missing contributions、Profile contributions reference、Email addresses reference。

| # | 原因 | 怎么查 | 怎么办 |
|---|---|---|---|
| 1 | **提交邮箱没关联到账号** | `git log -1 --format='%an <%ae>'`，或提交地址加 `.patch` 看 `From:`；和 Settings → Emails 对照 | 把自己的邮箱加到账号并验证，或改用你的 `noreply`；改配置后做新提交。`xxx@laptop.local` 这类通用地址加不进账号，不会关联 |
| 2 | **在 fork 里提交** | 仓库页面是否写着 forked from 某仓库 | fork 里的提交不算；到独立仓库做，或在 fork 上开 PR 把改动合进上游（父仓库） |
| 3 | **不在默认分支或 `gh-pages`** | `git branch --show-current`；对照仓库页面的默认分支名 | 开 PR 合进默认分支／`gh-pages`；或把那个分支改成默认分支（会改变所有协作者的基础分支，谨慎）。普通功能分支上的提交不算 |
| 4 | **私有仓库的开关没开** | 个人主页 → Contribution settings → Private contributions | 点开。别人只看到每天的数量，看不到细节；不开则默认不展示私有贡献 |
| 5 | **以为 star／clone 会算** | 对照官方 always／sometimes 清单（见 [什么算贡献？](what-counts.md)） | star、clone 不在清单里，不算。做清单里的事：符合条件的 commit，或在独立仓库里开 issue、提 PR 等 |
| 6 | **刚提交，还不到 24 小时** | 看提交的时间 | 官方口径最多等 24 小时；别反复改历史 |
| 7 | **改写过历史后计数残留／延迟** | 是否 squash、rebase 或 force-push 过 | 官方叫 stale count：图可能还保留已不在可见历史里的提交，是旧计数没清，不是漏算，其他排查步骤对这种情况不适用。官方说若仍不正确，GitHub Support 可能可以重建贡献数据（看账号支持选项）；重建后也要等最多 24 小时再核对受影响的日期 |

还有两个藏在「邮箱」底下的坑：

- **以前能用，改名后不关联了**：用旧式 `USERNAME@users.noreply.github.com` 做过提交、之后又改了用户名，那些提交不再关联账号；改用带数字 ID 的 `noreply`（见 1.3）。
- **把邮箱从账号里移除或移走**：用它的历史贡献会从图上消失；把那个地址原样加回账号可恢复归属，官方说刷新也可能要等最多 24 小时。

对照完还是没解决，回到第 0 节的四道门：**邮箱**、**仓库（非 fork）**、**分支（默认分支／`gh-pages`）**，再加**你和仓库的关系**（collaborator、组织成员、fork 过、开过 PR 或 issue，至少一条）。私库开关只管可见性，不管算不算。

## 官方出处

以下均为 GitHub 官方文档（docs.github.com，英文版），2026-12-25 查阅：

- [Profile contributions reference](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference)
  - [What counts as a contribution](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#what-counts-as-a-contribution)
  - [Contribution criteria for commits](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#contribution-criteria-for-commits)
  - [Who can see your contributions and achievements](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#who-can-see-your-contributions-and-achievements)
  - [How contribution event times are calculated](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#how-contribution-event-times-are-calculated)
  - [How GitHub uses the Git author date and commit date](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#how-github-uses-the-git-author-date-and-commit-date)
- [Contributions on your profile](https://docs.github.com/en/account-and-profile/concepts/contributions-on-your-profile)
- [Manage visibility settings for private contributions and achievements](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/manage-visibility-settings-for-private-contributions-and-achievements#changing-the-visibility-of-your-private-contributions)
- [Troubleshooting missing contributions](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions)
  - [Commit was made less than 24 hours ago](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-made-less-than-24-hours-ago)
  - [Contribution counts are stale after rewriting history](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#contribution-counts-are-stale-after-rewriting-history)
  - [Your local Git commit email isn't connected to your account](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#your-local-git-commit-email-isnt-connected-to-your-account)
  - [Commit was not made in the default or gh-pages branch](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-not-made-in-the-default-or-gh-pages-branch)
  - [Commit was made in a fork](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-made-in-a-fork)
- [Email addresses concept](https://docs.github.com/en/account-and-profile/concepts/email-addresses)
- [Email addresses reference](https://docs.github.com/en/account-and-profile/reference/email-addresses-reference)
  - [Your noreply email address](https://docs.github.com/en/account-and-profile/reference/email-addresses-reference#your-noreply-email-address)
- [Adding an email address to your GitHub account](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/adding-an-email-address-to-your-github-account)
- [Verifying your email address](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/verifying-your-email-address)
- [Setting your commit email address](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/setting-your-commit-email-address)
- [Blocking command line pushes that expose your personal email address](https://docs.github.com/en/account-and-profile/how-tos/email-preferences/blocking-command-line-pushes-that-expose-your-personal-email-address)
- [Quickstart for repositories](https://docs.github.com/en/repositories/creating-and-managing-repositories/quickstart-for-repositories)
- [Adding a local repository to GitHub using Git](https://docs.github.com/en/migrations/importing-source-code/using-the-command-line-to-import-source-code/adding-locally-hosted-code-to-github#adding-a-local-repository-to-github-using-git)
- [About GitHub Pages](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages)（project sites 与 `gh-pages` 的语境）
