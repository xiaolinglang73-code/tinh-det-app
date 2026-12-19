Thu muc cau hinh AI cuc bo.
- Khi build/chay tren may ca nhan: dat file ai_local.json (da nam trong .gitignore, khong bi day len GitHub) voi noi dung {"apiKey": "..."}.
- Khi build iOS .ipa qua GitHub Actions: truyen --dart-define=GEMINI_API_KEY=${{ secrets.GEMINI_API_KEY }}.
