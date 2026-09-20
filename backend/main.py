from fastapi import FastAPI

from app.features.chat.router import router as chat_router
from app.features.summarize.router import router as summarize_router


app = FastAPI(title="Sovia API", version="0.1.0")
app.include_router(chat_router)
app.include_router(summarize_router)


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


def main() -> None:
    """Run the local development server."""
    import uvicorn

    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)


if __name__ == "__main__":
    main()
