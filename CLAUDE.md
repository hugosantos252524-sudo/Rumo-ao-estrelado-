# Claude Code Game Studios -- Game Studio Agent Architecture

Indie game development managed through 49 coordinated Claude Code subagents.
Each agent owns a specific domain, enforcing separation of concerns and quality.

## Technology Stack

- **Engine**: Godot 4.8 stable (detected: 4.8.stable.official.6b1d9928d), renderer gl_compatibility
- **Language**: GDScript
- **Version Control**: Git; work branch `migration/godot-4.8` (from 25.8; before it `feature/pixel3d-lab` / `migration/godot-4.7.2` on 4.7.2). Never `main`.
- **Build System**: Godot headless export, preset "Android" (export_presets.cfg)
- **Asset Pipeline**: Godot import (`--headless --import`); own art/audio under `assets/`

> **Note**: Engine-specialist agents exist for Godot, Unity, and Unreal with
> dedicated sub-specialists. Use the set matching your engine.

## Project Structure

@.claude/docs/directory-structure.md

## Engine Version Reference

<!-- ENGINE-REFERENCE-IMPORT: the line under this comment is engine-specific,
     and there is none until an engine is set. /setup-engine, the grow's record
     step and /project-settings (engine.name) write
     @docs/engine-reference/<engine>/VERSION.md here for the chosen engine. Skills
     that need the pinned version read that file on demand either way. -->
@docs/engine-reference/godot/VERSION.md


## Technical Preferences

`project.yaml` at the repo root is the primary config store — engine, specialists,
naming, platform, performance, modes. Skills resolve it via `resolve_config`
(see `.claude/docs/config-resolution.md`).

`.claude/docs/technical-preferences.md` is the **legacy fallback**, read on demand
when a key is absent from `project.yaml`. It is not imported here: before
`/setup-engine` runs it is almost entirely `[TO BE CONFIGURED]` placeholders, and
after it runs `project.yaml` holds the real values.

## Coordination Rules

@.claude/docs/coordination-rules.md

## Collaboration Protocol

**User-driven collaboration, not autonomous execution.**
Every task follows: **Question -> Options -> Decision -> Draft -> Approval**

- Agents MUST ask "May I write this to [filepath]?" before using Write/Edit tools
  (exempt: `active.md` appends, agent memory, a subagent's new file at the path
  its orchestrating skill named; see `.claude/rules/agent-memory.md`)
- Agents MUST show drafts or summaries before requesting approval
- Multi-file changes require explicit approval for the full changeset
- No commits without user instruction
- A skipped or dismissed question is not an answer: act on nothing, re-ask in
  plain text and wait
- Started outside this file's folder? Warn first: hooks, deny rules and the
  ask-first mode load only when Claude Code starts here

See `docs/COLLABORATIVE-DESIGN-PRINCIPLE.md` for full protocol and examples.

> **First session?** Say "make me a game" (`/prototype`), or run `/start` to begin
> the guided onboarding flow.

## Coding Standards

@.claude/docs/coding-standards.md

## Context Management

Read `.claude/docs/context-management.md` on demand — it is a reference, not
session context. Two of its conventions are load-bearing and cited by name
elsewhere in the repo, so they are restated here rather than lost:

- **`production/session-state/active.md` is the session checkpoint.** The file is
  the memory, not the conversation. Read it first after any compaction, crash, or
  `/clear`.
- **Helpers in `.claude/scripts/` emit observations, never verdicts.** A script
  that scores or judges will eventually contradict a mode or override it cannot
  see. (Cited by `artifact-check.sh` and `adr-dep-graph.sh`.)

## Rumo ao Estrelato — regras do projeto (têm prioridade sobre os padrões do estúdio)

Jogo mobile (Android, retrato) de carreira de futebol: partida narrada + lances jogáveis em 3D.
Godot 4.8 / GDScript. Código em `scripts/` (não `src/`), cenas em `scenes/`, testes em
`scripts/tests/` + `scenes/tests/` (testes próprios em cena; não usa gdUnit4), dados em `data/`.

**Rodar e testar (Linux do ambiente)**
- Godot: `/opt/godot-eval/Godot_v4.8-stable_linux.x86_64` (versão estável mais recente; não usar RC/beta, nem a 4.7.2 ou a 4.6.3 para o projeto).
- Importar: `$GODOT --headless --path . --import`
- Teste: `xvfb-run -a -s "-screen 0 720x1280x24" $GODOT --path . --resolution 720x1280 res://scenes/tests/<teste>.tscn`
  (principal: `test_runner`; partida: `narrated_match_test`; 3D: `header3d_test`, `pixel3d_lab_test`...)
- Baterias de teste sempre em sequência: nunca dois testes que usam `user://` ao mesmo tempo.
- Não declarar teste aprovado sem rodar; não alterar teste antigo só para passar.

**Regras que valem sempre**
- Não recriar o jogo, não trocar o personagem, não mudar o estilo: aprimorar o que existe.
- O MatchEngine decide os lances (gol, defesa...). Animação e cena 3D só mostram.
- Nunca apagar saves, carreiras, cenas, scripts ou recursos sem autorização expressa.
- Não aumentar SAVE_VERSION sem necessidade comprovada e migração testada.
- Nunca expor ou commitar a chave de assinatura/senhas: no repositório os campos
  `keystore/release*` do export_presets.cfg ficam vazios. Nada de secrets no APK.
- Não publicar versão de produção automaticamente; não declarar pronto sem testar a build
  real; desempenho no Android só é aprovado com aparelho real.
- Sem `git reset --hard`, `git clean -f`, push forçado ou merge na `main`.
- Não usar marcas, escudos, uniformes, clubes ou jogadores reais protegidos.
- Relatórios para o dono do jogo em português.

**Autonomia**: o dono do jogo autorizou melhorias automáticas contínuas (rotina agendada),
dentro das regras acima. Nesse modo o protocolo "perguntar antes de escrever" do estúdio
vale para mudanças de escopo, exclusões e mudanças de save; o resto segue com testes.
