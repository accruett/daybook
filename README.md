# Daybook by Accruett

**Log your day by typing a sentence: in the app, or to Claude, ChatGPT or another AI app.**
A daily log for habits and finance, with an MCP server and OAuth 2.1 built into Rails 8.

[Live app](https://daybook.accruett.com) · [Decisions](#decisions-and-trade-offs) · [Architecture](#architecture)

> "Slept 11:40 to 6:50, slept well. ₹450 on lunch via UPI."
> → a Sleep entry (7h 10m, Good) and an Expense entry (₹450, Food, UPI), validated and saved.

## What it does

- **Habits:** sleep, deep work, workouts, reading, screen time and more, shown as a week grid.
- **Finance:** income, expenses and investments, with a monthly budget by category (₹).
- **Three ways to log, one set of rules:** the web form, **Accru AI** (a built-in agent on
  Anthropic, OpenAI or Gemini), or **your own AI app** through Daybook's MCP connector.
- **AI is opt-in.** Daybook sends nothing to an AI unless you choose to.

## Architecture

The web UI, the MCP server and the AI agent are thin layers over **one service layer**, so a
rule like "an expense needs a category" lives in exactly one place, whoever logs the entry.

```mermaid
flowchart LR
  subgraph Clients
    browser["Browser<br/>HAML + Hotwire"]
    aiapp["AI apps<br/>Claude, ChatGPT, …"]
  end

  subgraph Rails["Rails 8.1 monolith"]
    web["Web controllers"]
    oauth["OAuth 2.1 server<br/>Doorkeeper + PKCE<br/>dynamic registration"]
    mcp["MCP endpoint<br/>5 tools"]
    agent["Accru AI<br/>Agents::Ask + tool loop"]
    services["Service layer<br/>Entries::Create / Update<br/>Trackers::* · Finance::*"]
    validators["Validators<br/>tracker fields · entry data"]
  end

  llm[("Anthropic · OpenAI · Gemini")]
  pg[("PostgreSQL 17")]

  browser --> web
  browser -- "panel" --> agent
  aiapp -- "authorize / token" --> oauth
  aiapp -- "Bearer token" --> mcp
  agent <--> llm
  web --> services
  mcp --> services
  agent -- "agent tools" --> services
  services --> validators
  services --> pg
```

### Deployment: one box, on purpose

```mermaid
flowchart TB
  internet(("HTTPS")) --> proxy

  subgraph Lightsail["AWS Lightsail, 1 GB · deployed with Kamal"]
    proxy["kamal-proxy<br/>TLS · 60s timeout"]
    subgraph app["App container"]
      puma["Puma · single mode × 5 threads<br/>Rails + Solid Queue in-process"]
    end
    subgraph db["Postgres 17 accessory"]
      primary[("app")]
      queue[("queue")]
      cache[("cache")]
    end
    proxy --> puma
    puma --> primary
    puma --> queue
    puma --> cache
  end

  puma -- "email, retried" --> ses["AWS SES"]
  puma -- "nightly pg_dump<br/>create-only IAM" --> s3["AWS S3"]
  puma --> llm["LLM providers"]
```

## Engineering highlights

**AI cost and safety**
- Cost per message is **bounded, not metered**. Credits are checked and spent under a row lock,
  a turn stops after `MAX_TOOL_CALLS` (10) tool calls, list tools return at most 30 entries, and
  failed requests are refunded. See [`Agents::Ask`](app/services/agents/ask.rb).
- **One agent, many tools:** a new ability is a new `RubyLLM::Tool` plus a line in the
  instructions, not a new agent. See [`app/agents`](app/agents) and [`app/tools/agents`](app/tools/agents).
- Follow-up questions only continue the user's one open conversation, so follow-ups can't be
  forged to get free turns.

**MCP and OAuth 2.1**
- An MCP server inside Rails (official `mcp` gem, stateless JSON transport, 60 requests/min per
  user). See [`McpController`](app/controllers/mcp_controller.rb) and [`app/tools/mcp`](app/tools/mcp).
- OAuth 2.1 via Doorkeeper: authorization code only, **PKCE S256 enforced**, hashed tokens,
  1-hour access tokens, rotated refresh tokens, and a 90-day connection cap. Added RFC 7591
  dynamic client registration and RFC 8414/9728 discovery metadata, which MCP clients need.
  See [`config/initializers/doorkeeper.rb`](config/initializers/doorkeeper.rb).

**Security and abuse**
- Every record lookup is scoped through the signed-in user. No IDOR found in a full audit.
- Rate limits per IP *and* per account on sign-in, sign-up, recovery, password reset and email
  confirmation; Cloudflare Turnstile and a daily per-IP cap on sign-ups.
- Accounts without email: a username plus 10 recovery codes, stored as SHA-256 digests.
- CI runs Brakeman, bundler-audit and importmap audit on every check.

**Privacy (India's DPDP Act)**
- Logs never hold entries, notes, AI messages, names or emails. The filter list is
  [checked by a spec](spec/config/filter_parameter_logging_spec.rb).
- In-house error reporting keeps only the class, backtrace and request path, never messages or
  params, so no third party sees user data. See [`app/services/errors`](app/services/errors).
- Retention is enforced by scheduled jobs: AI message text cleared after 30 days, unused sessions,
  abandoned accounts and expired OAuth grants removed. See [`config/recurring.yml`](config/recurring.yml).
- Self-serve data export and immediate account deletion.

**Operations**
- Deployment rules are specs, not tribal knowledge. The proxy and Thruster timeouts must match
  and exceed the longest AI turn
  ([`deploy_spec`](spec/config/deploy_spec.rb)), and every recurring task must exist
  ([`recurring_spec`](spec/config/recurring_spec.rb)).
- Nightly `pg_dump` to S3 through an IAM user that can only create new objects, so a leaked
  key can't delete or overwrite backups. See [`docs/backups.md`](docs/backups.md).
- Email jobs retry transient SMTP errors, and failed jobs show in the admin panel.

**Quality**
- **940+ RSpec examples**: request, model, service, MCP-over-protocol, system (headless Chrome)
  and config specs.
- **Evals for the AI agent**: test sentences go to the real model and are scored on the entries they
  leave in the database. See [`docs/evals.md`](docs/evals.md).
- `bin/ci` runs RuboCop, haml-lint, bundler-audit, importmap audit, Brakeman and the full suite.

## Decisions and trade-offs

| Decision | Why | What it costs |
| --- | --- | --- |
| Accru AI runs inside the web request, not a background job | The reply comes back in the same response; no WebSockets or job polling to build and run | Each turn holds a Puma thread for up to ~60s, so threads and proxy timeouts are sized and tested together |
| AI cost is bounded per message, not metered per token | Users see a simple credit price; worst-case cost per message is known in advance | Long multi-step requests hit the cap and are asked to split |
| One Lightsail box: app, jobs and Postgres | Low cost and few moving parts for an early product; Solid Queue/Cache remove Redis | A single point of failure, mitigated by nightly off-site backups; the next step is a managed database |
| Own error reporting instead of Sentry | Error data never leaves the app, which keeps the privacy policy simple | Fewer features: grouping by fingerprint and hourly email only |
| Doorkeeper for the MCP OAuth server | Mature, well audited, and PKCE/hashed tokens are built in | Discovery metadata and dynamic registration had to be added by hand |
| Stateless MCP transport | No session store; any Puma thread can serve any request | No server-pushed notifications to AI apps |
| No Node build: importmap and vendored Bootstrap | No JS toolchain to maintain or audit | No npm ecosystem; Bootstrap updates are manual |

## Stack

Ruby 4.0 · Rails 8.1 · PostgreSQL 17 · Hotwire (Turbo, Stimulus) · HAML · Bootstrap 5 ·
Solid Queue / Solid Cache · Doorkeeper · `mcp` gem · RubyLLM · Kamal · Docker · AWS (Lightsail, SES, S3) ·
RSpec + FactoryBot

## Running locally

```sh
make setup        # bundle install, Postgres in Docker on port 5434, db:prepare
bin/dev           # server with Solid Queue running inside Puma
bin/ci            # lint, security checks and the full test suite
```

You need Docker and the Ruby version in [`.ruby-version`](.ruby-version), plus Chrome for the
system specs. The app and specs run without any API keys. To try Accru AI, run
`bin/rails credentials:edit` and add a key for at least one provider:

```yaml
anthropic:
  api_key: your-key
openai:
  api_key: your-key
gemini:
  api_key: your-key
```

## About

Designed, built and run by Rahul Khandagale, a backend Rails engineer with 8+
years of experience. Built solo with AI-assisted development (Claude Code) under conventions
written in [`CLAUDE.md`](CLAUDE.md); every design decision above was made and reviewed by me.

## License

[MIT](LICENSE). Vendored Bootstrap and Bootstrap Icons are MIT; the Plus Jakarta Sans font is under
the [SIL Open Font License](vendor/assets/stylesheets/fonts/plus-jakarta-sans-OFL.txt).
To report a vulnerability, see [SECURITY.md](SECURITY.md).
