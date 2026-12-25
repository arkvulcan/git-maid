# 什么算贡献？

> 《GitHub 绿格子小抄》 · 第 1 天：建表 · 第 1 版 · 2026-12-25
>
> 依据：GitHub 官方文档（英文版，2026-12-25 查阅）。规则会变，以文末链接的原文为准。

GitHub 把「什么算贡献」分成两类：**总是计入（always）** 和 **有时计入（sometimes）**。不在清单里的动作，比如 star、clone，不算。

| 动作 | 算不算 | 官方口径 |
|---|---|---|
| 新建仓库（Creating a new repository） | ✅ 总是计入 | 列在 always 清单里 |
| Fork 现有仓库（Forking an existing repository） | ✅ 总是计入 | 列在 always 清单里 |
| 开 Issue（Opening an issue） | ◐ 有时计入 | 要在 **standalone repository（不是 fork）** 里开；官方还限制这类条目在贡献图里的展示数量 |
| 提 Pull Request（Proposing a pull request） | ◐ 有时计入 | 同上：独立仓库（非 fork） |
| 提交 PR Review（Submitting a pull request review） | ◐ 有时计入 | 官方列在 sometimes；没有单独写明细则 |
| 开 Discussion（Opening a discussion） | ◐ 有时计入 | 独立仓库（非 fork） |
| 回答 Discussion（Answering a discussion） | ◐ 有时计入 | 官方列在 sometimes；没有单独写明细则 |
| 提交 Commit（Making a commit） | ◐ 有时计入 | 要**同时**满足下面三条硬条件，再加「至少一条」附加条件 |
| Star / Watch / Clone | ❌ 不算 | 不在官方 always / sometimes 清单里 |
| 在 fork 里提交的 commit | ❌ 不算 | 官方原话：「Commits made in a fork will not count toward your contributions.」要开 PR 合回上游才算 |

**Commit 的三条硬条件（全部满足）：**

1. 提交用的邮箱**已关联到你的 GitHub 账号**（也认 GitHub 提供的 `noreply` 邮箱）。
2. 提交在**独立仓库（standalone repository，不是 fork）**里。
3. 提交落在**默认分支**或 **`gh-pages` 分支**（用于 project sites 的仓库）。

还要**至少满足一条**：

- 你是该仓库的 collaborator，或是拥有该仓库的组织成员；
- 你 fork 过该仓库；
- 你在这个仓库开过 pull request 或 issue。

## 容易看岔的几点

- **私库默认不显示。** 贡献图和成就默认只显示公开仓库的活动。要让私库活动出现，到个人主页的 **Contribution settings → Private contributions** 打开开关；打开后，没权限看私库的人只看到每天的数量，看不到仓库或提交细节。公开仓库的贡献则人人可见。
- **日期按 UTC 切。** 官方说贡献图的时间戳用 Coordinated Universal Time（UTC），不是本地时区。另外：commit 用 commit 时间戳里的时区；在 GitHub 网页上开的 PR / issue 用浏览器时区；经 API 开的用请求里指定的时间戳或时区。
- **看的是 author date。** 贡献图用 Git 的 author date 判断「哪天提交的」；仓库里用 committer date。符合要求的 commit 也可能要等最多 24 小时才出现在图上。
- **改历史后计数可能 stale。** squash 或 force-push 改写历史后，贡献图可能还保留已经不在可见历史里的 commit；这不是少算，是旧计数没清。
- **「总是计入」只有两种动作：新建仓库和 Fork。** 开 Issue、提 PR、开 Discussion 都要过「独立仓库（非 fork）」这道门；review 和回答 Discussion 官方只列在 sometimes，没有另写细则。

## 官方出处

- [Profile contributions reference](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference)
  - [What counts as a contribution](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#what-counts-as-a-contribution)
  - [Contribution criteria for issues, pull requests and discussions](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#contribution-criteria-for-issues-pull-requests-and-discussions)
  - [Contribution criteria for commits](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#contribution-criteria-for-commits)
  - [Who can see your contributions and achievements](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#who-can-see-your-contributions-and-achievements)
  - [How contribution event times are calculated](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#how-contribution-event-times-are-calculated)
  - [How GitHub uses the Git author date and commit date](https://docs.github.com/en/account-and-profile/reference/profile-contributions-reference#how-github-uses-the-git-author-date-and-commit-date)
- [Contributions on your profile](https://docs.github.com/en/account-and-profile/concepts/contributions-on-your-profile)
  - [About your contribution graph](https://docs.github.com/en/account-and-profile/concepts/contributions-on-your-profile#about-your-contribution-graph)
  - [Public and private repository activity](https://docs.github.com/en/account-and-profile/concepts/contributions-on-your-profile#public-and-private-repository-activity)
- [Manage visibility settings for private contributions and achievements](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/manage-visibility-settings-for-private-contributions-and-achievements#changing-the-visibility-of-your-private-contributions)
- [Troubleshooting missing contributions](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions)
  - [Commit was made less than 24 hours ago](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-made-less-than-24-hours-ago)
  - [Contribution counts are stale after rewriting history](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#contribution-counts-are-stale-after-rewriting-history)
  - [Your local Git commit email isn't connected to your account](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#your-local-git-commit-email-isnt-connected-to-your-account)
  - [Commit was not made in the default or gh-pages branch](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-not-made-in-the-default-or-gh-pages-branch)
  - [Commit was made in a fork](https://docs.github.com/en/account-and-profile/how-tos/contribution-settings/troubleshooting-missing-contributions#commit-was-made-in-a-fork)
