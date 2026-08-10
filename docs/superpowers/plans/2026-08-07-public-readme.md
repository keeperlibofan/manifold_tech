# Public Repository README Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add, test, publish, and visually verify a bilingual public-repository README while preserving the repository's large-file boundary and removing all temporary GitHub write credentials afterward.

**Architecture:** Treat the root README as a concise landing page and documentation router, not as another operating manual. Add a standard-library contract test that protects required sections, tracked guide links, the no-personal-path rule, and the no-license claim; then publish the verified commit to `main` and audit the public remote through anonymous HTTPS.

**Tech Stack:** Markdown, Python `unittest`, Bash, Git, GitHub web settings, SSH deploy keys used only for the publication window.

---

## File Structure

- Create: `README.md` — public project overview, supported-topology index, repository boundary, verification instructions, safety constraints, and license status.
- Modify: `tests/test_repository_hygiene.py` — README contract test covering required text, repository-relative guide links, and prohibited personal-path/license claims.
- Existing source of truth: `docs/ODIN1_GUIDES.md`, `docs/ODIN1_DIRECT_HOST_GUIDE.md`, `docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md`, `docs/GO2_ODIN1_LOCALIZATION_GUIDE.md`, `docs/ODIN1_TRUE_COLOR_RVIZ_GUIDE.md`, and `docs/HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md`.
- Existing publication design: `docs/superpowers/specs/2026-08-07-readme-design.md`.

### Task 1: Lock the README contract with a failing repository test

**Files:**
- Modify: `tests/test_repository_hygiene.py`
- Test: `tests/test_repository_hygiene.py`

- [ ] **Step 1: Add the README contract test**

Append this method to `RepositoryHygieneTest` after `test_generated_and_large_artifacts_are_ignored`:

```python
    def test_public_readme_contract(self):
        readme = ROOT / "README.md"
        self.assertTrue(readme.is_file(), str(readme))
        text = readme.read_text(encoding="utf-8")

        required_text = {
            "Manifold Tech — Odin1 Mapping and Relocalization Workflows",
            "## 中文项目概览",
            "## 核心能力",
            "## 支持的运行拓扑",
            "## 快速开始与文档入口",
            "## 仓库结构",
            "## 外部依赖与未提交的大文件",
            "## 验证",
            "## 安全边界",
            "## License",
            "python3 -m unittest discover -s tests -v",
            "No open-source license has been selected yet.",
        }
        for item in required_text:
            self.assertIn(item, text)

        linked_guides = {
            "docs/ODIN1_GUIDES.md",
            "docs/ODIN1_DIRECT_HOST_GUIDE.md",
            "docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md",
            "docs/GO2_ODIN1_LOCALIZATION_GUIDE.md",
            "docs/ODIN1_TRUE_COLOR_RVIZ_GUIDE.md",
            "docs/HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md",
        }
        for relative_path in linked_guides:
            self.assertIn(f"]({relative_path})", text)
            self.assertTrue((ROOT / relative_path).is_file(), relative_path)

        prohibited_text = {
            "/home/libofan/",
            "Licensed under the MIT License",
            "Apache License 2.0",
        }
        for item in prohibited_text:
            self.assertNotIn(item, text)
```

- [ ] **Step 2: Run the targeted test and verify it fails for the missing README**

Run:

```bash
python3 -m unittest discover -s tests -p 'test_repository_hygiene.py' -v
```

Expected result: `test_public_readme_contract` fails with an assertion identifying the missing root `README.md`; the existing large-artifact test remains `ok`.

### Task 2: Implement the concise bilingual landing-page README

**Files:**
- Create: `README.md`
- Test: `tests/test_repository_hygiene.py`

- [ ] **Step 1: Create the approved README**

Create `README.md` with this exact initial content:

````markdown
# Manifold Tech — Odin1 Mapping and Relocalization Workflows

This repository contains verified scripts and operating guides for running an Odin1 LiDAR with ROS1 Noetic, publishing algorithm and true-color reference maps, selecting an initial pose in RViz, and performing relocalization on a local Ubuntu host, a Unitree G1, or a Unitree Go2. Large maps, ROS bags, videos, firmware bundles, vendor drivers, and other runtime artifacts are intentionally not included.

## 中文项目概览

本仓库整理并验证了 Odin1 激光雷达的部署、真实彩色地图显示和重定位工作流。它提供可审查的脚本、配置、测试和操作文档，但不是完整的厂商运行镜像，也不分发地图数据、固件包或 Odin 官方 Driver。

当前文档基于以下已验证组合：

- ROS1 Noetic；需要时通过 Docker 运行；
- Odin ROS Driver 0.13.1 基线；
- 已验证环境中的 Odin1 firmware 0.13.3；
- Unitree G1 和 Go2 的局域网部署方式。

## 核心能力

- Odin1 通过 USB 3.x 直连 Ubuntu 主机，并在 Docker 中运行 ROS1 Noetic；
- Odin1 安装在 Unitree G1 上，由操作电脑通过 SSH、ROS1 和远程 RViz 使用；
- 将 Odin1 地图、位姿捕获和模式 2 重定位工作流部署到 Go2 Jetson；
- 生成和显示包含 `x/y/z/rgb` 字段的真实彩色点云，RViz 使用 `RGB8`；
- 捕获 `/initialpose`，更新重定位配置，并检查 `relocalization success!` 与 `map -> odom`；
- 提供部署、启动、状态检查和停止脚本；
- 通过仓库卫生测试防止地图、bag、固件等大文件进入 Git 历史。

## 支持的运行拓扑

| 拓扑 | Odin1 USB 所在主机 | ROS / Driver 所在主机 | 操作界面 | 入口文档 |
|---|---|---|---|---|
| 本机直连 | Ubuntu 操作电脑 | 本机 Docker | 本机 RViz | [本机 USB 直连手册](docs/ODIN1_DIRECT_HOST_GUIDE.md) |
| Unitree G1 | G1 PC2 | G1 PC2 | 操作电脑远程 RViz | [经 G1 间接连接手册](docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md) |
| Unitree Go2 | Go2 Jetson | Go2 Jetson | 操作电脑远程 RViz | [Go2 定位手册](docs/GO2_ODIN1_LOCALIZATION_GUIDE.md) |

同一个物理 Odin1 不能同时由两个 Driver 访问。开始操作前必须确认 USB 实际连接在哪台主机上，并停止另一套运行环境中的 Driver。

## 快速开始与文档入口

第一次使用时先阅读 [Odin1 操作文档入口](docs/ODIN1_GUIDES.md)，根据 USB 所在位置选择正确拓扑。

- [Odin1 本机 USB 直连操作手册](docs/ODIN1_DIRECT_HOST_GUIDE.md)
- [Odin1 经 Unitree G1 间接连接的重定位操作手册](docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md)
- [Go2 + Odin1 画箭头定位手册](docs/GO2_ODIN1_LOCALIZATION_GUIDE.md)
- [Odin1 真实彩色地图 RViz 操作手册](docs/ODIN1_TRUE_COLOR_RVIZ_GUIDE.md)
- [`ht3rdfloor` 彩色地图制品审计](docs/HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md)

详细命令和故障排查由这些文档维护，README 不重复整套流程，以免不同拓扑的命令混用。

## 仓库结构

```text
config/                         Odin1 udev 等宿主机配置
docker/odin1-noetic/            ROS1 Noetic 容器定义
docs/                           操作手册、设计和实施计划
odin_ws_0.13.1/scripts/         部署与运行辅助脚本
tests/                          标准库 unittest 测试
```

这里只列出新克隆能够获得的公共组件。被 `.gitignore` 排除的本地运行目录不属于源码仓库内容。

## 外部依赖与未提交的大文件

以下内容被有意排除，不会提交到普通 Git 或 Git LFS：

- Odin 算法地图和点云：`.bin`、`.ply`、`.pcd`；
- ROS bag 和正在写入的 bag；
- 建图工程、视频、导出地图、日志、诊断数据和生成工作空间；
- 固件包、Debian 包、压缩包和构建产物；
- 独立维护的 `odin_ros_driver` Git 仓库。

请通过有权使用的来源取得厂商 Driver、固件和地图数据，并根据所选拓扑手册放到相应位置。缺少这些外部资源时，仓库中的部分集成测试和运行脚本不会具备完整运行条件。

## 验证

仓库测试只依赖 Python 标准库 `unittest`：

```bash
python3 -m unittest discover -s tests -v
bash -n odin_ws_0.13.1/scripts/*.sh
python3 -m py_compile odin_ws_0.13.1/scripts/apply_initialpose.py
```

发布前还应检查 Git 历史，确认没有大地图、bag、视频或固件对象被提交。

## 安全边界

- Go2 工作流只负责地图、位姿和 Odin1 重定位，不向 Go2 发送自主运动指令；
- 同一台 Odin1 不能同时被两个 Driver 进程占用；
- 固件升级前必须停止所有 Odin Driver；
- 文档中的机器人 IP 是已验证局域网示例，需要按实际网络调整；
- 地图上传成功不代表重定位成功，必须同时检查成功日志和 `map -> odom`。

## License

No open-source license has been selected yet.

仓库当前公开可读，但尚未授予 MIT、Apache-2.0、GPL 或其他开源许可证所包含的使用、修改和再分发权利。在正式选择许可证前，请联系仓库所有者确认可接受的使用方式。
````

- [ ] **Step 2: Run the targeted README contract test**

Run:

```bash
python3 -m unittest discover -s tests -p 'test_repository_hygiene.py' -v
```

Expected result: both repository hygiene tests pass.

- [ ] **Step 3: Run the complete test and syntax suite**

Run:

```bash
python3 -m unittest discover -s tests -v
bash -n odin_ws_0.13.1/scripts/*.sh
python3 -m py_compile odin_ws_0.13.1/scripts/apply_initialpose.py
```

Expected result: all unit tests report `OK`; both syntax commands exit with status 0.

- [ ] **Step 4: Commit the README contract and implementation**

Run:

```bash
git add README.md tests/test_repository_hygiene.py
git diff --cached --check
git commit -m "docs: add public repository README"
```

Expected result: one commit containing only `README.md` and the README contract test.

### Task 3: Verify repository boundaries before publication

**Files:**
- Verify: `README.md`
- Verify: `.gitignore`
- Verify: Git object history

- [ ] **Step 1: Verify all README links point to tracked files**

Run:

```bash
python3 - <<'PY'
import re
import subprocess
from pathlib import Path

root = Path.cwd()
text = (root / "README.md").read_text(encoding="utf-8")
links = sorted(set(re.findall(r"\]\(([^)]+\.md)\)", text)))
for link in links:
    path = root / link
    if not path.is_file():
        raise SystemExit(f"missing README link: {link}")
    subprocess.run(
        ["git", "ls-files", "--error-unmatch", link],
        check=True,
        stdout=subprocess.DEVNULL,
    )
print(f"tracked_markdown_links={len(links)}")
PY
```

Expected result: `tracked_markdown_links=6`.

- [ ] **Step 2: Verify tracked files and all Git history contain no object over 10 MiB**

Run:

```bash
printf 'tracked_over_10MiB=%s\n' "$(git ls-files -z | xargs -0 -r stat -c '%s' 2>/dev/null | awk '$1 > 10485760 {n++} END {print n+0}')"
printf 'history_over_10MiB=%s\n' "$(git rev-list --objects --all | git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)' | awk '$1=="blob" && $2>10485760 {n++} END {print n+0}')"
git rev-list --objects --all \
  | git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)' \
  | awk '$1=="blob" {print $2 "\t" substr($0,index($0,$3))}' \
  | sort -nr \
  | head -5
```

Expected result: both counts are `0`; the largest objects are small source or documentation files.

- [ ] **Step 3: Verify the worktree and commit contents**

Run:

```bash
git status --short --branch
git show --check --stat --oneline HEAD
```

Expected result: the worktree is clean and the latest commit contains only the README and its contract test.

### Task 4: Publish the README commit to GitHub

**Files:**
- Update local refs: `main`, `feat/go2-odin1-localization`
- Temporary local credential: `/tmp/manifold_tech_readme_publish`
- Temporary GitHub repository setting: deploy key named `Temporary README publish key — remove after push`

- [ ] **Step 1: Fast-forward local `main` to the reviewed documentation commit**

Run:

```bash
git merge-base --is-ancestor main HEAD
git branch -f main HEAD
git branch -vv
```

Expected result: `main` and `feat/go2-odin1-localization` point to the same README commit; `feat/ht3rdfloor-colored-rviz` remains unchanged.

- [ ] **Step 2: Generate a repository-scoped temporary SSH key**

Run:

```bash
ssh-keygen -q -t ed25519 -N '' \
  -C 'temporary-manifold-tech-readme-publish' \
  -f /tmp/manifold_tech_readme_publish
ssh-keygen -lf /tmp/manifold_tech_readme_publish.pub
```

Expected result: a new ED25519 key pair and a displayed SHA-256 fingerprint.

- [ ] **Step 3: Add the public key as a temporary GitHub deploy key**

In the logged-in GitHub session, open:

```text
https://github.com/keeperlibofan/manifold_tech/settings/keys/new
```

Set:

```text
Title: Temporary README publish key — remove after push
Key: contents of /tmp/manifold_tech_readme_publish.pub
Allow write access: checked
```

Submit `Add key` and verify the deploy-key list shows the exact title, matching fingerprint, and `Read/write`.

- [ ] **Step 4: Push the active branch and `main` through SSH over port 443**

Run:

```bash
git remote set-url origin ssh://git@ssh.github.com:443/keeperlibofan/manifold_tech.git
GIT_SSH_COMMAND='ssh -i /tmp/manifold_tech_readme_publish -o IdentitiesOnly=yes -o StrictHostKeyChecking=yes' \
  git push origin feat/go2-odin1-localization main
git remote set-url origin https://github.com/keeperlibofan/manifold_tech.git
```

Expected result: both remote branches advance to the reviewed README commit and `origin` is restored to the standard HTTPS URL.

### Task 5: Audit the public remote and remove temporary credentials

**Files:**
- Verify public remote: `https://github.com/keeperlibofan/manifold_tech`
- Delete local temporary key: `/tmp/manifold_tech_readme_publish` and `.pub`
- Delete GitHub deploy keys: the original `Temporary publish key — remove after push` and the new `Temporary README publish key — remove after push`

- [ ] **Step 1: Clone and audit the public remote anonymously**

Run:

```bash
audit_dir=$(mktemp -d /tmp/manifold_tech_readme_audit.XXXXXX)
trap 'rm -rf "$audit_dir"' EXIT
git clone --mirror --quiet https://github.com/keeperlibofan/manifold_tech.git "$audit_dir/repo.git"
printf 'public_https_status=%s\n' "$(curl -L -s -o /dev/null -w '%{http_code}' https://github.com/keeperlibofan/manifold_tech)"
printf 'remote_head=%s\n' "$(git ls-remote --symref https://github.com/keeperlibofan/manifold_tech.git HEAD | awk '/^ref:/ {print $2}')"
printf 'remote_main=%s\n' "$(git --git-dir="$audit_dir/repo.git" rev-parse refs/heads/main)"
printf 'local_main=%s\n' "$(git rev-parse main)"
printf 'remote_main_files=%s\n' "$(git --git-dir="$audit_dir/repo.git" ls-tree -r --name-only refs/heads/main | wc -l)"
printf 'remote_history_over_10MiB=%s\n' "$(git --git-dir="$audit_dir/repo.git" rev-list --objects --all | git --git-dir="$audit_dir/repo.git" cat-file --batch-check='%(objecttype) %(objectsize) %(rest)' | awk '$1=="blob" && $2>10485760 {n++} END {print n+0}')"
```

Expected result:

- `public_https_status=200`;
- `remote_head=refs/heads/main`;
- `remote_main` equals `local_main`;
- the remote main tree includes the new README and test;
- `remote_history_over_10MiB=0`.

- [ ] **Step 2: Verify the rendered README on the GitHub repository homepage**

Open:

```text
https://github.com/keeperlibofan/manifold_tech
```

Verify that the page is marked `Public`, the selected branch is `main`, and the rendered README shows:

```text
Manifold Tech — Odin1 Mapping and Relocalization Workflows
中文项目概览
支持的运行拓扑
外部依赖与未提交的大文件
License
```

- [ ] **Step 3: Delete the local temporary private and public key files**

Run:

```bash
rm -f /tmp/manifold_tech_readme_publish /tmp/manifold_tech_readme_publish.pub
test ! -e /tmp/manifold_tech_readme_publish
test ! -e /tmp/manifold_tech_readme_publish.pub
```

Expected result: both `test` commands exit with status 0.

- [ ] **Step 4: Delete both temporary GitHub deploy keys after action-time confirmation**

Open:

```text
https://github.com/keeperlibofan/manifold_tech/settings/keys
```

Immediately before deletion, request the required action-time confirmation. After confirmation, delete:

```text
Temporary publish key — remove after push
Temporary README publish key — remove after push
```

Expected result: the page shows `There are no deploy keys for this repository`.

- [ ] **Step 5: Run the final completion verification**

Run:

```bash
python3 -m unittest discover -s tests -v
bash -n odin_ws_0.13.1/scripts/*.sh
python3 -m py_compile odin_ws_0.13.1/scripts/apply_initialpose.py
git status --short --branch
git remote -v
git ls-remote --symref https://github.com/keeperlibofan/manifold_tech.git HEAD
```

Expected result: tests and syntax checks exit 0, the worktree is clean and tracks the published branch, `origin` uses HTTPS, and public remote HEAD resolves to `refs/heads/main`.
