from fastapi import FastAPI

from app.reflection.router import router as reflection_router


app = FastAPI(title="Sovia API", version="0.1.0")
app.include_router(reflection_router)


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok"}


def main() -> None:
    """Run the local development server."""
    import uvicorn

    uvicorn.run("main:app", host="0.0.0.0", port=8000, reload=True)


if __name__ == "__main__":
    main()
