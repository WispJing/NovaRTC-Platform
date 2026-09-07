# Repository Guidelines

## Development Status
Development on the C# desktop client (`NovaRTCClient/`) is paused: do not start new features, refactors, or fixes there unless explicitly instructed. In this workspace, "前端" (frontend) uniformly refers to the Web frontend project `NovaRTCWeb/`; tasks mentioning "前端" without further qualification target `NovaRTCWeb/`, not `NovaRTCAdmin/` (admin console) or `NovaRTCClient/`.

## Project Structure & Module Organization
This workspace contains multiple related projects. `NovaRTC/` is the Java 21 backend Maven parent project with modules `novartc-common`, `novartc-flyway`, `novartc-server`, `novartc-generator`, `novartc-job`, and `novartc-job-starter`. Backend code lives under `src/main/java`; runtime configuration and MyBatis XML live in `NovaRTC/novartc-server/src/main/resources`, and Flyway migrations plus the standalone migration bootstrap live in `NovaRTC/novartc-flyway/src/main`. `novartc-job` is a standalone Spring Boot + Thymeleaf scheduled-task platform (server-rendered pages, not a Vue SPA): task definitions live in `job_info`, triggers notify target services over RocketMQ (`novartc-job-topic`) to run configured handlers, and results flow back on `novartc-job-result-topic` into `job_log`; run it as a single instance. `novartc-job-starter` is the only target-service execution dependency: configure `novartc.job.executor.service-name`, annotate permitted public Spring Bean methods with `io.github.xiaotang.novartc.common.job.JobHandler`, and add the same kebab-case service name to the scheduler's `job.allowed-services`. The scheduler routes one task to one service with the shared topic's RocketMQ Tag; never expose arbitrary class/method reflection. `NovaRTCAdmin/` is the Vue 3 + Vite admin console with feature views in `src/views`, API wrappers in `src/api/modules`, and state in `src/store`. `NovartcMcp/` is a Node.js MCP server centered on `server.js`. `NovaRTCClient/` contains the .NET client solution and UI assets; its development is currently paused.

## Build, Test, and Development Commands
Run commands from the relevant subproject directory:

- `cd NovaRTC && mvn clean package`: build all backend modules.
- `cd NovaRTC && mvn test -DskipTests=false`: run Java tests in available modules; the parent POM skips tests by default.
- `cd NovaRTC/novartc-flyway && mvn spring-boot:run`: run Flyway migrations only.
- `cd NovaRTC && mvn -pl novartc-job -am spring-boot:run`: start the scheduled-task platform (Thymeleaf UI) on port 7010.
- `cd NovaRTC && docker compose -f docker/docker-compose.yml up -d`: start MySQL, Redis, MongoDB, RocketMQ, and observability services for local integration.
- `cd NovaRTCAdmin && yarn install && yarn dev`: start the admin UI on Vite.
- `cd NovaRTCAdmin && yarn build`: type-check and produce a production build.
- `cd NovartcMcp && yarn install && yarn start`: run the MCP server with Node 18+.

## Database Schema Changes
All MySQL schema changes must go through the Flyway migration module; hand-altering tables via SQL clients is not allowed. Regenerate entity/mapper code when a new table or a mapping-affecting column change requires it.

- Add a versioned script under `NovaRTC/novartc-flyway/src/main/resources/db/migration/` following the existing `VX.Y.Z__name.sql` naming; never edit a migration that has already been applied.
- Apply migrations from inside the flyway module: `cd NovaRTC/novartc-flyway && mvn spring-boot:run`.
- For a new table or mapping-affecting column change, regenerate entity/mapper code: set `addInclude` in `CodeGenerator` (`novartc-generator`) to only the target table, select the target module and parent package explicitly, then run `cd NovaRTC && mvn -pl novartc-generator compile exec:java -Dexec.mainClass=io.github.xiaotang.novartc.generator.CodeGenerator -Dgen.module=<module> -Dgen.parent=<parent-package>`. Keep the generated-table record separately from the active `addInclude` selection.
- Entity/mapper code for new MySQL tables comes from generator output, not hand-writing.

## Coding Style & Naming Conventions
Follow the existing style in each module instead of introducing a new formatter. Java packages use lowercase `io.github.xiaotang.novartc...`; classes use PascalCase; mapper/config resource names mirror domain entities, for example `ImUserMapper.xml`. `NovaRTCAdmin/` uses TypeScript with 2-space indentation; `NovaRTCWeb/` follows its own JavaScript and 4-space convention. Use 4-space indentation in Java and C# sources. No repo-wide ESLint or Prettier config is checked in, so keep diffs minimal and consistent.
For backend code and configuration, treat UTC as the only canonical time zone. New Java time handling, database connection settings, serialization, and logs must use UTC explicitly; do not rely on system-default local time zones.

## Testing Guidelines
Automated coverage is currently light. Add or extend Maven tests under `src/test/java` when touching backend logic. For frontend and MCP changes, include manual verification steps in your PR, such as login flow, chat history queries, or MCP tool execution against a local stack.

## Commit & Pull Request Guidelines
Recent history uses short imperative subjects, often in Chinese, such as `Codex-增加风控管理` or `增加使用手册`. Keep commit messages concise, scoped, and action-oriented. PRs should state which subproject was changed, summarize user-visible behavior, list local commands run, link related issues, and attach screenshots for `NovaRTCAdmin` UI changes.
After completing a coherent file change or feature change, provide one suggested Git commit message covering the current unadded/uncommitted work. Do not output a commit message after every command; only do it when a complete modification, adjustment, or addition has been finished.
Suggested Git commit messages in assistant responses must be written in Chinese.

## Security & Configuration Tips
Do not commit secrets from `application-dev.yml`, local Docker volumes, or generated logs. Treat `NovaRTC/docker/` data directories, `dist/`, `bin/`, and `obj/` as local artifacts, not review targets.

## Automation Scripts
Repository automation scripts live in `scripts/`. See `scripts/README.md` for nested repository sync, remote refresh, and Git hook installation details.
