import copy
import unittest
from beta_acceptance_cleanup import cleanup_sql


class FixtureCleanupGuards(unittest.TestCase):
    def setUp(self):
        self.receipt = {'baseUrl': 'https://35-244-31-192.sslip.io', 'accounts': [{'id': 12345, 'username': 'release05abcdef1234'}]}

    def test_cleanup_is_exact_and_transactional(self):
        sql = cleanup_sql(self.receipt)
        self.assertTrue(sql.startswith('BEGIN;'))
        for required in ["username='release05abcdef1234' AND role='USER'", 'Non-fixture circle member', 'Non-fixture direct participant', 'Delete uploaded media through API first', 'Fixture identity mismatch', 'COMMIT;']:
            self.assertIn(required, sql)

    def test_rejects_other_hosts_customers_owner_and_sql_injection(self):
        for field, value in [('id', 5), ('id', True), ('id', '12345'), ('username', 'vighneshwarsp'), ('username', "release05';DELETE FROM users;--")]:
            receipt = copy.deepcopy(self.receipt)
            receipt['accounts'][0][field] = value
            with self.subTest(field=field, value=value), self.assertRaises(ValueError):
                cleanup_sql(receipt)
        self.receipt['baseUrl'] = 'https://example.com'
        with self.assertRaises(ValueError):
            cleanup_sql(self.receipt)

    def test_rejects_unbounded_empty_and_duplicate_identity_lists(self):
        account = self.receipt['accounts'][0]
        for accounts in [[], [account, account], [account] * 4]:
            self.receipt['accounts'] = accounts
            with self.subTest(accounts=accounts), self.assertRaises(ValueError):
                cleanup_sql(self.receipt)


if __name__ == '__main__':
    unittest.main()
