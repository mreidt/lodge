#!/usr/bin/env bash
set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "erro: jq não encontrado; instale jq para rodar scripts/check.sh" >&2
  exit 2
fi

cd "$(git rev-parse --show-toplevel)"

failures=0
fail() {
  echo "$1: $2" >&2
  failures=$((failures + 1))
}

# 1. JSON válido em todo arquivo versionado ou pronto para versionar (sem ignorados).
json_count=0
while IFS= read -r f; do
  [ -z "$f" ] && continue
  json_count=$((json_count + 1))
  if ! jq empty "$f" >/dev/null 2>&1; then
    fail "$f:1" "JSON inválido"
  fi
done < <(git ls-files --cached --others --exclude-standard -- '*.json')

# 2. Frontmatter e nome em skills/*/SKILL.md e agents/*.md.
skill_count=0
agent_count=0
check_frontmatter() {
  local file="$1" expected_name="$2"
  if [ "$(sed -n '1p' "$file")" != "---" ]; then
    fail "$file:1" "frontmatter ausente (a linha 1 deve ser ---)"
    return
  fi
  local close
  close=$(awk 'NR>1 && /^---$/ {print NR; exit}' "$file")
  if [ -z "$close" ]; then
    fail "$file:1" "frontmatter sem fechamento (---)"
    return
  fi
  local header name desc
  header=$(sed -n "2,$((close - 1))p" "$file")
  name=$(printf '%s\n' "$header" | sed -n 's/^name:[[:space:]]*//p' | head -1)
  desc=$(printf '%s\n' "$header" | sed -n 's/^description:[[:space:]]*//p' | head -1)
  if [ -z "$name" ]; then
    fail "$file:1" "frontmatter sem 'name:' não vazio"
  elif [ "$name" != "$expected_name" ]; then
    fail "$file:1" "name '$name' diferente do esperado '$expected_name'"
  fi
  if [ -z "$desc" ]; then
    fail "$file:1" "frontmatter sem 'description:' não vazio"
  fi
}

while IFS= read -r f; do
  [ -z "$f" ] && continue
  skill_count=$((skill_count + 1))
  check_frontmatter "$f" "$(basename "$(dirname "$f")")"
done < <(find skills -mindepth 2 -maxdepth 2 -name SKILL.md 2>/dev/null | sort)

while IFS= read -r f; do
  [ -z "$f" ] && continue
  agent_count=$((agent_count + 1))
  check_frontmatter "$f" "$(basename "$f" .md)"
done < <(find agents -maxdepth 1 -name '*.md' 2>/dev/null | sort)

# 3. Nenhum placeholder de template.
while IFS= read -r line; do
  [ -z "$line" ] && continue
  file="${line%%:*}"
  rest="${line#*:}"
  lineno="${rest%%:*}"
  fail "$file:$lineno" "placeholder de template [TODO"
done < <(grep -rn --include='*.md' -F '[TODO' skills agents 2>/dev/null || true)

# 4. Termos proibidos, com escopo. Linha com <!-- check:allow --> é ignorada.
# scan <regex> <motivo> <modo: i|s> <caminho>...
scan() {
  local pattern="$1" reason="$2" mode="$3"; shift 3
  local -a opts=(-rn -E)
  [ "$mode" = "i" ] && opts+=(-i)
  local line file rest lineno
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    case "$line" in *'check:allow'*) continue ;; esac
    file="${line%%:*}"
    rest="${line#*:}"
    lineno="${rest%%:*}"
    fail "$file:$lineno" "$reason"
  done < <(grep "${opts[@]}" -e "$pattern" "$@" 2>/dev/null || true)
}

scan 'npm run|npm test|\.nvmrc' "termo específico de projeto proibido (npm/.nvmrc)" i agents skills/run-spec
scan 'watson|corvus|ownerId|apps/api|v2/' "termo específico de projeto proibido" i agents skills
scan '\b[a-z]+Cents\b' "termo específico de projeto proibido (*Cents)" s agents skills

# 5. Todo marcador {{nome}} dos templates está documentado na skill lodge-repo.
if [ -d templates ]; then
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    file="${line%%:*}"
    rest="${line#*:}"
    lineno="${rest%%:*}"
    marker="${rest#*:}"
    if ! grep -qF -- "$marker" skills/lodge-repo/SKILL.md 2>/dev/null; then
      fail "$file:$lineno" "marcador $marker não documentado em skills/lodge-repo/SKILL.md"
    fi
  done < <(grep -rnoE --include='*.tmpl' '\{\{[a-z_]+\}\}' templates 2>/dev/null || true)
fi

if [ "$failures" -gt 0 ]; then
  echo "falhou: $failures problema(s) em $skill_count skills, $agent_count agents, $json_count json" >&2
  exit 1
fi

echo "ok: $skill_count skills, $agent_count agents, $json_count json"
