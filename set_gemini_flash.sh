#!/bin/bash
# 設定 Gemini CLI 模型為 Gemini 3 Flash Preview
python3 -c 'import json, os; path = os.path.expanduser("~/.gemini/settings.json"); data = json.load(open(path)); data.setdefault("general", {})["model"] = "gemini-3-flash-preview"; json.dump(data, open(path, "w"), indent=2)'
echo "已設定模型為: gemini-3-flash-preview"
