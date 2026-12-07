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
