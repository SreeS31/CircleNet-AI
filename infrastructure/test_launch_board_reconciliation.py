import unittest
from reconcile_launch_board import statements, literal


class LaunchReviewTest(unittest.TestCase):
    def review(self):
        return {'reviewed': '2026-12-04', 'tasks': [{
            'key': 'M01.1', 'expectedVersion': 1, 'status': 'DONE',
            'priority': 'NORMAL', 'acceptance': "Owner's reviewed evidence",
            'questions': ''}]}

    def test_only_untouched_reviewed_versions_change_and_history_is_preserved(self):
        sql = statements(self.review())
        self.assertIn("status='BASELINE_REVIEW' AND version=1 FOR UPDATE", sql)
        self.assertIn('INSERT INTO launch_task_history', sql)
        self.assertIn('FROM eligible RETURNING task_key', sql)
        self.assertIn('FROM saved WHERE t.task_key=saved.task_key', sql)
        self.assertIn('updated_by=NULL', sql)  # Operator, never impersonate owner.
        self.assertNotIn('DELETE ', sql)
        self.assertIn("Owner''s reviewed evidence", sql)

    def test_rejects_duplicates_missing_evidence_and_invalid_states(self):
        for field, value in [('acceptance', ' '), ('status', 'LAUNCHED'),
                             ('expectedVersion', 0), ('priority', 'unknown')]:
            review = self.review()
            review['tasks'][0][field] = value
            with self.assertRaises(AssertionError):
                statements(review)
        review = self.review()
        review['tasks'] *= 2
        with self.assertRaises(AssertionError):
            statements(review)

    def test_task_text_stays_inside_sql_literals(self):
        self.assertEqual(literal("x'; DELETE FROM users; --"),
                         "'x''; DELETE FROM users; --'")


if __name__ == '__main__':
    unittest.main()
