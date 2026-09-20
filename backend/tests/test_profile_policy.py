import unittest

from app.features.chat.schemas import ChatRequest
from app.features.shared.context import saved_context
from app.features.shared.profile_policy import PROFILE_FIELDS, PROFILE_POLICY
from app.features.shared.schemas import ProfileContext
from app.features.summarize.schemas import ProfilePatch
from app.features.summarize.service import SUMMARY_PROMPT


class ProfilePolicyTests(unittest.TestCase):
    def test_ten_fields_and_flat_lists_are_the_wire_contract(self):
        profile = ProfileContext(current_focus=["Explore a career change", "Settle into a new city"])
        self.assertEqual(set(profile.model_dump()), set(PROFILE_FIELDS))
        self.assertEqual(len(PROFILE_FIELDS), 10)
        self.assertIsInstance(profile.model_dump()["current_focus"], list)
        for name in PROFILE_FIELDS:
            if name not in {"about_me", "life_context"}:
                self.assertIn(name + "_to_add", ProfilePatch.model_fields)
                self.assertIn(name + "_to_remove", ProfilePatch.model_fields)

    def test_chat_receives_shared_meanings_and_update_examples(self):
        context = saved_context(ChatRequest(
            messages=[{"role": "user", "content": "Hello"}],
            profile=ProfileContext(),
            mentor={},
            actions=[],
            memories=[],
        ))
        self.assertIn(PROFILE_POLICY, context)
        for meaning in PROFILE_FIELDS.values():
            self.assertIn(meaning, context)
        self.assertIn("Experiences and insights from this particular day", context)
        self.assertIn("remove the original text and add the revised text", context)
        self.assertIn("requires the user's confirmation", context)

    def test_empty_patch_is_no_update_and_explicit_clearing_is_distinct(self):
        patch = ProfilePatch().model_dump()
        self.assertIsNone(patch["about_me"])
        self.assertTrue(all(not v for v in patch.values()))
        self.assertEqual(ProfilePatch(about_me="").about_me, "")
        self.assertIn("profile_patch", SUMMARY_PROMPT)
