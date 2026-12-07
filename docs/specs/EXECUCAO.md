# Registro de execução

Cada bloco de spec registra aqui os comandos de verificação executados e o resultado real (inclusive falhas e bloqueios), no mesmo commit do bloco.

---

## Bloco 1 — Esqueleto do plugin e verificação (spec 01-lodge-plugin)

**Data**: 2026-12-07

### Conferência do formato

- `.claude-plugin/plugin.json` e `.claude-plugin/marketplace.json` conferidos contra a documentação oficial de plugins do Claude Code (`code.claude.com/docs/en/plugins-reference` e `plugins/marketplace-reference`). Campos usados e formatos batem: `name`, `version`, `description`, `author: { name }`, `repository` como string; marketplace com `name`, `owner: { name }` e `plugins[].source: "./"` para plugin na raiz.
- `skills/` e `agents/` são diretórios padrão na raiz do plugin, sem caminho explícito no manifesto.
- Sem divergência em relação à spec.

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` (repositório com os arquivos do bloco) | passou — `ok: 0 skills, 0 agents, 2 json` |
| `bash -n scripts/check.sh` | passou |
| Caso negativo: `agents/x.md` com `npm run test` e `skills/x/SKILL.md` sem `description:` e `bad.json` com JSON inválido | falhou com saída 1 e as três linhas `arquivo:linha: motivo` (`agents/x.md:5`, `skills/x/SKILL.md:1`, `bad.json:1`) |
| Caso negativo: `skills/x/ok.md` com `percentes recents` | não disparou a regra de `Cents` |
| Mesmos arquivos temporários, removidos antes do commit | `bash scripts/check.sh` volta a sair com 0 |

Os arquivos temporários dos casos negativos não foram commitados.

### Não verificado neste bloco

- `/plugin marketplace add ~/workspace/lodge` não foi executado: o CLI `claude` não está instalado neste ambiente. Pendente de verificação manual numa sessão do Claude Code.
- `claude plugin validate` não foi executado pelo mesmo motivo. Pendente.

### Desvios

- A checagem de JSON usa `git ls-files --cached --others --exclude-standard` em vez de `git ls-files`, para validar também os manifestos antes do primeiro `git add`. O conjunto resultante é o mesmo de arquivos versionados após o commit.
- `scripts/check.sh` sai com 1 quando há falhas (o resumo de falha vai para stderr).

### Bloqueios

Nenhum.

---

## Bloco 3 — Skills de spec ajustadas ao Lodge (spec 01-lodge-plugin)

**Data**: 2026-12-07

### Origem

- `spec-generator`, `spec-hardener` e `post-implementation-review` copiados de `~/.claude/skills/` e reescritos em `skills/<nome>/SKILL.md`. As cópias globais não foram alteradas nem apagadas.
- Na primeira entrega, o Bloco 2 não estava disponível e a conferência usou a origem `WatsonBrain/.claude/skills/run-spec/SKILL.md`. Na rodada de revisão, a conferência foi refeita contra o run-spec do Bloco 2 (worktree `agent-ad2ad85e981ae9f4b`).

### Ajustes aplicados

- Removidos os blocos "Adaptable template" e todos os `[TODO]`.
- Idioma: skills reescritas em pt-BR (identificadores, comandos e caminhos sem tradução). Nomes do frontmatter: `spec-generator`, `spec-hardener`, `post-implementation-review`.
- Cursor trocado por `/lodge:run-spec` (Claude Code) nas descrições e textos.
- Sistemas de ticket específicos (Notion, Linear, Jira) e o esquema de propriedades de tickets removidos. A criação de tickets continua como fase opcional, só com pedido explícito do usuário.
- `post-implementation-review`: `name` corrigido para `post-implementation-review`; contexto do produto substituído por leitura de `AGENTS.md` (stack, regras de domínio, comandos da seção `## Comandos de validação`) e dos arquivos de convenção. Padrões gerais sem stack específica, com a ressalva de que os do `AGENTS.md` prevalecem.
- `spec-generator`: saída com cabeçalhos pt-BR da tabela de decisões (`Resumo`, `Mapa de dependências`, `## ── Nível N ──`, `## BLOCO N:`, `Problema`, `Impacto hoje`, `Estado atual do código`, `Solução proposta`, `Arquivos afetados`, `Avaliação de risco`, `**Risco total do bloco**`, `Critérios de aceite`), passo 0 com a linha de commit, riscos Baixo/Médio/Alto. Acrescentado o suporte a fases (`## ── Fase N ──` antes do primeiro bloco de cada fase, sem cabeçalhos de nível), exigido pelo `run-spec`.
- `spec-hardener` reescrito com o mesmo formato do `spec-generator` e a checagem de linha de commit (fase 2.7).

- Rodada de revisão: seção `## Perfil de execução` opcional no `spec-generator`, com as sete chaves, `n/a (<motivo>)`, `pendente` e a regra "a spec vence o `AGENTS.md`"; preservada no `spec-hardener`. Fases com exemplo de mapa e cabeçalhos `## ── Fase N ──` no corpo. Etapas internas renomeadas para `Etapa N`, sem colidir com as fases da spec. Nota de idioma sem "nomes de propriedades de tickets" no hardener e no `post-implementation-review`, que agora cita todas as chaves do contrato e usa `<base>...{branch}`.

### Conferência do formato contra o `run-spec` (Bloco 2)

| Exigência do `run-spec` | Resultado |
|---|---|
| Mapa de dependências com fases e níveis | Atendido. O `spec-generator` agrupa por fase quando há fases. |
| Blocos numerados com dependências | Atendido (`Bloco N ← depende do Bloco M`). |
| Seção de riscos (tabela e "Risco total") | Atendido. O run-spec do Bloco 2 usa "Avaliação de risco" e "**Risco total do bloco**", o mesmo nome da tabela de decisões. Sem divergência pendente. |
| Estado atual do código | Atendido (`Estado atual do código`). |
| Critérios de aceite | Atendido. |
| Passo 0 com a linha de commit | Atendido (subpasso 0 de cada bloco). |
| Níveis de risco Baixo/Médio/Alto | Atendido. |

### Comandos executados

| Comando | Resultado |
|---|---|
| `bash scripts/check.sh` | passou — `ok: 3 skills, 0 agents, 2 json`, saída 0 |
| busca por `[TODO`, `cursor`, `watson`, `corvus`, `ownerId`, `apps/api`, `v2/`, `npm`, `nvmrc`, `typescript`, `notion`, `linear`, `jira` em `skills/` | sem ocorrências |

### Não verificado neste bloco

- `/lodge:spec-generator`, `/lodge:spec-hardener` e `/lodge:post-implementation-review` não foram invocados: o plugin ainda não está instalado. Pendente para a verificação manual da Fase 3.

### Desvios

- Acréscimo de suporte a fases no formato do `spec-generator`, não previsto no texto do bloco. Motivo: o `run-spec` exige fases no mapa de dependências.
- Esquema de tickets removido em vez de traduzido, para não fixar sistema específico (conforme "sem propriedades de sistema específico" do bloco).
- Cortados junto com os tickets: `Batch` (classificação Pode automatizar / Pode automatizar + Smoke Test / Segurar), `Smoke Test Protocol` e o ticket de teste extra para blocos de risco Médio ou Alto.

### Bloqueios

Nenhum.
