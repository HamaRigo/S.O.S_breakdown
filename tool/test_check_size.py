import unittest

from check_size import evaluate


class EvaluateTest(unittest.TestCase):
    def test_within_budget(self):
        self.assertEqual(evaluate("client", 10_000_000, 10_000_000), [])

    def test_client_over_limit(self):
        self.assertEqual(len(evaluate("client", 26_000_000, None)), 1)

    def test_growth_over_ten_percent(self):
        self.assertEqual(len(evaluate("provider", 11_100_000, 10_000_000)), 1)
        self.assertEqual(evaluate("provider", 11_000_000, 10_000_000), [])

    def test_provider_has_no_hard_limit(self):
        self.assertEqual(evaluate("provider", 90_000_000, None), [])


if __name__ == "__main__":
    unittest.main()
