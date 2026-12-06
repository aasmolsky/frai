# Frai

**Frai** is a Ruby framework for building LLM-powered tasks, pipelines, and agents.

Ruby is an expressive language built for developer happiness — but it rarely appears in AI tooling, where Python dominates. Frai brings Rails-style conventions to LLM workflows: clear structure, sensible defaults, and a simple contract that scales from a single prompt to a multi-agent system.

---

## Table of contents

- [Requirements](#requirements)
- [Installation](#installation)
- [Quick start](#quick-start)
- [Cloning an existing project](#cloning-an-existing-project)
- [How it works](#how-it-works)
- [Project structure](#project-structure)
- [Environments](#environments)
- [Two modes of operation](#two-modes-of-operation)
- [Tasks](#tasks)
- [Directives](#directives)
- [Scripts](#scripts)
- [Pipelines](#pipelines)
- [Applications](#applications)
- [Agents](#agents)
- [Shared directives](#shared-directives)
- [External MCP servers](#external-mcp-servers)
- [Configuration](#configuration)
- [Environment variables](#environment-variables)
- [Client integrations](#client-integrations)
- [Project validation](#project-validation)
- [Project discovery](#project-discovery)
- [Logging](#logging)
- [Testing with RSpec](#testing-with-rspec)
- [CLI reference](#cli-reference)
- [Using frai inside Rails](#using-frai-inside-rails)
- [Removing a task](#removing-a-task)
- [Destroying a project](#destroying-a-project)
- [Troubleshooting](#troubleshooting)
- [Learn more](#learn-more)

---

## Requirements

| Requirement | Version | Notes |
|---|---|---|
| **Ruby** | >= 3.3.0 | Required |
| **ruby_llm** | ~> 1.0 | Bundled with the gem |
| **dry-schema** | ~> 1.13 | Bundled with the gem |
| **rspec** | ~> 3.13 | Bundled — no separate install needed |
| **Claude CLI** | latest | Optional — `frai setup --claude` |
| **Codex CLI** | latest | Optional — `frai setup --codex` |
| **Cursor** | latest | Optional — `frai setup --cursor` |
| **LLM API key** | — | Only for API mode (optional) |

All Ruby dependencies install automatically with `gem install frai`.

**Supported LLM providers** (via ruby_llm):
Anthropic (`claude-*`), OpenAI (`gpt-*`, `o1`, `o3`), Google (`gemini-*`), Mistral (`mistral-*`).

---

## Installation

```bash
gem install frai
```

Or inside an existing Ruby app's Gemfile:

```ruby
gem "frai"
```

`frai new` creates a `Gemfile` with `gem "frai", "~> <version>"`, so the project runs on its own frai version. Run `bundle install` after creating it. To develop against a local checkout of frai, set `FRAI_GEM_PATH` before `frai new`:

```bash
FRAI_GEM_PATH=~/projects/frai frai new my_project   # gem "frai", path: "..."
```

---

## Quick start

```bash
frai new my_project           # create project
cd my_project
cp .env.example .env          # fill in your API keys (or leave empty for CLI mode)
frai gt analyze_item          # generate your first task
frai check                    # validate project structure
frai exec AnalyzeItem::Task "query(hello world)"
```

New projects start in **dry run** (`FRAI_ENV=development`): scripts run, prompts render, no API key needed. For production, set `FRAI_ENV=production` — leave `LLM_MODEL` empty for CLI mode (prompt only) or set it for API mode.

---

## Cloning an existing project

After `git clone`, run setup **before** your first task — client integrations are not stored in git.

```bash
git clone git@github.com:org/my_llm_project.git my_project
cd my_project
cp .env.example .env          # required — .env is git-ignored
frai setup --claude           # CLI mode: MCPs + slash commands (pick your client)
# frai setup --codex
# frai setup --cursor
# frai setup --claude --cursor   # combine if you use more than one
frai check
frai exec AnalyzeItem::Task "query(hello world)"
```

**Do not skip `frai setup` after clone.** The repo has `mcp/*.rb` definitions, but Claude slash commands (`.claude/commands/`), Codex MCP registration, and `.cursor/mcp.json` are created locally by setup — they are not committed. Without setup, CLI/HITL mode will not see MCPs or task commands.

| Step | In git? | After clone |
|---|---|---|
| `mcp/*.rb`, tasks, agents | yes | ready |
| `.env` | no | `cp .env.example .env` and fill in |
| `.claude/commands/`, client MCP config | no | `frai setup --claude` / `--codex` / `--cursor` |

**API mode only** (automation, `LLM_MODEL` set): `frai setup` is optional — Frai connects MCPs at runtime. You still need `cp .env.example .env`.

Re-run `frai setup` when tasks, MCP servers, or `.env` change.

---

## How it works

Three building blocks:

| Block | What it does | Who controls the flow |
|---|---|---|
| **Task** | One LLM call. Renders a prompt → calls LLM → returns result. | Developer (fixed) |
| **Pipeline** | Sequential chain. Output of step N → input of step N+1. | Developer (fixed) |
| **Agent** | LLM decides which tools to call. Loops until done. | LLM (dynamic) |

The flow for a single task:

```
Task.call(params)
  → validate params
  → run scripts (JSON in/out subprocesses)
  → render directive (ERB template with params + script results)
  → send to LLM (or return prompt — see Environments)
  → validate and return output
```

LLM and MCP are skipped when:
- `FRAI_ENV` is `development` or `test` (dry run)
- the task runs inside `Agent.call` as a PromptTool/ScriptTool (agent orchestrator calls the LLM)
- `FRAI_ENV=production` and `LLM_MODEL` is empty (CLI mode — prompt returned for the client)

---

## Project structure

After `frai new my_project` + `frai gt analyze_item`:

```
my_project/
  config/
    frai.rb                 # entry point: loads .env, configures model, autoloads classes
  tasks/
    base_task.rb            # MyProject::BaseTask < Frai::Task (do not edit)
    analyze_item/
      task.rb               # schema: params, directives, scripts, output
      directives/
        task.md.erb         # ERB prompt template (entry point)
      scripts/              # optional external scripts
  pipelines/
    base_pipeline.rb
  agents/
    base_agent.rb
  applications/             # stable public entrypoints (create manually)
  mcp/                      # MCP server definitions
  directives/               # optional shared directives
  spec/
    spec_helper.rb
    conventions_spec.rb
  .env                      # local secrets (git-ignored)
  .env.example              # template (commit this)
  .gitignore
  .rspec
```

**Naming conventions:**

| Command | Creates class | Invoke as |
|---|---|---|
| `frai gt analyze_item` | `AnalyzeItem::Task` | `AnalyzeItem::Task.call(...)` |
| `frai gp process` | `ProcessPipeline` | `ProcessPipeline.call(...)` |
| `frai ga data_analysis` | `DataAnalysisAgent` | `DataAnalysisAgent.call(...)` |

---

## Environments

`FRAI_ENV` is the **project environment** — set in `.env`, never changes at runtime.

| `FRAI_ENV` | Task / Pipeline | Agent |
|---|---|---|
| `development` | dry run: prompt + scripts, no MCP, no LLM | dry run: stub response, no LLM |
| `test` | same as development (RSpec only — forced by `spec_helper`) | same |
| `production` | CLI or API mode (see below) | full LLM orchestration (requires `LLM_MODEL`) |

**Agent tools:** when a task runs inside `Agent.call` (via PromptTool/ScriptTool), the task skips its own LLM call — the agent orchestrator calls the LLM instead. This is not a separate `FRAI_ENV`; it is an internal execution context.

**CLI vs API** applies to standalone tasks and pipelines. Agents in `production` always need `LLM_MODEL` and `LLM_API_KEY` set — there is no CLI-only path for agents.

New projects default to `development`. Override per-run:

```bash
FRAI_ENV=production frai exec AnalyzeItem::Task "query(test)"
FRAI_ENV=production frai exec ProcessPipeline "input"
FRAI_ENV=production frai exec DataAnalysisAgent "Analyze the input."
```

---

## Two modes of operation

Both modes require `FRAI_ENV=production` and apply to **tasks and pipelines**. In `development` / `test` (dry run), tasks return the rendered prompt and agents return a stub — no LLM calls.

### CLI mode (human-in-the-loop, no API key)

```bash
# .env
FRAI_ENV=production
LLM_MODEL=              # empty
```

Frai renders the prompt and returns it. MCPs must be available in your client — run `frai setup` for the client you use (see [Client integrations](#client-integrations)). The human runs the task in that client, which calls MCP tools.

### API mode (automated)

```bash
# .env
FRAI_ENV=production
LLM_MODEL=claude-opus-4-6
LLM_API_KEY=sk-ant-...
```

Frai calls the LLM API and attaches MCPs directly via ruby_llm-mcp. No `frai setup` needed. **Required for agents** — they always run through the API in production.

---

## Tasks

A task is one LLM call — validates input, runs scripts, renders prompt, calls LLM.

### Creating a task

```bash
frai gt analyze_item
```

### Schema DSL

```ruby
module AnalyzeItem
  class Task < MyProject::BaseTask
    schema do
      mcp :database                                 # MCP dependency
      const :max_items, 10                         # constant for templates
      param :query, type: String, required: true    # input param

      use :guidelines                               # sub-directive
      run :fetch_context do                         # script
        input   type: String
        returns :context, type: String
      end

      output :text                                 # required: what .call returns
    end
  end
end
```

| Command | Where | Description |
|---|---|---|
| `output :text` / `Hash` / `Schema` | top-level | **Required.** Return type of `.call` |
| `llm false` | top-level | Skip LLM — return rendered prompt |
| `mcp :name` | top-level | MCP server dependency |
| `const :name, val` | top-level | Constant for templates |
| `param :name, type: T` | top-level | Input parameter |
| `use :name` | `schema do` | Sub-directive file |
| `run :name do` | `schema do` | Script declaration |
| `directive :name do` | top-level | **Optional.** Custom entry directive; default is `:task` → `task.md.erb` |

Default entry point is `directives/task.md.erb`. Declare `use` and `run` directly in `schema do`.
Use `directive :name do` only when the entry file has a different name — e.g. `directive :analyze` → `analyze.md.erb`.
Wrapping `use` / `run` in `directive :task do` is equivalent for the default entry.

### Params

```ruby
param :name,    type: String,  required: true
param :lang,    type: String,  default: "en"
param :data,    type: Hash do                  # Hash requires dry-schema block
  required(:id).filled(:string)
end
param :tags,    type: Array,   default: []
```

### Calling a task

Three ways to run a task — terminal CLI, interactive console, or Ruby code.

**Example schema** (used in the snippets below):

```ruby
param :query, type: String,  required: true
param :limit, type: Integer, required: false, default: 10
param :data,  type: Hash,    required: true do
  required(:id).filled(:string)
end
```

#### Terminal (`frai exec`)

`frai exec` parses `INPUT` as a string. Use `name(value)` for named params. Values inside `(...)` are strings unless the value looks like JSON/YAML `{...}` or `[...]` — then it is parsed into a Hash or Array.

| Param type | Example command | Notes |
|---|---|---|
| String | `frai exec AnalyzeItem::Task "query(hello world)"` | Spaces inside `(...)` are fine |
| String (several) | `frai exec AnalyzeItem::Task "query(test) lang(en)"` | Multiple `name(value)` pairs |
| Integer, Float | `frai exec MyTask::Task "limit(10)"` | Converted to the declared type. Values that do not match stay strings and fail validation |
| Boolean | `frai exec MyTask::Task "enabled(true)"` | Accepts `true` and `false` |
| Hash | `frai exec MyTask::Task 'data({"id":"abc"})'` | Prefer JSON; single-quote the shell arg |
| Hash (YAML) | `frai exec MyTask::Task 'data({id: abc})'` | YAML flow style also works |
| Array | `frai exec MyTask::Task 'tags(["urgent","review"])'` | JSON array |

```bash
# string
frai exec AnalyzeItem::Task "query(hello world)"

# hash (quote for the shell so JSON stays intact)
frai exec MyTask::Task 'data({"id":"item-1","score":42})'

# production override
FRAI_ENV=production frai exec AnalyzeItem::Task "query(test)"
```

Pipelines and agents accept a plain string when they take a single message:

```bash
frai exec ProcessPipeline "raw input text"
frai exec DataAnalysisAgent "Analyze the input."
```

#### Console (`frai console`)

Load the project, then call with native Ruby types — no string parsing:

```bash
frai console
```

```ruby
AnalyzeItem::Task.call(query: "hello world")
MyTask::Task.call(
  query: "summarize",
  limit: 10,
  data:  { id: "item-1", score: 42 }
)
```

Use the console when nested structures are awkward to quote in the shell.

#### Ruby code (scripts, Rails, tests)

Same as the console — pass a Hash with real types:

```ruby
AnalyzeItem::Task.call(query: "hello world")
MyProject::Application.call(items: data, language: "en")
```

### Output

Every task must declare one:

| Declaration | Returns |
|---|---|
| `output :text` | `String` |
| `output Hash` | `Hash` (`llm false`: from scripts; `llm true`: parsed from LLM JSON) |
| `output YourSchema` | `Hash` (validated via RubyLLM structured output) |
| `output Schema, retries: 2` | Retry on validation failure |

#### Validation

```ruby
output OutputSchema, retries: 2 do |output, input|
  raise Frai::ValidationError, "wrong count" if output[:count] != input[:items].size
end
```

Or delegate: `output OutputSchema, validate: :validate_output!`

### Skipping the LLM

`llm false` + `output Hash` = data-transformation task (scripts run, no LLM). `Task.call` returns script output directly — no `to_json` in the directive template.

```ruby
schema do
  llm false
  param :data, type: Hash
  run :process do
    input type: Hash
    returns :result, type: Hash
  end
  output Hash
end
```

Directive — run the script only:

```erb
% run(:process, params: :data, return: :result)
```

With one `returns :key`, `Task.call` returns that script value. With several scripts, it returns the full `script_results` hash. If no scripts run, the framework falls back to parsing JSON from the rendered template (legacy).

### Script results after LLM call

```ruby
def call(input)
  llm_result = super
  data = script_results[:prepared]  # keyed by return: in directive
  { data: data, analysis: llm_result }
end
```

### Task.run — output + metadata together

`Task.call` returns only the primary output. `Task.run` returns a `TaskResult` with all three:

```ruby
result = PrepareReport::Task.run(language: "en", data: ..., llm_data: ...)

result.output          # => "The dataset shows clear patterns..."  (same as .call)
result.script_results  # => { prepared_data: { item_id: "...", score: 42 } }
result.prompt_results  # => { prompt: "You are a data analyst...", prepared_data: :prepared_data }
```

Use `Task.run` in pipelines or services when you need script outputs alongside the LLM result — without splitting the task or overriding `call`:

```ruby
prep = PrepareReport::Task.run(language: input[:language], data: ..., llm_data: analyzed)
BuildReport::Task.call(data: prep.script_results[:prepared_data], llm_data: prep.output)
```

---

## Directives

Directives are Markdown + ERB templates. `task.md.erb` is the entry point.

### Helpers

```erb
<%# Variables: params, constants, script results %>
<%= query %>
<%= max_items %>
<%= context %>

<%# Run a script %>
% run(:fetch_context, params: :query, return: :context)
<%= context %>

<%# Use a sub-directive (inline) %>
<%= use(:guidelines) %>

<%# Use a sub-directive (capture) %>
% use(:security_check, params: :context, return: :issues)
<%= issues %>

<%# Conditional logic %>
% if context.include?("critical")
  ALERT!
% end
```

**Strict contract:** `use(:x)` and `run(:x)` must be declared in `schema do` — otherwise `Frai::UndeclaredDirective` / `Frai::UndeclaredScript`.

### Script markers vs regular words

Use `:<script_key>` literally in the template to mark where script data belongs.
Regular words (no colon) are never confused with script references.

```erb
% run(:fetch_context, params: :query, return: :context)
% run(:extract_patterns, params: :payload, return: :patterns)

Here is the :context to review.         ← script marker: agent knows data lives here
Known problem :patterns in this dataset. ← script marker

Review the input against the patterns.    ← plain words, not markers
```

When this task is wrapped in a `PromptTool`, `prompt_results` returns:

```ruby
{
  prompt:   "Here is the :context to review.\nKnown problem :patterns...\n...",
  context:  :context,   # key == value → signals a script ran
  patterns: :patterns
}
```

A paired `ScriptTool` returns the actual data:

```ruby
{ diff: "--- a/file.rb\n...", patterns: { n_plus_one: true } }
```

### Descriptions for `frai list`

```erb
<desc>Analyzes input data</desc>

You are a data analyst...
```

---

## Scripts

Task scripts implement **`call(input)`** and return a Hash. Frai passes `input` and reads the result — no JSON boilerplate in your files.

| Extension | How it runs |
|---|---|
| `.rb` | in-process Ruby (`call(input)` or expression with `input`) |
| `.py` | `python3` via Frai shim |
| `.js` | `node` via Frai shim |
| `.php` | `php` via Frai shim |
| `.ts` | `tsx` / `bun` / `npx tsx` via Frai shim |
| `.sh` | `bash` subprocess (legacy JSON stdin/stdout in the script) |

```ruby
# tasks/analyze_item/scripts/fetch_data.rb
def call(input)
  { diff: "diff for #{input}" }
end
```

```python
# tasks/analyze_item/scripts/fetch_data.py
def call(input):
    return {"diff": f"diff for {input}"}
```

```javascript
// tasks/analyze_item/scripts/fetch_data.js
function call(input) {
  return { diff: `diff for ${input}` };
}

module.exports = { call };
```

```php
# tasks/analyze_item/scripts/fetch_data.php
<?php

function call($input) {
    return ['diff' => "diff for {$input}"];
}
```

```typescript
// tasks/analyze_item/scripts/fetch_data.ts
export function call(input: string) {
  return { diff: `diff for ${input}` };
}
```

Legacy scripts that read JSON from `$stdin` and write JSON to stdout still work.

Scripts are never autoloaded. Results are memoized per task execution.

---

## Pipelines

Sequential chain of tasks. Each step follows the same environment rules as a standalone task — in dry run you get prompts; in production CLI mode each step returns a prompt string.

```bash
frai gp process
```

```ruby
class ProcessPipeline < MyProject::BasePipeline
  def call(input)
    context = FetchContext::Task.call(input)
    AnalyzeItem::Task.call(context)
  end
end
```

---

## Applications

Stable public entrypoint — external callers (Rails, scripts, other apps) call `MyProject::Application.call(...)`, not raw tasks or agents. The class lives in the project namespace, like the base classes.

```ruby
# applications/application.rb
module MyProject
  class Application < Frai::Application
    def call(items:, language: "english")
      # Agent with returns :report on final ScriptTool → Hash
      ReportAgent.call("Analyze the input.", payload: { items: items, language: language })
    end
  end
end
```

Use a pipeline instead when the flow is fixed and you do not need an LLM orchestrator (see [Pipelines](#pipelines)).

---

## Agents

LLM-driven orchestrator — decides which tools to call based on intermediate results.

### Agent vs Pipeline

| | Pipeline | Agent |
|---|---|---|
| Flow | Fixed steps in Ruby | LLM chooses tools and order |
| Typical output | Last `Task.call` value | See [Agent output](#agent-output) |
| Best for | Known production flows | Branching, exploration, `frai exec` |

```bash
frai ga data_analysis
```

### Minimal agent

```ruby
class DataAnalysisAgent < MyProject::BaseAgent
  inputs :payload

  instructions                    # agents/<name>/directives/instructions.md.erb

  tools do
    [Frai::PromptTool.for(FetchItems::Task, description: "Fetches raw data")]
  end
end

DataAnalysisAgent.call("Analyze the input.", payload: data)
# => String (LLM message) — no ScriptTool with returns
```

**Inline prompt** — no directive files on disk:

```ruby
class QuickAgent < MyProject::BaseAgent
  instructions "You are a data analyst. Use tools to complete the task."

  tools { [Frai::PromptTool.for(FetchItems::Task)] }
end
```

**Composite prompt** — multiple directive files composed via `use` (same DSL as tasks):

```ruby
class ReportAgent < MyProject::BaseAgent
  instructions do
    use :instructions do
      use :guidelines
      use :tool_descriptions
    end
  end

  tools { [...] }
end
```

```erb
# agents/report/directives/instructions.md.erb
<%= use("guidelines") %>

<%= use("tool_descriptions") %>
```

### Agent output

Every agent run produces:

1. **Tool results** — structured objects from `ScriptTool` (`script_results`)
2. **LLM message** — final orchestrator text (`ask(...).content`)

`Agent.call` returns:

| Situation | `Agent.call` returns |
|---|---|
| Dry run (`FRAI_ENV=development` / `test`) | `"[dry run] AgentName: message"` — tools are **not** executed |
| No `returns` on any `ScriptTool` | LLM final message (`String` or schema `Hash`) |
| One `ScriptTool` with `returns :key` ran successfully | `script_results[key]` (e.g. `Hash`) — **not** the LLM message |
| `returns` declared but that tool never ran | `Frai::Error` |

Use `Agent.run` when you need both channels:

```ruby
out = ReportAgent.run("Analyze.", payload: data)
out.output   # same as Agent.call
out.result   # script return value, or nil
out.message  # LLM final message always
```

**Do not** ask the LLM to echo JSON that a script already built — declare `returns` on the final `ScriptTool` instead.

### `returns` on ScriptTool

For agents that must return structured data to Ruby (`MyProject::Application.call`, Rails):

```ruby
class BuildReportTool < Frai::ScriptTool
  task BuildReport::Task
  returns :report    # must match return: :report / returns :report in the task schema

  description "Assembles the final report."

  def execute(data:, narrative:)
    call_task(data: data, llm_data: narrative)
  end
end
```

When `call_task` runs, frai captures `script_results[:report]`; `Agent.call` returns that object.

Rules (enforced by `frai check` and on every `Agent.call` / `frai exec`):

- **One** `ScriptTool` with `returns` per agent
- `returns :key` must match the task directive (`returns :key` or `return: :key`)
- Intermediate tools (`PromptTool`, other `ScriptTool`) — no `returns`

### Run flow

```
Agent.call(message, **inputs)
  → ensure_structure_checked!   # same agent rules as frai check
  → LLM orchestrator loop
      PromptTool  → prompt for LLM to read / follow
      ScriptTool  → script_results (llm false tasks)
  → if returns tool ran → return script_results[key]
     else              → return LLM message
```

Tasks inside `Agent.call` as tools skip their own LLM call — the orchestrator handles LLM steps.

### Key concepts

- `inputs :name` — keyword args available inside `tools do` (e.g. `payload`)
- `instructions` — loads `agents/<name>/directives/instructions.md.erb` (file must exist; no other files allowed)
- `instructions "..."` — inline system prompt; any file in `agents/<name>/directives/` is an error
- `instructions do use :entry … end` — composite tree for `frai check`; ERB composes via `<%= use("sub") %>`
- `Frai::TaskTool` — shared base for `PromptTool` / `ScriptTool`; deep-symbolizes LLM tool args
- `Frai::PromptTool` — rendered prompt + symbolic script refs (`prompt_results`)
- `Frai::ScriptTool` — actual script data (`script_results`); optional `returns :key` for agent output
- Agents cannot be nested

### Environments

In `development` / `test`, dry run: no LLM, no tools — structure check still runs.

In `production`, set `LLM_MODEL` and `LLM_API_KEY` — agents do not support CLI-only mode.

### PromptTool and ScriptTool

Both inherit from `Frai::TaskTool`, which normalizes LLM tool arguments before your `execute` method runs.

| Tool | `execute` returns | Use when |
|---|---|---|
| `PromptTool` | `prompt_results` — `{ prompt: "…", script_key: :key }` | Agent should read a prompt and use the LLM |
| `ScriptTool` | `script_results` — `{ key: { data } }` | Deterministic scripts (`llm false`); add `returns` on the **final** tool |

**Argument normalization:** LLM providers pass JSON with string keys at every nesting level. `TaskTool` deep-symbolizes Hash and Array values in `#call` (LLM → `execute`) and in `#call_task` (tool → Task). Task param schemas (dry-schema) expect symbol keys — you do not need manual `deep_symbolize` in each tool.

**Constructor state:** pass payload to `super` — it is stored as `#state` (deep-symbolized):

```ruby
def initialize(payload)
  super(payload)
end

def execute(llm_data:)
  call_task(language: state[:language], llm_data: llm_data)
end
```

**Custom per-param transforms:** override `#normalize_param` (value is already deep-symbolized):

```ruby
def normalize_param(name, value)
  value = super
  return value[:report_input] if name == :data && value.is_a?(Hash) && value.key?(:report_input)
  value
end
```

Outside tools, use `Frai.deep_symbolize(value)` when normalizing JSON-like data.

Pair `PromptTool` and `ScriptTool` on the **same task** when the agent needs both:

```ruby
# PromptTool — agent reads the prompt
class GetReportPromptTool < Frai::PromptTool
  task PrepareReport::Task
  description "Returns report writing instructions. Call before writing the report."

  param :llm_data, type: "object", desc: "Structured analysis from previous step"

  def initialize(payload) = super(payload)

  def execute(llm_data:)
    call_task(language: state[:language], data: state[:data], llm_data: llm_data)
    # => { prompt: "Write a report about :prepared_data...", prepared_data: :prepared_data }
  end
end

# ScriptTool — agent gets actual data (add returns :report on the *final* assembly tool, not here)
class GetReportDataTool < Frai::ScriptTool
  task PrepareReport::Task
  description "Returns prepared analysis data."

  param :llm_data, type: "object", desc: "Structured analysis from previous step"

  def initialize(payload) = super(payload)

  def execute(llm_data:)
    call_task(language: state[:language], data: state[:data], llm_data: llm_data)
    # => { prepared_data: { item_id: "...", score: 42, ... } }
  end
end
```

`:prepared_data` in `prompt_results` signals that `script_results[:prepared_data]` holds the matching data.

### Custom PromptTool with constructor injection

```ruby
class BatchPromptTool < Frai::PromptTool
  task AnalyzeBatch::Task
  description "Generates batch analysis prompt"

  def initialize(payload)
    super(payload)
  end

  def execute
    call_task(item_id: state[:item_id], items: state[:items])
  end
end
```

---

## Shared directives

Create a top-level `directives/` folder for prompts shared across tasks:

```bash
mkdir directives
echo "Be concise." > directives/style_guide.md.erb
```

Declare in schema and use in templates:

```ruby
schema do
  use :style_guide
  output :text
end
```

`frai check` validates every file in `directives/` is used by at least one task.

---

## External MCP servers

### Define

```ruby
# mcp/database.rb
Frai::MCP.define :database do
  desc    "PostgreSQL access"
  command "npx"
  args    ["-y", "@modelcontextprotocol/server-postgres", ENV["DATABASE_URL"]]
  env     DATABASE_URL: ENV["DATABASE_URL"]
end

# mcp/remote_service.rb — HTTP with OAuth
Frai::MCP.define :remote_service do
  url     ENV["REMOTE_MCP_URL"]
  url_env "REMOTE_MCP_URL"   # Cursor: ${env:REMOTE_MCP_URL}
  oauth   true
end

# mcp/api_gateway.rb — HTTP with bearer token
Frai::MCP.define :api_gateway do
  url        ENV["GATEWAY_MCP_URL"]
  bearer_env "GATEWAY_TOKEN" # Codex/Cursor auth
end
```

### Declare in task

```ruby
schema do
  mcp :database
  # ...
end
```

### Connect MCP servers

**API mode** (automated — Rails, scripts, CI): no setup needed. Frai reads `mcp/*.rb` and connects via ruby_llm-mcp at runtime.

**CLI mode** (human-in-the-loop, no API key): register MCP servers with your client:

```bash
frai setup --claude   # Claude CLI
frai setup --codex    # Codex CLI
frai setup --cursor   # Cursor (.cursor/mcp.json)
```

Combine targets if you use more than one client: `frai setup --claude --cursor`.

**Claude Code skill** (for a project inside a Rails app, see [Using frai inside Rails](#using-frai-inside-rails)):

```bash
frai setup --skill ../.claude/skills/ai-tasks
```

Restart the client after setup (Claude/Codex) or reload MCP servers in Cursor settings.

**HTTP auth DSL:**

| Declaration | Used by |
|---|---|
| `oauth true` | API: ruby_llm-mcp browser flow. Codex: `codex mcp login`. Cursor: UI prompt. |
| `bearer_env "VAR"` | Codex: `--bearer-token-env-var`. Cursor: `Authorization: Bearer ${env:VAR}`. |
| `url_env "VAR"` | Cursor only: `${env:VAR}` instead of a resolved URL in `.cursor/mcp.json`. |

**OAuth tokens are not shared between modes.** Each client keeps its own cache:

| Mode | Token storage |
|---|---|
| API | `.frai_oauth_cache.json` (delete to re-authenticate) |
| Codex CLI | Codex config / `codex mcp login` |
| Cursor | Cursor MCP settings |
| Claude CLI | Claude MCP OAuth flow |

Re-run `frai setup` after adding/removing tasks or MCP servers, or when `.env` changes.

---

## Configuration

`config/frai.rb` is generated automatically — loads `.env`, autoloads classes, and configures frai.

| Option | Default | Description |
|---|---|---|
| `config.model` | `nil` | LLM model. `nil` + `FRAI_ENV=production` = CLI mode for tasks. Required for agents in production. |
| `config.api_key` | `nil` | Provider API key. Required when `config.model` is set. |
| `config.env` | from `FRAI_ENV` | Project environment (`:development`, `:test`, `:production`). Generated `.env` defaults to `development`. |
| `config.project_root` | `Dir.pwd` | Project root path. |
| `config.default_retries` | `0` | Default LLM retries on validation failure. |

---

## Environment variables

```bash
# .env (git-ignored)
FRAI_ENV=development    # development | test | production
LLM_MODEL=              # empty in production = CLI mode for tasks; required for agents
LLM_API_KEY=            # required when LLM_MODEL is set
```

| Variable | Values | Effect |
|---|---|---|
| `FRAI_ENV` | `development` (default in `.env`), `test`, `production` | Controls dry run vs real execution |
| `LLM_MODEL` | model name or empty | Empty + `production` → CLI mode (tasks only). Set → API mode |
| `LLM_API_KEY` | provider key | Used when `LLM_MODEL` is set |

---

## Client integrations

Frai supports **three optional human-in-the-loop clients** (Claude CLI, Codex CLI, Cursor). All share one `mcp/*.rb` config — setup is a thin adapter per client. **API mode** is a fourth path: no setup, Frai connects MCPs at runtime via ruby_llm-mcp.

Setup tracks managed resources in `.frai/setup_state.json` (git-ignored) to remove orphan slash commands and Cursor MCP entries when tasks or servers are deleted.

| Client | Setup | What it configures |
|---|---|---|
| **Claude CLI** | `frai setup --claude` | `claude mcp add` + slash commands in `.claude/commands/` |
| **Codex CLI** | `frai setup --codex` | `codex mcp add` |
| **Cursor** | `frai setup --cursor` | `.cursor/mcp.json` (secrets as `${env:VAR}`) |
| **Claude Code skill** | `frai setup --skill DIR` | `DIR/SKILL.md` (one skill for all tasks) and `bin/frai` wrapper in the project |

`frai setup` without a flag prints an error with the list above.

### Claude CLI — slash commands

Slash commands for tasks are created by `--claude` setup (not by `frai gt`). Class names are taken from the loaded task class (e.g. `PrepareLLMReport::Task`), not guessed from the folder name — re-run setup to update commands after renames.

```bash
frai setup --claude
# creates or updates .claude/commands/analyze_item.md for each task
```

Inside Claude CLI:

```
/analyze_item query(some text)
/analyze_item query(hello world) language(english)
```

### Codex CLI

Registers the same MCP servers via `codex mcp add`. For HTTP servers with `oauth true`, run `codex mcp login <name>` if Codex prompts for authentication.

### Cursor

Writes or merges `.cursor/mcp.json`. Environment variables are referenced as `${env:VAR}` — values stay in `.env`, not in the config file. Safe to commit when only env refs are used.

---

## Project validation

```bash
frai check
```

Validates:
1. Every task declares `output`
2. All `use :x` and `run :x` resolve to real files
3. All `mcp :x` have corresponding `mcp/x.rb`
4. No orphan directives or scripts
5. Agent instruction files match the declared `instructions` mode (file / inline / composite)
6. **Agents:** at most one `ScriptTool` with `returns`; `returns :key` matches the task schema

`Agent.call` and `frai exec` on an agent run the same structure check (once per project root) before executing.

---

## Project discovery

```bash
frai list
```

Shows all tasks (with params, MCPs, directives, scripts), pipelines, agents, and MCP servers.

---

## Logging

```bash
frai exec AnalyzeItem::Task "query(text)" --log logs/run.log
```

---

## Testing with RSpec

`rspec` is bundled. Generated projects include `spec/spec_helper.rb` that **forces `FRAI_ENV=test`** before `config/frai.rb` loads — even if `.env` has `production`. Do not run specs with `FRAI_ENV=development`; `test` is a separate env for isolation.

```bash
rspec
```

`FRAI_ENV=test` enables dry run: no LLM calls, no MCP connections.

**Tasks** — `.call` returns the rendered prompt:

```ruby
RSpec.describe AnalyzeItem::Task do
  it "includes the query in the prompt" do
    result = described_class.call(query: "ruby gems")
    expect(result).to include("ruby gems")
  end
end
```

**Agents** — dry run returns a stub (`AgentResult` from `run`):

```ruby
RSpec.describe DataAnalysisAgent do
  it "returns a stub without calling the LLM" do
    result = described_class.call("Analyze the input.", payload: {})
    expect(result).to start_with("[dry run]")
  end
end
```

For structured output, test the `returns` tool / task directly, or stub `ask` and run the tool in the agent loop.

---

## CLI reference

| Command | Alias | Description |
|---|---|---|
| `frai new NAME` | `frai n` | Create project |
| `frai generate task NAME` | `frai gt` | Generate task |
| `frai generate pipeline NAME` | `frai gp` | Generate pipeline |
| `frai generate agent NAME` | `frai ga` | Generate agent |
| `frai remove task NAME` | `frai rt` | Remove task |
| `frai check` | — | Validate project |
| `frai setup --claude` | `frai s --claude` | Claude CLI: MCPs + slash commands (optional) |
| `frai setup --codex` | `frai s --codex` | Codex CLI: MCP registration (optional) |
| `frai setup --cursor` | `frai s --cursor` | Cursor: `.cursor/mcp.json` (optional) |
| `frai destroy` | — | Clean up before deleting project |
| `frai list` | `frai l` | List everything |
| `frai exec CLASS [INPUT]` | `frai e` | Execute task/pipeline/agent |
| `frai exec ... --log PATH` | — | Execute with logging |
| `frai console` | `frai c` | Interactive Ruby console |

Input formats: see [Calling a task](#calling-a-task). Short form: `name(value)` pairs; Hash/Array as JSON or YAML inside `(...)`; plain string for pipelines/agents.

---

## Using frai inside Rails

frai can run in the Rails process itself. It loads from an initializer, and its classes live in a project namespace (for example `Ai::BaseTask` for a project folder `ai`), so they do not clash with Rails' constants.

### Layout

```
my_rails_app/
  Gemfile                            # gem "frai" (same bundle as Rails)
  config/initializers/frai.rb        # loads the frai project
  .claude/skills/ai-tasks/SKILL.md   # optional, generated by frai
  ai/                                # frai project
    .ruby-version
    Gemfile                          # used by bin/frai only; keep the frai version equal to the Rails Gemfile
    config/frai.rb
    tasks/, agents/, pipelines/, applications/
    bin/frai                         # created by frai setup --skill
```

### Setup

```bash
cd my_rails_app
bundle add frai                        # or: gem "frai", path: "..." for a local checkout
frai new ai                            # run from the Rails root; creates ai/
cd ai
frai gt analyze_item                   # run from inside ai/: generators use the current folder
cd ..
```

Then load the project from an initializer:

```ruby
# config/initializers/frai.rb
require_relative Rails.root.join("ai/config/frai").to_s
```

### Calling from Rails

Put an application class in `ai/applications/` and call it from anywhere in Rails:

```ruby
# ai/applications/application.rb
module Ai
  class Application < Frai::Application
    def call(item_id:)
      Ping::Task.call(item_id: item_id)
    end
  end
end
```

```ruby
Ai::Application.call(item_id: 42)
```

`frai new` pins the Ruby version that ran it in `ai/.ruby-version`. The Rails app and frai share one bundle, so the Ruby version must be at least 3.3 for both.

`FRAI_ENV` defaults to the Rails environment: `development` and `test` map directly, any other environment is `production`. Set `FRAI_ENV` explicitly to override.

### Running frai outside Rails

Agents and scripts run from the Rails root use the wrapper, which clears `BUNDLE_GEMFILE`, `RUBYOPT` and `RBENV_VERSION` and runs frai inside `ai/`:

```bash
ai/bin/frai check
ai/bin/frai exec AnalyzeItem::Task "item_id(42)"
```

Generate a Claude Code skill that lists all tasks with their parameters and the command to run each one:

```bash
cd ai && frai setup --skill ../.claude/skills/ai-tasks
```

Run it again after adding or changing tasks.

---

## Removing a task

```bash
frai rt analyze_item   # removes tasks/analyze_item/ and .claude/commands/analyze_item.md
```

---

## Destroying a project

```bash
frai destroy           # unregisters MCPs from Claude/Codex, prunes .cursor/mcp.json
cd ..
rm -rf my_project
```

---

## Troubleshooting

| Problem | Solution |
|---|---|
| `Directive 'task' not found` | Create `tasks/<name>/directives/task.md.erb` |
| `MissingOutput` | Add `output :text` (or Hash/Schema) to `schema do` |
| `UndeclaredDirective` / `UndeclaredScript` | Declare `use :x` / `run :x` in `schema do` |
| `LLM_API_KEY is not set` | Set `LLM_API_KEY` when `LLM_MODEL` is set; or leave `LLM_MODEL` empty for CLI mode (tasks only) |
| Agent fails without API key in production | Agents require `LLM_MODEL` and `LLM_API_KEY` — CLI mode applies to standalone tasks, not agents |
| `expected a script return` from agent | `returns` on a tool but LLM did not call it — fix instructions or use a pipeline |
| `multiple ScriptTools` with `returns` | Only one `ScriptTool` may declare `returns` per agent |
| `agents cannot be nested` | Use `Frai::PromptTool` / `ScriptTool`, not other agents |
| `Unsupported script extension` | Only `.rb`, `.py`, `.js`, `.php`, `.ts`, `.sh` are supported |
| `uninitialized constant MyTask` | Use `MyTask::Task` (not `MyTask`) with `frai exec` |
| `rspec` not found | Run `gem install frai` — rspec is bundled |
| `No MCP servers defined` | Normal if `mcp/` is empty — `frai setup --claude` still syncs slash commands; `--codex` / `--cursor` skip MCP registration |
| Slash commands / MCPs missing after `git clone` | Run `frai setup --claude` / `--codex` / `--cursor` — client config is not in the repo |
| `ruby` or `bundle` picks the wrong version inside a subfolder | `frai new` writes `.ruby-version`. For projects created earlier, add it by hand |

---

## Learn more

- [Frai documentation](https://github.com/aasmolsky/frai)
- [RubyLLM](https://github.com/crmne/ruby_llm)
- [Model Context Protocol](https://modelcontextprotocol.io/)

---

## License

MIT
