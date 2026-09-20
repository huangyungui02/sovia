import unittest

from app.features.chat.output_parser import DEFAULT_OPTIONS, parse_metadata, split_coach_stream


class OutputParserTests(unittest.IsolatedAsyncioTestCase):
    def test_parses_three_options(self) -> None:
        raw = '{"options":["one","two","three"]}'
        self.assertEqual(parse_metadata(raw), ["one", "two", "three"])

    def test_invalid_json_uses_fallback(self) -> None:
        self.assertEqual(parse_metadata("not json"), DEFAULT_OPTIONS)

    async def test_marker_can_span_chunks(self) -> None:
        async def chunks():
            for chunk in ["A useful question\n\n---JSON_", "METADATA---\n", '{"options":["1","2","3"]}']:
                yield chunk

        events = [event async for event in split_coach_stream(chunks())]
        body = "".join(value for kind, value in events if kind == "delta")
        options = next(value for kind, value in events if kind == "options")
        self.assertEqual(body, "A useful question\n\n")
        self.assertEqual(options, ["1", "2", "3"])


if __name__ == "__main__":
    unittest.main()
