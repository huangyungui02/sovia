"""Parse the chat stream's visible text and reply suggestions."""

import json
import re
from collections.abc import AsyncIterator


METADATA_MARKER = "---JSON_METADATA---"
DEFAULT_OPTIONS = [
    "What assumption am I making?",
    "What would I choose without fear?",
    "I need to think about this differently.",
]


def parse_metadata(raw: str) -> list[str]:
    """Parse the options block and provide a safe UI fallback."""
    cleaned = raw.strip()
    cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned, flags=re.IGNORECASE)
    cleaned = re.sub(r"\s*```$", "", cleaned)
    try:
        value = json.loads(cleaned)
        options = value.get("options", [])
        if isinstance(options, list):
            normalized = [str(item).strip() for item in options if str(item).strip()]
            if len(normalized) >= 3:
                return normalized[:3]
    except (json.JSONDecodeError, AttributeError, TypeError):
        pass
    return DEFAULT_OPTIONS


async def split_coach_stream(chunks: AsyncIterator[str]):
    """Yield body deltas while retaining the trailing metadata for JSON parsing."""
    pending = ""
    metadata = ""
    found_marker = False
    tail_size = len(METADATA_MARKER) - 1

    async for chunk in chunks:
        if not chunk:
            continue
        if found_marker:
            metadata += chunk
            continue

        pending += chunk
        marker_index = pending.find(METADATA_MARKER)
        if marker_index >= 0:
            body = pending[:marker_index]
            if body:
                yield "delta", body
            metadata = pending[marker_index + len(METADATA_MARKER) :]
            pending = ""
            found_marker = True
            continue

        if len(pending) > tail_size:
            safe_text = pending[:-tail_size]
            pending = pending[-tail_size:]
            if safe_text:
                yield "delta", safe_text

    if not found_marker and pending:
        yield "delta", pending
    yield "options", parse_metadata(metadata) if found_marker else DEFAULT_OPTIONS
