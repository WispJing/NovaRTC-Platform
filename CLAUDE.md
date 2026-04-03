# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

NovaRTC-Platform is a real-time IM (instant messaging) monorepo with four nested Git repositories:

| Sub-project | Stack | Purpose |
|---|---|---|
| `NovaRTC/` | Java 21, Spring Boot, Netty, Protobuf | Backend API + real-time IM server |
| `NovaRTCAdmin/` | Vue 3, TypeScript, Vite, Element Plus | Admin management console |
| `NovaRTCClient/` | .NET 9, WPF, C# | Desktop IM client (Windows) |
| `NovartcMcp/` | Node.js, MCP SDK | AI-assisted debugging server (stdio) |

Each sub-directory is an independent Git repository. Sync scripts live in `scripts/`; a post-merge hook in `.githooks/` auto-syncs nested repos after merges.

## Build & Run Commands

```bash
# Backend (run from NovaRTC/)
mvn clean package                                     # Build all 4 Maven modules
mvn test                                              # Run tests
mvn -pl novartc-flyway -am spring-boot:run            # Run Flyway migrations only
mvn -pl novartc-server -am spring-boot:run            # Start backend (HTTP :7000, IM :9688)

# Start local infrastructure
docker compose -f docker/docker-compose.yml up -d      # MySQL(:3307), Redis, MongoDB, RocketMQ, ES, Kibana

# Admin Frontend (run from NovaRTCAdmin/)
yarn install && yarn dev                               # Dev server at localhost:5178
yarn build                                             # Production build (vue-tsc + vite)

# MCP Server (run from NovartcMcp/)
yarn install && node server.js                         # stdio MCP mode

# Desktop Client (Windows only)
dotnet build NovaRTCClient.sln                         # Requires .NET 9 SDK
```

## Architecture

**Backend** is a modular monolith with event-driven messaging:
- Spring MVC HTTP server on port 7000 + embedded Netty server on port 9688 for TCP/WebSocket IM
- Protobuf serialization for real-time messages; REST JSON for HTTP APIs
- Message dispatch uses a strategy pattern: `ChatDispatchService` interface with `LocalChatDispatchService` (single-instance) and `RocketMQChatDispatchService` (multi-instance) implementations
- MySQL (MyBatis-Plus) for structured data; MongoDB for chat messages; Redis for presence/caching; RocketMQ for pub/sub dispatch

**Backend Maven modules:**
- `novartc-common` — shared constants, enums, utilities (JWT, MD5, Redis), Result wrapper
- `novartc-flyway` — standalone DB migration runner
- `novartc-server` — main app: controllers, services, mappers, Netty server, MQ consumers
- `novartc-generator` — MyBatis-Plus code generator utility

**Key backend packages in novartc-server:**
- `controller/` — REST: LoginController, ChatController, ContactController
- `admin/controller/` — Admin REST: auth, users, chats, logs, online mgmt, risk control
- `netty/` — NovaRTCServer, MessageHandler, UserAuthHandler, HeartbeatHandler, UserChannelManager
- `queue/` — dispatch abstraction (local vs RocketMQ)
- `entity/mysql/` — JPA entities; `entity/mongodb/` — MongoDB documents
- `mapper/` — MyBatis-Plus interfaces + XML in `resources/mappers/`
- `service/` — business logic; `service/impl/` — implementations
- `proto/` — Protobuf definitions and generated Java code

**Data stores:** MySQL (port 3307, db `novartc`), MongoDB (27017), Redis (6379), RocketMQ (namesrv 9876, broker 10909/10911)

**Database schema** managed by Flyway under `novartc-flyway/src/main/resources/db/migration/`. Key tables: `im_user`, `im_friend`, `im_group_chat`, `im_group_member`, `im_single_chat`, `im_friend_request`, admin RBAC tables, risk control tables.

## NovaRTCAdmin UI Design System

When generating or modifying Vue admin views, follow the established glassmorphism design language. Global tokens are defined in `NovaRTCAdmin/src/styles.css` via CSS custom properties.

**Composition pattern** — every view follows this structure:
```
<div class="[view]-page">            <!-- flex column, gap: 18px -->
  <AdminPageHero ... />              <!-- optional: eyebrow + title + stats -->
  <AdminMetricGrid :cards="..." />   <!-- optional: KPI cards with colored top bars -->
  <AdminPanelCard title="...">       <!-- main content: table, form, etc. -->
    <AdminCardHeader />              <!-- title + actions row -->
    <el-table ... />                 <!-- or other content -->
  </AdminPanelCard>
</div>
```

**Design tokens** — always use CSS variables, never hardcode colors:
- Surfaces: `var(--surface)` (frosted white), `var(--surface-strong)`, `var(--surface-dark)`
- Text: `#132033` (primary), `var(--text-muted)` (`#5c6c80`, secondary), `var(--text-soft)` (tertiary)
- Accents: `var(--accent-strong)` (`#143f8f`, navy), `var(--accent-teal)` (`#0d7d91`), `var(--accent-warm)` (`#f08d49`)
- Borders: `var(--line-soft)`, `var(--line-strong)`
- Shadows: `var(--shadow-soft)`, `var(--shadow-float)`

**Visual style** — glassmorphism language:
- Containers use `.page-card`: `border-radius: 28px`, `backdrop-filter: blur(18px)`, `background: var(--surface)`
- Buttons: `border-radius: 16px`, `font-weight: 600`
- Tags: `border-radius: 999px` (pill-shaped)
- Inputs/selects: `border-radius: 16px`, `min-height: 44px`
- Metric card top bars: rotating 4-tone cycle — `rgba(20,63,143)`, `rgba(13,125,145)`, `rgba(240,141,73)`, `rgba(28,128,102)`
- Brand gradient: `linear-gradient(135deg, #143f8f 0%, #0d7d91 52%, #f08d49 100%)`
- No hard shadows, no sharp corners, no flat solid backgrounds

**Typography**:
- Font: `"Aptos", "Segoe UI", "PingFang SC", "Microsoft YaHei", sans-serif`
- Headings: tight letter-spacing (`-0.04em`), `line-height: 1.02`, size via `clamp()`
- Eyebrow labels: 12px, `font-weight: 700`, `letter-spacing: 0.12em`, uppercase, accent-colored

**Layout**: CSS Grid for page-level (responsive breakpoint 1100px), Flexbox inside cards. Spacing gap 18-20px, card padding 18-22px.

**Styling approach**: Plain CSS in scoped `<style>` blocks only. No Tailwind, no SCSS. Use CSS variables from `styles.css`.

## Coding Conventions

- **Java**: 4-space indent, UTF-8, package `io.github.xiaotang.novartc.*`, PascalCase classes, lowerCamelCase methods. Service interfaces in `service/`, impls in `service/impl/`, XML mappers in `resources/mappers/`. Chinese JavaDoc for public APIs.
- **Vue/TS**: 2-space indent, PascalCase components, feature folders under `src/views/`, API wrappers in `src/api/modules/`.
- **C#**: 4-space indent, standard .NET conventions.
- **Time**: UTC only across all layers — Java, DB connections, JSON serialization, scheduled tasks, logs. Never rely on system-default timezone.
- **Commit messages**: Short imperative subjects in Chinese (e.g., `增加风控管理`).
- **Suggest commit messages**: After completing a coherent file change or feature, provide one suggested Git commit message covering the current unadded/uncommitted work. Do not output a commit message after every command; only when a complete modification, adjustment, or addition has been finished. Use `git status` and `git diff` to see what changed.
- **No secrets**: Never commit credentials from `application-dev.yml`, Docker volumes, or generated logs.
