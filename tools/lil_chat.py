"""Terminal chat with session-only history."""
import getpass
import http.client
import json


def main() -> None:
    while True:
        key = getpass.getpass("Lil API key (hidden): ").strip()
        if key.startswith("lil_live_") and len(key) > 9 and key.isascii() and key.isprintable() and " " not in key:
            break
        print("Paste only the full lil_live_ key. Use right-click to paste in PowerShell.")
    history: list[dict[str, str]] = []
    while True:
        message = input("You: ").strip()
        if message.lower() == "exit":
            return
        if not message:
            continue
        pending = history + [{"role": "user", "content": message}]
        conn = http.client.HTTPSConnection("lil.q04ti.dev", timeout=60)
        try:
            conn.request("POST", "/v1/chat/completions",
                         json.dumps({"model": "lil", "messages": pending}),
                         {"Authorization": "Bearer " + key, "Content-Type": "application/json"})
            response = conn.getresponse()
            if response.status in (401, 403):
                print("Access denied. Restart with a valid key.")
                return
            if response.status != 200:
                print(f"HTTP {response.status}. Try again.")
                continue
            reply = json.loads(response.read())["choices"][0]["message"]["content"]
            if not isinstance(reply, str) or not reply.strip():
                raise ValueError
        except (OSError, http.client.HTTPException, ValueError, KeyError, IndexError, TypeError):
            print("No usable reply. Check your connection and try again.")
            continue
        finally:
            conn.close()
        print("Lil:", reply)
        history = pending + [{"role": "assistant", "content": reply}]


if __name__ == "__main__":
    try:
        main()
    except (KeyboardInterrupt, EOFError):
        print()
