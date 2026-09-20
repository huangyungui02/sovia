import os
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from pydantic import ValidationError

from app.features.shared.model import get_model
from app.settings import Settings, get_settings


class ConfigurationTests(unittest.TestCase):
    def tearDown(self) -> None:
        get_model.cache_clear()
        get_settings.cache_clear()

    def test_all_ai_environment_variables_are_required(self) -> None:
        with patch.dict(os.environ, {}, clear=True):
            with self.assertRaises(ValidationError) as context:
                Settings(_env_file=None)

        message = str(context.exception)
        self.assertIn("AI_BASE_URL", message)
        self.assertIn("AI_API_KEY", message)
        self.assertIn("AI_MODEL", message)

    def test_new_environment_variables_configure_model(self) -> None:
        environment = {
            "AI_BASE_URL": "https://example.test",
            "AI_API_KEY": "test-key",
            "AI_MODEL": "test-model",
        }
        with patch.dict(os.environ, environment, clear=True):
            settings = Settings(_env_file=None)
            with patch("app.features.shared.model.get_settings", return_value=settings):
                model = get_model()

        self.assertEqual(model.base_url, environment["AI_BASE_URL"])
        self.assertEqual(model.model, environment["AI_MODEL"])

    def test_environment_variables_override_dotenv(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            env_file = Path(directory) / ".env"
            env_file.write_text(
                "AI_BASE_URL=https://local.test\n"
                "AI_API_KEY=local-key\n"
                "AI_MODEL=local-model\n",
                encoding="utf-8",
            )
            with patch.dict(
                os.environ,
                {"AI_MODEL": "deployed-model"},
                clear=True,
            ):
                settings = Settings(_env_file=env_file)

        self.assertEqual(settings.ai_base_url, "https://local.test")
        self.assertEqual(settings.ai_api_key, "local-key")
        self.assertEqual(settings.ai_model, "deployed-model")
