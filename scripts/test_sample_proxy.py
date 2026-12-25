import unittest
from pathlib import Path
from tempfile import TemporaryDirectory
from serve_sample import allowed, fixture_audio_directory, EXPECTED_CLIPS

class PolicyTests(unittest.TestCase):
    def test_zero_partial_and_full_audio_sets(self):
        with TemporaryDirectory() as tmp:
            directory = Path(tmp)
            self.assertIsNone(fixture_audio_directory(directory))
            for index, name in enumerate(sorted(EXPECTED_CLIPS), start=1):
                (directory / name).touch()
                if index < 6:
                    with self.assertRaisesRegex(ValueError, "all six expected WAV clips or none"):
                        fixture_audio_directory(directory)
            self.assertEqual(fixture_audio_directory(directory), directory)
            (directory / "unexpected.wav").touch()
            with self.assertRaisesRegex(ValueError, "all six expected WAV clips or none"):
                fixture_audio_directory(directory)

    def test_public_routes(self):
        id = "a" * 36
        for verb, path in [
            ("GET", "/health"), ("POST", "/sessions"), ("GET", f"/sessions/{id}"),
            ("DELETE", f"/sessions/{id}"), ("POST", f"/sessions/{id}/events"),
            ("GET", f"/sessions/{id}/turns/{id}/audio/question"),
            ("GET", f"/sessions/{id}/turns/{id}/audio/evidence")
        ]:
            self.assertTrue(allowed(verb, path))

    def test_blocked_routes(self):
        for verb, path in [
            ("POST", "/sessions/photo"), ("POST", "/sessions/photo/"),
            ("POST", "/sessions/" + "a" * 36 + "/recording"),
            ("GET", "/v1/speech"), ("POST", "/v1/questions"), ("GET", "/admin"),
            ("PUT", "/sessions"), ("GET", "/sessions/../../v1/page"),
            ("GET", "/sessions/%2e%2e")
        ]:
            self.assertFalse(allowed(verb, path))

if __name__ == "__main__":
    unittest.main()
