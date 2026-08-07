# Public Repository README Design

**Date:** 2026-08-07

**Status:** Approved for implementation planning

**Repository:** `keeperlibofan/manifold_tech`

## Objective

Add a concise root `README.md` that makes the public repository understandable without duplicating the existing operating manuals. The README will act as a landing page and documentation router for the verified Odin1 mapping, true-color RViz, and relocalization workflows used with a local Ubuntu host, a Unitree G1, and a Unitree Go2.

The README must also make the repository boundary explicit: source code, scripts, tests, configuration, and documentation are tracked; large runtime data and externally distributed dependencies are intentionally excluded.

## Audience and Language

The primary audience is a developer or robot operator visiting the GitHub repository for the first time.

The document will use:

- a short English overview immediately below the title, so international visitors can identify the project;
- Chinese for the main operational overview, because the existing guides and verified deployment environment are Chinese-first;
- English technical names where they are canonical, including ROS topics, commands, file formats, and hardware product names.

The README will not contain two complete translations of every section. Full duplication would make the landing page long and increase maintenance drift.

## Chosen Approach

Use a **project landing page plus documentation index**.

This approach is preferred over:

1. merging the complete operating manuals into the README, which would duplicate the existing guides and mix three different deployment topologies;
2. publishing only a one-paragraph description and a link list, which would not explain prerequisites, repository boundaries, tests, or safety constraints.

The root README will remain concise and route topology-specific work to the detailed documents under `docs/`.

## Content Structure

The README will contain the following sections in order.

### 1. Title and English Overview

Use the title:

```text
Manifold Tech — Odin1 Mapping and Relocalization Workflows
```

The English overview will state that the repository contains verified scripts and guides for:

- running Odin1 through ROS1 Noetic;
- publishing algorithm and true-color reference maps;
- selecting an initial pose in RViz;
- running relocalization on a local Ubuntu host, a Unitree G1, or a Unitree Go2.

It will state that large maps, bags, videos, firmware bundles, and other runtime artifacts are intentionally not included.

### 2. 中文项目概览

Explain that the repository consolidates tested deployment and operating workflows rather than distributing a complete vendor runtime image or map dataset.

The overview will identify the verified baseline without reproducing device-specific serial numbers or personal filesystem paths:

- ROS1 Noetic in Docker where applicable;
- Odin ROS Driver 0.13.1 baseline;
- Odin1 firmware 0.13.3 in the verified environment;
- Unitree G1 and Go2 networked deployment workflows.

### 3. 核心能力

Summarize the tracked capabilities:

- local USB deployment with Docker;
- remote Odin1 operation through a G1 host;
- deployment and headless localization on a Go2 Jetson;
- true-color `x/y/z/rgb` map generation and RViz display using `RGB8`;
- `/initialpose` capture and mode-2 relocalization;
- deployment, startup, status, and shutdown scripts;
- repository hygiene tests that protect against committing large generated artifacts.

### 4. 支持的运行拓扑

Use a compact table with one row per topology:

| Topology | Odin1 USB host | ROS/driver host | Operator interface | Guide |
|---|---|---|---|---|
| Local direct host | Ubuntu workstation | Docker on the workstation | Local RViz | `docs/ODIN1_DIRECT_HOST_GUIDE.md` |
| Unitree G1 | G1 PC2 | G1 PC2 | Remote RViz from workstation | `docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md` |
| Unitree Go2 | Go2 Jetson | Go2 Jetson | Remote RViz from workstation | `docs/GO2_ODIN1_LOCALIZATION_GUIDE.md` |

The section will warn that one physical Odin1 must not be opened by multiple drivers at the same time.

### 5. 快速开始与文档入口

The README will route users to the existing source-of-truth guides instead of copying full command sequences:

- `docs/ODIN1_GUIDES.md` for choosing the correct topology;
- `docs/ODIN1_DIRECT_HOST_GUIDE.md` for local USB deployment;
- `docs/ODIN1_RELOCALIZATION_VIA_G1_GUIDE.md` for G1-hosted operation;
- `docs/GO2_ODIN1_LOCALIZATION_GUIDE.md` for Go2 deployment;
- `docs/ODIN1_TRUE_COLOR_RVIZ_GUIDE.md` for true-color map requirements;
- `docs/HT3RDFLOOR_COLORED_MAP_ARTIFACTS.md` for the verified `ht3rdfloor` artifact audit.

All links will be repository-relative and checked against tracked files.

### 6. 仓库结构

Describe only tracked, public components:

```text
config/                         Host configuration such as the Odin1 udev rule
docker/odin1-noetic/            ROS1 Noetic container definition
docs/                           Operating guides, designs, and plans
odin_ws_0.13.1/scripts/         Deployment and runtime helper scripts
tests/                          Standard-library repository and workflow tests
```

Do not present ignored local directories as though a fresh clone contains them.

### 7. 外部依赖与未提交的大文件

Explicitly state that the following are intentionally excluded by `.gitignore`:

- algorithm maps and point clouds such as `.bin`, `.ply`, `.pcd`;
- ROS bags and active bag recordings;
- videos, raw projects, exported maps, logs, diagnostics, and generated workspaces;
- firmware bundles, Debian packages, archives, and build products;
- the independent `odin_ros_driver` Git repository.

The README will explain that users must obtain vendor software, firmware, and map data through an authorized source and place them according to the selected guide.

It will not recommend Git LFS for these assets. They are runtime or third-party data outside the intended source repository, not missing source files that need alternate Git storage.

### 8. 验证

Provide commands that work with the current repository:

```bash
python3 -m unittest discover -s tests -v
bash -n odin_ws_0.13.1/scripts/*.sh
python3 -m py_compile odin_ws_0.13.1/scripts/apply_initialpose.py
```

The README will not claim that `pytest` is required. The current suite uses Python's standard `unittest` module.

### 9. 安全边界

State the operational constraints that a new user must see before following a guide:

- the Go2 workflow does not send autonomous motion commands;
- one physical Odin1 cannot be accessed by two driver processes simultaneously;
- all drivers must be stopped before firmware upgrade work;
- example robot IP addresses belong to the verified local robot network and must be adjusted for another environment;
- successful relocalization requires the documented success log and the expected `map -> odom` transform, not merely successful map upload.

### 10. License Status

State clearly that no open-source license has been selected yet. The repository is publicly readable, but the README must not claim MIT, Apache-2.0, GPL, or any other permission grant.

No license file will be created as part of the README task.

## Presentation Rules

- Keep the README focused enough to scan from the GitHub repository homepage.
- Use repository-relative links and paths.
- Do not add CI, license, coverage, release, or build badges that have no backing configuration.
- Do not add screenshots whose source files are outside the repository.
- Do not include personal absolute paths, device serial numbers, private keys, passwords, tokens, or email addresses.
- Do not duplicate full operating procedures already maintained under `docs/`.
- Do not imply that ignored maps, firmware, or the vendor driver are contained in a fresh clone.

## Error and Edge-Case Handling

The README will prevent common onboarding errors through explicit wording:

- If a required asset is absent, users are directed to the external-dependencies section and the topology-specific guide.
- If users are unsure which guide applies, they are directed first to `docs/ODIN1_GUIDES.md`.
- If topology examples contain fixed IP addresses, the README labels them as verified examples rather than universal defaults.
- If a user expects a formal open-source grant, the license section makes the current no-license state unambiguous.

## Verification and Acceptance Criteria

Implementation is complete only when all of the following are verified with fresh evidence:

1. `README.md` exists at the repository root and follows the approved section order.
2. The English overview is short and the main content is Chinese-first.
3. Every linked repository file exists and is tracked.
4. The README contains no personal absolute path, secret, unsupported badge, or claim that ignored assets are included.
5. `python3 -m unittest discover -s tests -v` passes.
6. Shell syntax and Python compilation checks pass.
7. The local and Git history contain no blob larger than 10 MiB.
8. `main` is advanced to the README commit and pushed to GitHub.
9. Anonymous HTTPS access shows the rendered README on the public repository homepage.
10. The temporary GitHub deploy key used for the initial publication is deleted after all repository writes are complete.

## Publication Sequence

1. Add and locally verify `README.md`.
2. Commit the README implementation separately from this design commit.
3. Fast-forward local `main` to the completed documentation commit.
4. Use an explicitly authorized GitHub write path to push `main` and the active feature branch.
5. Audit the public remote repository through anonymous HTTPS.
6. Delete any temporary write credential from GitHub and verify that it is gone.
