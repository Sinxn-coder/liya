"""Opt-in provider integration checks. Uses the signed-in CLI and consumes quota."""
import asyncio

from runtime.provider import Antigravity, Offline


async def main() -> None:
    provider = Antigravity()
    sent = asyncio.Event()

    async def report(data: dict) -> None:
        if "models" in data:
            print("models", [m["modelId"] for m in (data["models"] or {}).get("availableModels", [])])
        elif "capabilities" in data:
            print("loadSession", data["capabilities"].get("loadSession"))
        elif "submitted" in data:
            sent.set()
        elif "text" in data:
            print("stream", len(data["text"]))
        else:
            print(ascii(data))

    try:
        first = await provider.chat("Reply with exactly plum. No tools.", report,
                                    "gemini-4-hydrogen-low")
        print("selected model completed", first["chunks"])
        sent.clear()
        task = asyncio.create_task(provider.chat("Describe a flower in 50 words. No tools.",
                                               report, resume=first["session"]))
        waiter = asyncio.create_task(sent.wait())
        await asyncio.wait([waiter,task], return_when=asyncio.FIRST_COMPLETED)
        waiter.cancel()
        if task.done():
            await task
        else:
            print("resumed, cancelling")
            await asyncio.sleep(0.35)
            task.cancel()
            await asyncio.gather(task, return_exceptions=True)
    except Offline as exc:
        print(str(exc))

    reply: list[str] = []

    async def collect(data: dict) -> None:
        await report(data)
        reply.append(data.get("text",""))

    result = await provider.chat("", collect, fixture=True)
    print("reconnected", result["chunks"], "fixture matches", "Maple 731" in "".join(reply))


if __name__ == "__main__":
    asyncio.run(main())
