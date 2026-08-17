# TaskScheduler 设计文档

> Agent 任务中台 — 统一的任务注册、调度和执行服务

---

## 产品定位

**TaskScheduler** 是一个 macOS 原生应用，通过 MCP (Model Context Protocol) 接口为所有 coding agent 提供统一的任务注册、调度和执行能力。

### 核心价值

1. **统一入口** — 多个 agent 不再各自维护任务脚本，统一注册到 TaskScheduler
2. **本地执行** — 不依赖云服务，数据本地存储，安全可控
3. **即插即用** — agent 通过 MCP 调用，无需复杂配置

---

## 功能清单

| 功能 | 说明 |
|------|------|
| 任务创建 | 支持脚本（Shell/Python/Node）和 HTTP 请求两种类型 |
| 任务管理 | 查看、编辑、启用/禁用、删除任务 |
| 手动触发 | 一键执行指定任务 |
| 定时触发 | 支持 cron 表达式（标准 5 段式） |
| 执行历史 | 完整记录每次执行的时间、状态、输出、日志 |
| MCP 接口 | 供 agent 注册任务、触发执行、查询结果 |
| 快捷执行 | 一行命令创建并立即执行任务 |
| 错误重试 | 可配置失败重试次数和间隔 |
| 系统通知 | 任务失败时发送 macOS 通知 |
| 数据保留 | 可配置执行历史保留天数 |

---

## 技术架构

```
┌─────────────────────────────────────────────────────────────┐
│                     macOS App                                │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────┐  │
│  │  SwiftUI    │  │  Task       │  │  MCP Server         │  │
│  │  管理界面   │  │  调度引擎   │  │  (stdio 通信)       │  │
│  └─────────────┘  └─────────────┘  └─────────────────────┘  │
│         │                │                    ▲              │
│         │                │                    │              │
│         ▼                ▼                    │              │
│  ┌─────────────────────────────────────────────────────┐    │
│  │              SQLite 本地数据库                       │    │
│  │  - 任务定义    - 执行记录    - 日志                  │    │
│  └─────────────────────────────────────────────────────┘    │
└─────────────────────────────────────────────────────────────┘
                         │
                         ▼
              ┌─────────────────────┐
              │  本地执行环境        │
              │  (Shell/Python/curl)│
              └─────────────────────┘
```

### 技术选型

| 组件 | 技术 |
|------|------|
| 前端 | SwiftUI |
| 后端 | Swift |
| 数据库 | SQLite |
| 接口协议 | MCP (Model Context Protocol) |
| 执行方式 | 本地进程（Shell/Python/Node）+ HTTP 请求 |

---

## 数据模型

### 任务（Task）

```swift
struct Task {
    id: UUID
    name: String              // 任务名称
    description: String?      // 描述

    // 任务类型
    type: TaskType            // .script | .http

    // 任务内容
    command: String?          // 脚本内容（Shell/Python）
    scriptInterpreter: String? // 解释器: "bash", "python3", "node"

    url: String?              // HTTP 请求 URL
    method: String?           // GET/POST/PUT/DELETE
    headers: [String: String]?
    body: String?

    // 触发配置
    trigger: Trigger          // .manual | .cron
    cronExpression: String?   // "0 9 * * *" 之类

    // 状态
    enabled: Bool             // 是否启用
    timeoutSeconds: Int       // 超时时间（秒）
    retryCount: Int           // 失败重试次数
    retryInterval: Int        // 重试间隔（秒）

    createdAt: Date
    updatedAt: Date
}
```

### 执行记录（Execution）

```swift
struct Execution {
    id: UUID
    taskId: UUID

    status: Status            // .pending | .running | .success | .failed | .timeout

    triggerSource: String     // "manual" | "cron" | "mcp"

    startedAt: Date?
    finishedAt: Date?
    durationSeconds: Double   // 执行耗时（秒）

    exitCode: Int?            // 脚本退出码
    output: String?           // stdout
    errorOutput: String?      // stderr
    httpStatusCode: Int?      // HTTP 响应码
    httpResponseBody: String? // HTTP 响应体
}
```

---

## MCP 接口

### 任务管理

```
// 注册新任务
mcp_task_create({
    name: "抓取数据",
    type: "script",
    command: "curl -s https://api.example.com/data",
    trigger: "manual"
})
→ { taskId: "xxx", status: "created" }

// 获取任务列表
mcp_task_list()
→ { tasks: [...] }

// 获取单个任务详情
mcp_task_get({ taskId: "xxx" })
→ { task: {...}, executions: [...] }

// 更新任务
mcp_task_update({ taskId: "xxx", enabled: false })
→ { status: "updated" }

// 删除任务
mcp_task_delete({ taskId: "xxx" })
→ { status: "deleted" }
```

### 任务执行

```
// 手动触发执行
mcp_task_run({ taskId: "xxx" })
→ { executionId: "yyy", status: "pending" }

// 获取执行状态
mcp_execution_get({ executionId: "yyy" })
→ { execution: {...} }

// 获取最近执行历史
mcp_execution_list({ taskId: "xxx", limit: 10 })
→ { executions: [...] }
```

### 快捷方式

```
// 一行命令创建一个并立刻执行的任务
mcp_quick_run({
    name: "测试API",
    command: "curl -s https://httpbin.org/get"
})
→ { executionId: "zzz", output: "...", status: "success" }
```

---

## 定时调度

### cron 表达式

- 标准 5 段式：`分 时 日 月 周`
- 示例：
  - `0 9 * * *` = 每天 9:00
  - `*/15 * * * *` = 每 15 分钟
  - `0 9 * * 1-5` = 工作日 9:00
  - `0 */2 * * *` = 每 2 小时

### 后台保活

| 场景 | 方案 |
|------|------|
| App 打开 | 内置 Timer 每分钟检查 cron |
| App 最小化 | 继续运行，使用 Background Task |
| App 退出/关机 | 使用 `launchd` plist 定时检查并启动 App |
| macOS 唤醒 | 检测错过的定时任务并补执行 |

---

## 执行引擎

### 执行流程

```
触发（手动/定时/MCP）
    │
    ▼
任务入队（避免并发冲突）
    │
    ▼
准备执行环境
    │
    ├─── 脚本任务 ──→ 创建进程（bash/python/node）
    │                    │
    │                    ▼
    │               捕获 stdout/stderr
    │                    │
    │                    ▼
    │               获取退出码
    │
    └─── HTTP 任务 ──→ 发送请求（curl/httpie）
                         │
                         ▼
                    捕获响应码和 body
                         │
                         ▼
记录结果到数据库
    │
    ▼
状态更新（pending → running → success/failed）
```

### 并发控制

- 同一任务同时只能有一个执行实例
- 新触发会等上一个完成，或拒绝（可配置）
- 不同任务可以并行执行

### 超时控制

- 默认超时 5 分钟
- 可在任务中配置自定义超时时间
- 超时强制终止进程

---

## 错误处理

### 错误分类

| 错误类型 | 处理方式 |
|----------|----------|
| 脚本语法错误 | 标记 failed，记录 stderr |
| 执行超时 | 强制 kill 进程，标记 timeout |
| HTTP 请求失败 | 记录错误码和原因，标记 failed |
| 系统资源不足 | 排队等待，延迟执行 |
| 数据库错误 | 记录日志，提示用户检查 |

### 重试机制

- 默认不自动重试
- 可在任务中配置：失败重试次数（0-3）、重试间隔（1min/5min/15min）
- 重试记录单独标记

---

## 数据存储

### SQLite 表结构

```sql
-- 任务定义
CREATE TABLE tasks (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT,
    type TEXT NOT NULL,           -- 'script' | 'http'
    command TEXT,
    script_interpreter TEXT,
    url TEXT,
    method TEXT,
    headers TEXT,                 -- JSON
    body TEXT,
    trigger_type TEXT NOT NULL,   -- 'manual' | 'cron'
    cron_expression TEXT,
    enabled INTEGER DEFAULT 1,
    timeout_seconds INTEGER DEFAULT 300,
    retry_count INTEGER DEFAULT 0,
    retry_interval INTEGER DEFAULT 60,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

-- 执行记录
CREATE TABLE executions (
    id TEXT PRIMARY KEY,
    task_id TEXT NOT NULL,
    status TEXT NOT NULL,         -- 'pending' | 'running' | 'success' | 'failed' | 'timeout'
    trigger_source TEXT,
    started_at TEXT,
    finished_at TEXT,
    duration_seconds REAL,
    exit_code INTEGER,
    output TEXT,
    error_output TEXT,
    http_status_code INTEGER,
    http_response_body TEXT,
    FOREIGN KEY (task_id) REFERENCES tasks(id)
);

-- 索引
CREATE INDEX idx_executions_task_id ON executions(task_id);
CREATE INDEX idx_executions_status ON executions(status);
CREATE INDEX idx_tasks_enabled ON tasks(enabled);
```

### 数据保留

- 默认保留 30 天执行历史
- 可在设置中调整保留天数
- 支持手动清理

---

## 安全考虑

1. **本地执行** — 脚本在当前用户权限下执行，不使用 root/sudo
2. **超时保护** — 所有脚本执行都有超时限制
3. **敏感信息** — 建议使用环境变量或 Keychain 存储密钥
4. **MCP 通信** — 只允许本地 stdio 通信，无外部网络暴露

---

## 用户场景

### 场景 1：定时数据抓取

```
Agent A: "需要每天定时抓取某 API 数据"
  → 调用 MCP task_create() 注册任务
  → 设置 cron 表达式 "0 9 * * *"
  → Agent 继续做其他事

结果：每天 9:00 App 自动执行任务，结果存入数据库
```

### 场景 2：临时脚本执行

```
Agent B: "跑一个数据处理脚本"
  → 调用 MCP quick_run() 一键执行
  → 获取执行结果和输出

结果：脚本立即执行，结果实时返回
```

### 场景 3：手动管理

```
你: "看看最近任务执行情况"
  → 打开 App 查看任务列表和执行历史
  → 手动触发某个任务
  → 调整定时规则

结果：完整的可视化管理
```

---

## Agent 接入配置

```json
{
  "mcpServers": {
    "task-scheduler": {
      "command": "/path/to/TaskScheduler.app/Contents/MacOS/task-scheduler",
      "args": ["mcp"]
    }
  }
}
```

---

## 后续规划

- [ ] MCP 令牌认证
- [ ] 敏感信息 Keychain 存储
- [ ] 执行日志远程同步（可选）
- [ ] Web 管理界面（远程访问）
