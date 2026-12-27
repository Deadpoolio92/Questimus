# Command Patterns

This document describes the common patterns for slash commands, helping you choose the right structure for your workflow.

## Pattern Categories

### 1. Workflow Automation Pattern

**Structure:** Analyze → Act → Report

**When to use:**

- Multi-step workflows with clear sequence
- Commands that need to analyze before acting
- Workflows that produce specific outputs (commits, PRs, reports)

**Example workflow:**

1. Check for context files (e.g., `.PLAN.md`)
2. Analyze current state (git status, file changes)
3. Perform actions (create commit, submit PR)
4. Report results to user

**Key features:**

- Explicit file check order
- Conditional logic based on file existence
- Clear success output format
- Context-aware decision making

### 2. Iterative Fixing Pattern

**Structure:** Run → Parse → Fix → Repeat

**When to use:**

- Commands that fix issues iteratively (linting, tests, CI)
- Workflows that need multiple attempts to succeed
- Tasks with clear pass/fail criteria

**Key features:**

- Iteration control (max attempts, stuck detection)
- Progress tracking with todo tracking (todo_write)
- Clear stopping conditions
- Categorization of failure types
- Incremental fix application

### 3. Subagent Delegation Pattern

**Structure:** Context → Delegate → Iterate

**When to use:**

- Complex tasks requiring specialized agents
- Multi-phase workflows with human review
- Tasks that benefit from agent specialization

**Key features:**

- Clear agent invocation instructions
- Phase-based workflow (planning → review → execution)
- Explicit save-to-disk trigger
- User review checkpoints
- Context gathering before delegation

### 4. Simple Execution Pattern

**Structure:** Parse Arguments → Execute → Return Output

**When to use:**

- Single-step commands with arguments
- Wrapper commands for existing tools
- Commands that simply run and report

**Key features:**

- Argument handling (required vs optional)
- Direct tool invocation
- Minimal logic
- Output formatting

## Advanced Patterns

### Multi-Subagent Orchestration

**When to use:** Complex workflows requiring multiple specialized agents in sequence — e.g. an Explore-type agent to find relevant files, then a planning agent to produce an implementation plan reviewed with the user, then direct execution of the approved plan in the main conversation with todo_write tracking.

### Context File Priority Checks

**When to use:** Commands that can operate in different modes based on available context. Check files in priority order (e.g. `.PLAN.md` > `.github/CONTRIBUTING.md` > `AGENTS.md` > `README.md`) and use the first one found to inform the workflow.

### Conditional Tool Selection

**When to use:** Commands that choose tools/approach based on task complexity — e.g. delegate to a subagent with a detailed plan when changes span 3+ files or introduce new abstractions; otherwise execute directly with a simpler workflow.

### Makefile Integration Pattern

**When to use:** Commands that need to run make targets. Always run `pytest`/`pyright`/`ruff`/`prettier`/`make`/`gt` directly in the shell — process exit codes and parse errors from the output.

### Progressive Disclosure Pattern

**When to use:** Commands that start simple but can get more complex based on results. Start with a minimal check, expand scope progressively only if issues are found, and stop once the success criteria are met rather than over-analyzing upfront.

## Pattern Selection Guide

| If the command needs to...              | Use this pattern           |
| ---------------------------------------- | -------------------------- |
| Create commits/PRs based on analysis     | Workflow Automation        |
| Fix issues iteratively until passing     | Iterative Fixing           |
| Create plans or delegate to specialists  | Subagent Delegation        |
| Run a tool and display results           | Simple Execution           |
| Coordinate multiple subagents           | Multi-Subagent Orchestration |
| Check multiple context files             | Context File Priority      |
| Choose approach based on complexity      | Conditional Tool Selection |
| Run make targets                         | Makefile Integration       |
| Start simple and expand as needed        | Progressive Disclosure     |

## Combining Patterns

Commands often combine multiple patterns — e.g. a stack-submission command combining Context File Priority (check `.PLAN.md`) with Workflow Automation (analyze → commit → submit) and Conditional Tool Selection (use plan if it exists); or a CI-fixing command combining Iterative Fixing with Makefile Integration and Progressive Disclosure (expand todos as issues are found).

## Writing Pattern-Specific Instructions

When implementing a pattern, include: a clear numbered sequence of steps, expected outcomes at each step, an error-handling approach, and explicit success criteria. Pattern-specific elements to add:

- **Workflow Automation:** file checks before analysis, conditional branches, output format specifications.
- **Iterative Fixing:** max iteration count, stuck-detection logic, progress-tracking requirements, per-category fix instructions.
- **Subagent Delegation:** exact subagent invocation syntax, context to pass to the subagent, user review checkpoints, save-to-disk instructions.
- **Simple Execution:** argument parsing logic, command invocation syntax, output formatting requirements.
