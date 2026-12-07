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
- Bloco 2 (run-spec) ainda não estava disponível: a conferência de formato usou a origem `WatsonBrain/.claude/skills/run-spec/SKILL.md`, como a spec permite.

### Ajustes aplicados

- Removidos os blocos "Adaptable template" e todos os `[TODO]`.
- Idioma: skills reescritas em pt-BR (identificadores, comandos e caminhos sem tradução). Nomes do frontmatter: `spec-generator`, `spec-hardener`, `post-implementation-review`.
- Cursor trocado por `/lodge:run-spec` (Claude Code) nas descrições e textos.
- Sistemas de ticket específicos (Notion, Linear, Jira) e o esquema de propriedades de tickets removidos. A criação de tickets continua como fase opcional, só com pedido explícito do usuário.
- `post-implementation-review`: `name` corrigido para `post-implementation-review`; contexto do produto substituído por leitura de `AGENTS.md` (stack, regras de domínio, comandos da seção `## Comandos de validação`) e dos arquivos de convenção. Padrões gerais sem stack específica, com a ressalva de que os do `AGENTS.md` prevalecem.
- `spec-generator`: saída com cabeçalhos pt-BR da tabela de decisões (`Resumo`, `Mapa de dependências`, `## ── Nível N ──`, `## BLOCO N:`, `Problema`, `Impacto hoje`, `Estado atual do código`, `Solução proposta`, `Arquivos afetados`, `Avaliação de risco`, `**Risco total do bloco**`, `Critérios de aceite`), passo 0 com a linha de commit, riscos Baixo/Médio/Alto. Acrescentado o suporte a fases (`## ── Fase N ──` antes dos níveis), exigido pelo `run-spec`.
- `spec-hardener` reescrito com o mesmo formato do `spec-generator` e a checagem de linha de commit (fase 2.7).

### Conferência do formato contra o `run-spec` (origem)

| Exigência do `run-spec` | Resultado |
|---|---|
| Mapa de dependências com fases e níveis | Atendido. O `spec-generator` agrupa por fase quando há fases. |
| Blocos numerados com dependências | Atendido (`Bloco N ← depende do Bloco M`). |
| Seção de riscos (tabela e "Risco total") | Atendido em conteúdo, com divergência de nome: o `run-spec` diz "seção **Riscos**", a tabela de decisões diz "Avaliação de risco". Mantido o nome da tabela de decisões. Registrado para o Bloco 2 alinhar o texto do `run-spec` ao nome `Avaliação de risco` (ou aceitar ambos). |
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

### Bloqueios

Nenhum.
