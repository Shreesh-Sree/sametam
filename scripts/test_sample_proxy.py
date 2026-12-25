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
                (directory / name).write_bytes(b"test")
                if index < 6:
                    with self.assertRaisesRegex(ValueError, "all six expected WAV clips or none"):
                        fixture_audio_directory(directory)
            self.assertEqual(fixture_audio_directory(directory), directory)
            (directory / "unexpected.wav").touch()
            with self.assertRaisesRegex(ValueError, "all six expected WAV clips or none"):
                fixture_audio_directory(directory)

    def test_empty_and_case_variant_audio_are_rejected(self):
        with TemporaryDirectory() as tmp:
            directory = Path(tmp)
            (directory / "1-question.WAV").write_bytes(b"test")
            with self.assertRaisesRegex(ValueError, "all six expected WAV clips or none"):
                fixture_audio_directory(directory)
            (directory / "1-question.WAV").unlink()
            for name in EXPECTED_CLIPS:
                (directory / name).write_bytes(b"test")
            (directory / "1-question.wav").write_bytes(b"")
            with self.assertRaisesRegex(ValueError, "nonempty regular files"):
                fixture_audio_directory(directory)
            (directory / "1-question.wav").unlink()
            (directory / "1-question.wav").mkdir()
            with self.assertRaisesRegex(ValueError, "nonempty regular files"):
                fixture_audio_directory(directory)
            (directory / "1-question.wav").rmdir()
            (directory / "1-question.wav").write_bytes(b"test")
            (directory / "1-question.WaV").write_bytes(b"test")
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
