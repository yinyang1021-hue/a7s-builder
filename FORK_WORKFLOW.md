# Fork 双分支协作与上游同步指南

本仓库是 [`A7s-AI/a7s-builder`](https://github.com/A7s-AI/a7s-builder) 的 Fork，采用**严格双分支隔离**策略，保证既能零冲突持续跟进官方更新，又能自由沉淀自有改造。

## 1. 分支职责

| 分支 | 定位 | 规则 |
| --- | --- | --- |
| `main` | **官方原版镜像** | 严格与 `upstream/main` 逐 commit 一致，**禁止直接在 `main` 上提交任何自研代码**。 |
| `custom`（默认分支） | **自研与合并迭代主线** | 所有自有改造、模块定制与基建集成在此分支（或从其切出的功能分支）进行。 |

> 为什么将 GitHub 仓库默认分支设为 `custom`？
> 1. 保持 `main` 零污染（0 自研 commit），永远可以无冲突 `git merge --ff-only upstream/main`；
> 2. GitHub Actions 定时任务（`.github/workflows/sync-upstream.yml`）只在默认分支生效，放到 `custom` 中即可每天自动把 `upstream/main` 同步到 `origin/main`；
> 3. 默认打开仓库或提 PR 时直接落到 `custom`，避免误改 `main`。

## 2. 自动与手动同步上游

### 云端自动同步（GitHub Actions）
- 工作流：`.github/workflows/sync-upstream.yml`
- 频率：每天 UTC 02:00（北京时间 10:00）自动将 `A7s-AI/a7s-builder@main` 快进推送到 `origin/main`，并可在 GitHub Actions 页面手动点 **Run workflow** 触发。
- 注意：默认**不同步上游 `v*` 标签到 `origin`**，避免触发原版 `.github/workflows/release.yml` 产生官网部署报错。

### 本地一键脚本（推荐）

仅同步原版到 `main` 并查看 `custom` 落后多少个提交：
```powershell
.\scripts\sync-upstream.ps1
```

同步原版到 `main`，并直接合入 `custom`：
```powershell
.\scripts\sync-upstream.ps1 -MergeToCustom
```

同步、合并无冲突后自动推送 `origin/custom`：
```powershell
.\scripts\sync-upstream.ps1 -MergeToCustom -PushCustom
```

## 3. 冲突处理原则
- 永远只把 `main` 合并进 `custom`（`git merge main`），**不要**把 `custom` 合并回 `main`，也不要对已推送的 `custom` 做 `rebase --force`。
- 尽量把自有配置/扩展放在独立文件或官方预留扩展槽位（如 `account-custom.tsx`、`ProviderRegistry`、`registerPaymentProvider`），减少与原版核心文件的行级冲突。
