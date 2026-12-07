from __future__ import annotations
import json

from .base import Repository


class QuestionRepository(Repository):
    """Question bank. Writes go through stored procedures (the app role cannot write these tables)."""

    def list(self, subject_id: int, search: str, difficulty: str, include_retired: bool) -> list[dict]:
        sql = ("SELECT q.QuestionID, q.QuestionText, q.Difficulty, q.IsActive, q.CreatedAt, t.Name AS AuthorName, "
               "(SELECT COUNT(*) FROM dbo.ExamQuestion eq WHERE eq.QuestionID = q.QuestionID) AS UsedInExams "
               "FROM dbo.Question q JOIN dbo.Teacher t ON t.TeacherID = q.TeacherID WHERE q.SubjectID = ?")
        params: list = [subject_id]
        if not include_retired:
            sql += " AND q.IsActive = 1"
        if search.strip():
            sql += " AND q.QuestionText LIKE ?"
            params.append(f"%{search.strip()}%")
        if difficulty in ("Easy", "Medium", "Hard"):
            sql += " AND q.Difficulty = ?"
            params.append(difficulty)
        return self.db.all(sql + " ORDER BY q.QuestionID DESC", *params)

    def get(self, question_id: int, subject_id: int) -> dict | None:
        return self.db.one("SELECT QuestionID, QuestionText, Difficulty, IsActive FROM dbo.Question "
                           "WHERE QuestionID = ? AND SubjectID = ?", question_id, subject_id)

    def options_for(self, question_ids: list[int]) -> dict[int, list[dict]]:
        if not question_ids:
            return {}
        marks = ",".join("?" * len(question_ids))        # only '?' placeholders are interpolated
        rows = self.db.all("SELECT OptionID, QuestionID, OptionText, IsCorrect FROM dbo.AnswerOption "
                           f"WHERE QuestionID IN ({marks}) ORDER BY OptionID", *question_ids)
        out: dict[int, list[dict]] = {}
        for r in rows:
            out.setdefault(r["question_id"], []).append(r)
        return out

    def save(self, question_id: int | None, teacher_id: int, text: str, difficulty: str, options: list[dict]) -> int:
        row = self.db.one("EXEC dbo.sp_SaveQuestion @QuestionID = ?, @TeacherID = ?, @QuestionText = ?, "
                          "@Difficulty = ?, @OptionsJson = ?", question_id, teacher_id, text, difficulty, json.dumps(options))
        return row["question_id"]

    def delete(self, question_id: int, teacher_id: int) -> str:
        row = self.db.one("EXEC dbo.sp_DeleteQuestion @QuestionID = ?, @TeacherID = ?", question_id, teacher_id)
        return row["result"].lower()

