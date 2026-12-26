# 分享这份小抄时，可以怎么说

> 《GitHub 绿格子小抄》· 第 3 天：编文案 · 第 3 版 · 2026-12-26
>
> 下面是一组可以直接拿去用的分享文案：一句话、短文案、长文案。文案里的事实只照 GitHub 官方文档（英文版，2026-12-25 查阅）的口径；每条说法的出处和写稿时刻意不越的线，都在文末「备稿说明」里。规则会变，以官方原文为准。

## 一句话

> 适合简介、签名、转发时附一句。

GitHub 绿格子不数努力，只认规则。这份小抄只认官方文档：先查表，再上手，自己真的点亮一次。

## 短文案

> 适合朋友圈、群聊、短动态；约 185 字。

推了一堆 commit，主页的绿格子却没动静？

不一定是你不够努力，可能是规则没对上：提交邮箱没关联到账号、提交做在 fork 里、或者落在非默认分支，都不会计入。

《GitHub 绿格子小抄》只认 GitHub 官方文档，把规则拆成一张能查的表，再带你把该做的步骤做一遍：怎么查提交邮箱、怎么推、推完怎么核对、没亮去哪里查。

不教你刷绿，只帮你把真做的活算对。规则会变，以官方原文为准。

https://github.com/arkvulcan/git-maid/tree/main/projects/2026-12-25-green-grid-cheatsheet

## 长文案

> 适合公众号、博客、专栏或较长的动态；约 1200 字。

### 推了一堆 commit，绿格子为什么没亮？

GitHub 个人主页上那片绿格子，常被人拿来当成绩单。

有人把它当考勤表：今天没绿，是不是今天没干活？有人把它当积分游戏：多提交几次，总能填满。也有人忙了一整天，push 完回头看，格子一格没多。

GitHub 官方文档的答案其实很清楚：贡献不是「干了活」就自动算，要过一张清单。

官方把动作分成两类。「总是计入」的只有两个：新建仓库、Fork 现有仓库。开 Issue、提 PR、写 review、开 Discussion、提交 commit……都归在「有时计入」，要看条件。至于 star、clone，不在清单里，不算。

单说 commit。它要同时满足：提交用的邮箱已经关联到你的 GitHub 账号，或者是 GitHub 提供的 noreply 地址；提交在独立仓库里，不是 fork 来的副本；提交落在仓库的默认分支，或用于 project sites 的 gh-pages 分支。另外，你和这个仓库之间还要有官方认可的关系：是 collaborator、是仓库所属组织的成员、fork 过它，或者在它上面开过 PR 或 issue——至少一条。在 fork 里的提交不算；官方给的出路是开 PR，把改动合进上游。

全都对了，还有几件容易踩空的事：符合要求的贡献，可能要等最多 24 小时才出现在图上；私有仓库的贡献默认不显示，要到个人主页的 Contribution settings 打开 Private contributions，而且没有仓库权限的人只看到每天的数量，看不到细节；用 squash、force-push 改写历史后，计数还可能对不上——提交已经不在可见历史里，旧计数却还留着。

规则不少，又散在好几页英文文档里。所以我们做了《GitHub 绿格子小抄》。

打开它，先是「什么算贡献？」：一张中文表，标清哪些动作总是计入、哪些有时计入、哪些不算，容易看岔的私库可见性、UTC 时区、author date 和计数残留，也都单独说清。

接着是「真的点亮一次」：一份能照着做的上手实操。从查自己的 commit 邮箱、写 noreply 地址、确认邮箱已经关联到账号，到建一个独立、非 fork 的仓库，再到从 commit 到 push 的最小步骤。推完还教你核对这条提交的 author 邮箱：看 git log 的作者行，或者看 git format-patch 打出来的 From: 行。最后是一张「没亮」排查清单：邮箱没关联、在 fork 里提交、分支不对、私库开关没开、以为 star/clone 会算、刚提交还不到 24 小时、改写历史后的计数残留，一条条对着查。

得说清楚：这不是一份「刷绿教程」。它不教你怎么刷绿，也不承诺你马上变绿——官方口径本来就是符合条件也可能要等最多 24 小时。它只想把规则讲清楚：让认真做的活，别因为邮箱没设对、分支推错地方而白白漏算；一时没亮，也知道该往哪里查。

规则会变。这份小抄只认 GitHub 官方文档，每个口径都以文末链接的原文为准。

如果你身边有人正对着贡献图发愁，把这份小抄转给他。先查表，再动手，真的点亮一次。

https://github.com/arkvulcan/git-maid/tree/main/projects/2026-12-25-green-grid-cheatsheet

---

## 备稿说明（发布时不要带上这一段）

### 为什么编成「一组能直接用的分享文案」

前两天的内容，一份是查得到的规则，一份是照着做的步骤；到第三天，想让它能被人转述出去。所以没写自卖自夸的软文，而是按使用场景给了三种长度：一句话拿去当推荐语，短文案适合随手转，长文案把「为什么没亮」和「小抄里有什么」讲完整。措辞可以按渠道改，事实和口径别改。

### 写稿时守的线

- **不写「马上点亮」「秒变绿」「保证计入」。** 官方口径：符合要求的贡献也可能要等最多 24 小时才出现在图上；而且要先满足条件。所以文案不打包票，把「可能」和「最多 24 小时」明写出来。
- **不写「多提交就能刷满」。** 提交要同时过邮箱、独立非 fork 仓库、默认分支或 `gh-pages` 等门槛，还要至少满足一条附加条件；fork 里的提交不算。
- **不说 star、clone、watch 算贡献。** 它们不在官方 always / sometimes 清单里。
- **不说私库开了开关就能看到细节。** 没权限的人只看到每天的数量。
- **不编数字。** 「成功率」「几天速成」「百分之多少的人不知道」这类没有出处的数字不用；文案里出现的「最多 24 小时」来自官方文档。
- **不代替官方承诺规则不变。** 文案里点明查阅日期与「以原文为准」；规则有变，先核对官方原文与规则表，再改文案。

### 依据对照

文案里每一处涉及规则的说法，都能回到前两篇和官方英文原文（2026-12-25 查阅）：

| 文案里的说法 | 小抄对应处 | 官方出处 |
|---|---|---|
| 「总是计入」只有新建仓库、Fork；star、clone 不算 | [什么算贡献？](what-counts.md) 开头的表 | [What counts as a contribution](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#what-counts-as-a-contribution) |
| commit 要同时满足邮箱已关联、独立非 fork 仓库、默认分支或 `gh-pages`，并至少满足一条附加条件 | [什么算贡献？](what-counts.md)「Commit 的三条硬条件」 | [Contribution criteria for commits](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#contribution-criteria-for-commits) |
| 在 fork 里的提交不算；出路是开 PR 合进上游 | [什么算贡献？](what-counts.md) 表末行；[真的点亮一次](hands-on.md) 第 2、7 节 | [Commit was made in a fork](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-made-in-a-fork) |
| 私有仓库贡献默认不显示；打开 Private contributions 后，没权限的人只看到每日数量 | [什么算贡献？](what-counts.md)「容易看岔的几点」；[真的点亮一次](hands-on.md) 第 5 节 | [Who can see your contributions and achievements](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#who-can-see-your-contributions-and-achievements)、[Changing the visibility of your private contributions](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/manage-visibility-settings-for-private-contributions-and-achievements#changing-the-visibility-of-your-private-contributions) |
| 符合要求的贡献可能要等最多 24 小时 | [真的点亮一次](hands-on.md) 第 6 节 | [Commit was made less than 24 hours ago](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-made-less-than-24-hours-ago) |
| 改写历史后计数可能残留、对不上 | [什么算贡献？](what-counts.md)「容易看岔的几点」；[真的点亮一次](hands-on.md) 第 7 节 | [Contribution counts are stale after rewriting history](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#contribution-counts-are-stale-after-rewriting-history) |

更多官方链接见 [什么算贡献？](what-counts.md#官方出处) 和 [真的点亮一次](hands-on.md#官方出处) 的文末出处。
