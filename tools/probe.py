import asyncio
import sys

from runtime.provider import Antigravity, Offline


async def show(event: dict) -> None:
    print(ascii(event))


async def main() -> None:
    try:
        result = await Antigravity().probe(show)
        print("Chunks", result["chunks"])
    except (Offline, TimeoutError, OSError) as exc:
        sys.exit(str(exc) or type(exc).__name__)


if __name__ == "__main__":
    asyncio.run(main())
