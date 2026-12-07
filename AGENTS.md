# AGENTS.md — convenções do Lodge

Este arquivo define as convenções do repositório para agentes e humanos. Leia antes de alterar qualquer arquivo.

## Stack e estrutura

Plugin do Claude Code escrito em Markdown (skills e agents) e JSON (manifestos), com verificação em bash.

- `.claude-plugin/` — `plugin.json` e `marketplace.json`.
- `skills/<nome>/SKILL.md` — uma skill por pasta.
- `agents/<nome>.md` — um agent por arquivo.
- `templates/` — modelos para o `lodge-repo`.
- `scripts/check.sh` — verificação estrutural (dependência única: `jq`).

## Idioma

- Código, identificadores e nomes de arquivo em inglês.
- Skills, agents, documentação e mensagens do script em pt-BR.
- Conteúdo da UI e mensagens ao usuário final em pt-BR.

## Regras de domínio

- Nenhum agent ou skill de fluxo genérico cita ferramenta ou projeto específico (WatsonBrain, Corvus, `npm run`, `.nvmrc` etc.).
- Comandos de validação sempre vêm do perfil de execução da spec ou da seção `## Comandos de validação` do repositório que está sendo trabalhado; nunca são escritos no texto dos agents.
- Exceção pontual a uma regra de termo proibido: a linha recebe o marcador `<!-- check:allow -->`.

## Fluxo de specs

- Specs em `docs/specs/<NN-slug>.md`; progresso em `docs/specs/EXECUCAO.md`.
- Geração com `/lodge:spec-generator`, revisão com `/lodge:spec-hardener`, execução com `/lodge:run-spec`, revisão pós-implementação com `/lodge:post-implementation-review`.
- Branches `spec/<NN-slug>/fase-N`, com PRs empilhados por fase.
- Cada bloco é implementado por um agent, revisado e commitado de forma atômica.

## Commits

- Conventional Commits, um commit por bloco.
- Sem trailer `Co-Authored-By` de IA.

## Comandos de validação

| Chave | Comando |
|---|---|
| `format:check` | n/a (só Markdown, JSON e um script bash; estrutura coberta por `scripts/check.sh`) |
| `lint` | `bash scripts/check.sh` |
| `typecheck` | n/a (sem código compilado) |
| `test` | `bash scripts/check.sh` |
| `test:integration` | n/a |
| `e2e` | n/a |
| `validate` | `bash scripts/check.sh` |

A interface é o código de saída: 0 passa, diferente de 0 falha. `n/a (<motivo>)` pula a chave. `pendente` significa que o comando ainda não existe.
