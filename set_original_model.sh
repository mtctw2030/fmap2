#!/bin/bash
# 移除 Gemini CLI 模型設定 (恢復原狀)
python3 -c 'import json, os; path = os.path.expanduser("~/.gemini/settings.json"); data = json.load(open(path)); general = data.get("general", {}); general.pop("model", None); json.dump(data, open(path, "w"), indent=2)'
echo "已移除模型設定 (恢復原狀)"
