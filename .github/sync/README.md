# 维护云熙子库同步

[运行记录](https://github.com/sjxbbdb/YunXi/actions/workflows/sync.yml) · [当前进度](../../SYNC.json) · [初始来源](../../SOURCES.json)

工作流在总库的 `main` 上运行。每小时的第 7、22、37、52 分钟安排检查，也可以在 Actions 页选择 **Run workflow**，分支选 `main`。GitHub 可能延迟调度，公开仓库连续 60 天没有活动时可能自动停用定时任务，届时在同一页面选择 **Enable workflow**。[调度说明](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#schedule)

## 哪些改动会进总库

`SOURCES.json` 记录最初导入的分支及历史，`SYNC.json` 按仓库和分支记录增量起点。启用时只登记已有分支的当前提交，不回放旧分叉。比如 Bot 的 `main` 与 `codex/computer-core` 均会提供后续变化，之前独立导入的记忆工作台保留在总库 Bot 目录中。独立开发的临时分支需先合入跟踪分支。

每个来源用上次登记的提交作共同基线，把上游最新内容和总库当前子目录交给 [Git 三方合并](https://git-scm.com/docs/git-merge-tree)。新增、修改、改名、删除和执行权限都参与合并。总库独有文件保留。后续增量以快照提交，完整来源历史留在原仓库。

脚本不检出或执行子库代码。子库自己的工作流只会进入其项目目录。总库使用内置短期令牌，仅在推送步骤向 Git 提供写入凭证，无需配置个人令牌。没有更新就不提交。有更新时，成功的目录内容与版本号在同一提交中推送，不强推。同步不代表各项目已构建或通过功能测试。

## 失败后怎样恢复

1. 打开失败运行的摘要，定位暂停的仓库、分支和文件。未成功的来源不会推进版本号。同轮其他成功的更新可以合入。
2. 网络故障或推送时总库已有新提交，下一轮会基于最新版本重新计算。来源删除、改名、转私有或历史改写时，先核对来源和版本，系统不会自动清空目录。
3. 如有内容冲突，从 `SYNC.json` 取得上次提交，固定本次上游提交，核对两者的完整差异。可在上游解决后重跑。若要在总库手工合并，在同一 PR 中提交对应目录的合并结果和该分支核对过的完整提交号。只改提交号会跳过尚未合入的变更。
4. 默认分支更名时，核实承接关系后在 `SYNC.json` 中更新分支名。若原导入分支也更名，同时更新 `SOURCES.json` 的分支映射，保留原始导入提交和变更说明。

本地使用 Python 3.11+ 和支持 `git merge-tree --write-tree --merge-base` 的新版 Git。在总库根目录执行 `python3 -B .github/sync/test_sync.py -v`，测试仅使用临时 Git 仓库。
