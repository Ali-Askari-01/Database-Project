"""Request bodies. Field names are snake_case; datetimes are ISO-8601 (UTC)."""
import datetime as dt
from typing import Annotated, Literal, Optional

from pydantic import AfterValidator, BaseModel, EmailStr, Field, field_validator

from ..core.database import to_utc_naive

COMMON = {"password", "password1", "12345678", "123456789", "qwertyuiop", "11111111", "iloveyou", "admin123", "letmein123"}


def _strong(v: str) -> str:
    if not (any(c.isalpha() for c in v) and any(c.isdigit() for c in v)):
        raise ValueError("Password must contain letters and digits.")
    if v.lower() in COMMON:
        raise ValueError("That password is too common.")
    return v


# 8-72 characters (bcrypt only uses the first 72 bytes), letters and digits, not a well-known password
StrongPassword = Annotated[str, Field(min_length=8, max_length=72), AfterValidator(_strong)]


class StudentCreateIn(BaseModel):
    """Created by an Admin; students cannot sign themselves up."""
    name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    password: StrongPassword
    registration_number: str = Field(min_length=1, max_length=50)


class LoginIn(BaseModel):
    email: str = Field(max_length=150)
    password: str = Field(max_length=200)
    role: Optional[Literal["Student", "Teacher", "Admin"]] = None


class ProfileIn(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    email: EmailStr


class PasswordChangeIn(BaseModel):
    current_password: str
    new_password: StrongPassword


class SubjectIn(BaseModel):
    code: str = Field(min_length=2, max_length=20)
    name: str = Field(min_length=2, max_length=100)


class TeacherIn(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    email: EmailStr
    subject_id: int
    password: Optional[StrongPassword] = None   # required on create
    is_active: bool = True


class StudentAdminIn(BaseModel):
    is_active: bool
    new_password: Optional[StrongPassword] = None


class OptionIn(BaseModel):
    text: str = Field(min_length=1, max_length=500)
    is_correct: bool = Field(alias="isCorrect", default=False)
    model_config = {"populate_by_name": True}


class QuestionIn(BaseModel):
    text: str = Field(min_length=3, max_length=1000)
    difficulty: Literal["Easy", "Medium", "Hard"] = "Medium"
    options: list[OptionIn] = Field(min_length=2, max_length=6)


class ExamIn(BaseModel):
    title: str = Field(min_length=3, max_length=150)
    start_time: dt.datetime
    end_time: dt.datetime
    duration_minutes: int = Field(ge=1, le=600)
    total_marks: int = Field(ge=1, le=10000)
    max_attempts: int = Field(default=1, ge=1, le=10)
    result_release: Literal["Immediate", "AfterClose", "ScoreOnly"] = "Immediate"

    @field_validator("start_time", "end_time")
    @classmethod
    def _utc(cls, v: dt.datetime) -> dt.datetime:
        return to_utc_naive(v)


class ExamQuestionItem(BaseModel):
    question_id: int
    marks: int = Field(ge=1, le=1000)


class ExamQuestionsIn(BaseModel):
    items: list[ExamQuestionItem] = Field(max_length=200)


class AnswerIn(BaseModel):
    question_id: int
    option_id: Optional[int] = None

